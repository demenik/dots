{
  name = "omp";

  modules = [./default.nix];

  home = {
    inputs,
    pkgs,
    lib,
    config,
    ...
  }: let
    utils = import ./.utils.nix {inherit pkgs lib config;};
  in {
    imports = [inputs.omp.homeManagerModules.default];

    home.file = lib.mkMerge [
      {
        ".omp/agent/AGENTS.md".text = config.ai.guidelines.text;
      }

      (utils.mkSkillDirLinks ".omp/agent/skills")

      (lib.mkIf (config.ai.providers != {}) {
        ".omp/agent/models.yml".source = (pkgs.formats.yaml {}).generate "omp-models.yml" {
          providers = lib.mapAttrs (_: provider:
            {
              inherit (provider) baseUrl;
              api = "openai-completions";
              models = lib.mapAttrsToList (id: model:
                {
                  inherit id;
                  inherit (model) name;
                }
                // lib.optionalAttrs (model.contextWindow != null) {
                  inherit (model) contextWindow;
                })
              provider.models;
            }
            // (
              if provider.apiKey != null
              then {inherit (provider) apiKey;}
              else {auth = "none";}
            ))
          config.ai.providers;
        };
      })
    ];

    programs.omp = {
      enable = true;
      package = utils.mkWrappedPackage {package = inputs.omp.packages.${pkgs.system}.omp;};

      settings = {
        startup.quiet = true;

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
                      (map (s: "\${${s}}") (lib.attrNames server.env))
                      v
                  )
                  server.headers;
              };

              localConfig = let
                localCommand = utils.mcpLocalCommand name server;
              in {
                type = "local";
                command =
                  if localCommand != null
                  then builtins.head localCommand
                  else null;
                args =
                  if localCommand != null
                  then lib.tail localCommand
                  else [];
                environment = lib.filterAttrs (_: v: v != null) (
                  lib.mapAttrs (_: v: v.text) server.env
                );
              };
            in
              if server.type == "remote"
              then remoteConfig
              else localConfig
          )
          config.ai.mcp;
      };
    };
  };
}
