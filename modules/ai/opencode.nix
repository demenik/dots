{
  name = "opencode";

  modules = [./default.nix];

  home = {
    pkgs,
    lib,
    config,
    ...
  }: let
    utils = import ./.utils.nix {inherit pkgs lib config;};
  in {
    home.file = utils.mkSkillDirLinks ".config/opencode/skills";

    xdg.configFile."opencode/AGENTS.md".text = config.ai.guidelines.text;

    programs.opencode = {
      enable = true;
      package = utils.mkWrappedPackage {package = pkgs.opencode;};

      cli = {
        theme = {
          name = "system";
          mode = "system";
        };
        diffs.wrap = "word";
        session = {
          sidebar = "auto";
          scrollbar = false;
          thinking = "hide";
        };
        animations = true;
      };

      settings = {
        plugin = [
          "opencode-gemini-auth@latest"
        ];

        permission = {"*" = "ask";} // utils.opencodePermissions;

        provider =
          lib.mapAttrs (_: provider: {
            npm = "@ai-sdk/openai-compatible";
            inherit (provider) name;
            options =
              {baseURL = provider.baseUrl;}
              // lib.optionalAttrs (provider.apiKey != null) {inherit (provider) apiKey;};
            models = lib.mapAttrs (_: model:
              {inherit (model) name;}
              // lib.optionalAttrs (model.contextWindow != null) {
                limit = {
                  context = model.contextWindow;
                  output = model.contextWindow / 4;
                };
              })
            provider.models;
          })
          config.ai.providers;

        mcp =
          lib.mapAttrs (
            name: server: let
              remoteConfig = {
                type = "remote";
                inherit (server) url;
                headers =
                  lib.mapAttrs (
                    _: v:
                      builtins.replaceStrings
                      (map (s: "\$${s}") (lib.attrNames server.env))
                      (map (s: "{env:${s}}") (lib.attrNames server.env))
                      v
                  )
                  server.headers;
              };

              localConfig = {
                type = "local";
                command = utils.mcpLocalCommand name server;
                environment = lib.filterAttrs (_: v: v != null) (
                  lib.mapAttrs (_: v: v.text) server.env
                );
              };
            in
              lib.hm.mcp.transformMcpServer {
                server =
                  if server.type == "remote"
                  then remoteConfig
                  else localConfig;
              }
          )
          config.ai.mcp;
      };
    };
  };
}
