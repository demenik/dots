{
  name = "antigravity-cli";

  modules = [./default.nix];

  overlays.home = [
    (final: prev: {
      antigravity-cli = prev.antigravity-cli.overrideAttrs (old: rec {
        passthru =
          (old.passthru or {})
          // {
            fmUpdate = {
              version = "1.5.32-6473668667244544";
              script = "curl -sL https://antigravity.google/cli/install.sh | grep -oP 'DOWNLOAD_BASE_URL=\"\\K[^\"]+' | xargs -I {} curl -sL {}/manifests/linux_amd64.json | grep -oP '\"url\": \".*/antigravity-cli/\\K[^/]+'";
            };
          };

        version = builtins.head (prev.lib.splitString "-" passthru.fmUpdate.version);

        src = prev.fetchurl {
          url = "https://storage.googleapis.com/antigravity-public/antigravity-cli/${passthru.fmUpdate.version}/linux-x64/cli_linux_x64.tar.gz";
          hash = "sha256-4n6+UEng3THV1zQKwCN14VysyJLoeQUDQ60kRv+zWls=";
        };

        meta =
          (old.meta or {})
          // {
            license = prev.lib.licenses.free;
          };
      });
    })
  ];

  home = {
    pkgs,
    lib,
    config,
    ...
  }: let
    utils = import ./.utils.nix {inherit pkgs lib config;};

    # Bridge Streamable HTTP MCP servers that reference secret-backed headers
    # via stdio, since antigravity-cli does not expand env vars in headers.
    mcpHttpBridge =
      pkgs.writeScript "mcp-http-bridge"
      # js
      ''
        #!${lib.getExe pkgs.nodejs}
        "use strict";

        const readline = require("node:readline");

        const url = process.argv[2];
        const rawHeaders = JSON.parse(process.argv[3] || "{}");
        const headers = Object.fromEntries(
          Object.entries(rawHeaders).map(([k, v]) => [
            k,
            String(v).replace(
              /\$\{([A-Za-z_][A-Za-z0-9_]*)\}|\$([A-Za-z_][A-Za-z0-9_]*)/g,
              (_, braced, bare) => process.env[braced || bare] ?? ""
            ),
          ])
        );

        let sessionId = null;
        let initPromise = null;
        const inFlight = new Set();

        process.stdout.on("error", (err) => {
          if (err.code === "EPIPE") process.exit(0);
        });

        function writeLine(obj) {
          process.stdout.write(JSON.stringify(obj) + "\n");
        }

        async function handleMessage(msg, line) {
          const reqHeaders = {
            "Content-Type": "application/json",
            Accept: "application/json, text/event-stream",
            ...headers,
          };
          if (sessionId) reqHeaders["Mcp-Session-Id"] = sessionId;

          try {
            const res = await fetch(url, {
              method: "POST",
              headers: reqHeaders,
              body: line,
            });
            const sid = res.headers.get("mcp-session-id");
            if (sid) sessionId = sid;

            if (!res.ok) {
              const errText = await res.text().catch(() => "");
              process.stderr.write("HTTP " + res.status + " from " + url + ": " + errText + "\n");
              if (msg.id !== undefined) {
                writeLine({
                  jsonrpc: "2.0",
                  id: msg.id,
                  error: {code: -32000, message: "HTTP " + res.status + ": " + errText},
                });
              }
              return;
            }

            if (res.status === 202 || res.status === 204) {
              await res.body?.cancel();
              return;
            }

            const ct = res.headers.get("content-type") || "";
            if (ct.includes("text/event-stream") && res.body) {
              const reader = res.body.getReader();
              const dec = new TextDecoder();
              let buf = "";
              let dataLines = [];
              const flushEvent = () => {
                if (dataLines.length === 0) return;
                const payload = dataLines.join("\n").trim();
                dataLines = [];
                if (!payload) return;
                try {
                  writeLine(JSON.parse(payload));
                } catch {
                  process.stdout.write(payload + "\n");
                }
              };
              while (true) {
                const {value, done} = await reader.read();
                if (done) break;
                buf += dec.decode(value, {stream: true});
                let idx;
                while ((idx = buf.indexOf("\n")) !== -1) {
                  const l = buf.slice(0, idx).replace(/\r$/, "");
                  buf = buf.slice(idx + 1);
                  if (l === "") {
                    flushEvent();
                  } else if (l.startsWith("data:")) {
                    dataLines.push(l.slice(5).replace(/^ /, ""));
                  }
                }
              }
              flushEvent();
            } else {
              const text = (await res.text()).trim();
              if (text) writeLine(JSON.parse(text));
            }
          } catch (err) {
            process.stderr.write("Request error for " + url + ": " + err.message + "\n");
            if (msg.id !== undefined) {
              writeLine({
                jsonrpc: "2.0",
                id: msg.id,
                error: {code: -32000, message: err.message},
              });
            }
          }
        }

        function track(promise) {
          inFlight.add(promise);
          promise.finally(() => inFlight.delete(promise));
          return promise;
        }

        const rl = readline.createInterface({input: process.stdin, crlfDelay: Infinity});
        rl.on("line", (line) => {
          const trimmed = line.trim();
          if (!trimmed) return;
          let msg;
          try {
            msg = JSON.parse(trimmed);
          } catch {
            return;
          }
          if (msg.method === "initialize") {
            initPromise = track(handleMessage(msg, trimmed));
          } else {
            track((initPromise || Promise.resolve()).then(() => handleMessage(msg, trimmed)));
          }
        });
        rl.on("close", () => {
          Promise.allSettled(inFlight).then(() => {
            process.stdout.end(() => process.exit(0));
          });
        });
      '';
  in {
    home.packages = [
      (utils.mkWrappedPackage {
        package = pkgs.antigravity-cli;
        binName = "agy";
        extraWrapperArgs = [
          "--prefix PATH : ${pkgs.lib.makeBinPath [pkgs.nodejs]}"
        ];
      })
    ];

    home.file = lib.mkMerge [
      {
        ".gemini/GEMINI.md".text = config.ai.guidelines.text;

        ".gemini/config/mcp_config.json".text = builtins.toJSON {
          mcpServers =
            lib.mapAttrs (
              name: server:
                if server.type == "remote" && server.env != {}
                then
                  lib.hm.mcp.transformMcpServer {
                    server = {
                      command = toString mcpHttpBridge;
                      args = [
                        server.url
                        (builtins.toJSON server.headers)
                      ];
                      env =
                        lib.mapAttrs (
                          _: v:
                            if v.path != null
                            then {file = v.path;}
                            else v.text
                        )
                        server.env;
                    };
                    extraTransforms = [(lib.hm.mcp.wrapEnvFilesCommand {inherit pkgs name;})];
                  }
                else utils.mkMcpServer {inherit name server;}
            )
            config.ai.mcp;
        };
      }

      (utils.mkSkillDirLinks ".gemini/skills")
    ];
  };
}
