{
  name = "gemini-cli";

  modules = [./default.nix];

  overlays.home = [
    (final: prev: {
      gemini-cli-catppuccin-theme = final.fetchurl {
        url = "https://raw.githubusercontent.com/catppuccin/gemini-cli/refs/heads/main/themes/catppuccin-mocha.json";
        hash = "sha256-dRD5ixkbdRgnejWkLSzSnBWzlQap4Kz18n49NtXQfU4=";
      };
    })
  ];

  home = {
    pkgs,
    lib,
    config,
    ...
  }: let
    setTitle =
      pkgs.writeText "set-gemini-title.js"
      # js
      ''
        process.title = "gemini";
      '';

    utils = import ./.utils.nix {inherit pkgs lib config;};
  in {
    home.packages = [
      (utils.mkWrappedPackage {
        package = pkgs.gemini-cli;
        binName = "gemini";
        extraWrapperArgs = [
          ''--run 'export NODE_OPTIONS="--require ${setTitle} $''${NODE_OPTIONS:-}"' ''
        ];
      })
    ];

    home.file = lib.mkMerge [
      {
        ".gemini/settings.json".text = builtins.toJSON {
          general = {
            vimMode = false;
            preferredEditor = "neovim";
            disableAutoUpdate = true;
            disableUpdateNag = true;
            previewFeatures = true;
          };

          security.auth.selectedType = "oauth-personal";

          ui = {
            theme = "Catppuccin Mocha";
            customThemes."Catppuccin Mocha" = builtins.fromJSON (builtins.readFile pkgs.gemini-cli-catppuccin-theme);

            footer.hideSandboxStatus = true;
            useAlternateBuffer = true;
            inlineThinkingMode = "full";
          };

          output.format = "text";

          privacy.usageStatisticsEnabled = false;
          telemetry.enabled = false;
          tools.shell.showColor = true;

          mcpServers =
            lib.mapAttrs (
              name: server: utils.mkMcpServer {inherit name server;}
            )
            config.ai.mcp;
        };
      }

      (utils.mkSkillDirLinks ".gemini/skills")
    ];
  };
}
