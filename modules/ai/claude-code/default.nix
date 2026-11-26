{
  name = "claude-code";

  modules = [../default.nix];

  overlays.both = [
    (final: prev: {
      claude-plugins = final.fetchFromGitHub {
        owner = "anthropics";
        repo = "claude-plugins-official";
        rev = "a2e251d9b97b909bf728b3e84fc8d17e6aba0063";
        hash = "sha256-4Oyaixf/ZqHRhWoBE5BIaZUBqR9nUM4E4gsNXwdmdJ8=";
      };
    })
  ];

  home = {
    pkgs,
    lib,
    config,
    ...
  }: let
    utils = import ../.utils.nix {inherit pkgs lib config;};
    hunspell = pkgs.hunspell.withDicts (d: [d.en_US d.de_DE]);
  in {
    imports = [
      ./tmux-status.nix
      ./herdr.nix
      ./statusline.nix
      ./theme.nix
      ./file-suggestion.nix
    ];

    home.file.".claude/CLAUDE.md".text = config.ai.guidelines.text;

    home.file."${config.programs.claude-code.configDir}/settings.json".force = true;

    programs.claude-code = {
      enable = true;
      package = utils.mkWrappedPackage {
        package = pkgs.claude-code;
        binName = "claude";
        extraWrapperArgs = ["--prefix PATH : ${lib.makeBinPath [hunspell]}"];
      };

      settings = {
        editorMode = "vim";
        spinnerTipsEnabled = false;

        spellcheck = {
          enabled = true;
          checker = "hunspell";
          language = "en_US,de_DE";
        };

        permissions =
          {
            defaultMode = "acceptEdits";
            disableAutoMode = "disable";
          }
          // utils.claudeCodePermissions;

        attribution = false;
      };

      mcpServers =
        lib.mapAttrs (
          name: server: utils.mkMcpServer {inherit name server;}
        )
        config.ai.mcp;
      skills = lib.mapAttrs utils.mkSkillDrv config.ai.skills;
    };
  };
}
