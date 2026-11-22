{
  imports = [./windows.nix];

  username = "demenik";

  modules = [
    ../../modules/wm/.shells

    ../../modules/shell/zsh
    ../../modules/shell/.multiplexer/herdr

    ../../modules/editors/nvim
    ../../modules/lang

    ../../modules/ai/claude-code
    ../../modules/cli/git
    ../../modules/cli/ssh.nix
    ../../modules/cli/zoxide.nix
    ../../modules/cli/eza.nix
    ../../modules/cli/btop.nix
    ../../modules/cli/bat.nix
    ../../modules/cli/utils.nix
    ../../modules/cli/fd.nix
    ../../modules/cli/ripgrep.nix
    ../../modules/cli/just.nix
  ];

  moduleConfig = {config, ...}: {
    colors = {
      accent = config.colors.base0E;

      base00 = "1e1e2e";
      base01 = "181825";
      base02 = "313244";
      base03 = "45475a";
      base04 = "585b70";
      base05 = "cdd6f4";
      base06 = "f5e0dc";
      base07 = "b4befe";
      base08 = "f38ba8";
      base09 = "fab387";
      base0A = "f9e2af";
      base0B = "a6e3a1";
      base0C = "94e2d5";
      base0D = "89b4fa";
      base0E = "cba6f7";
      base0F = "f2cdcd";
    };

    lang = {
      nix.enable = true;
      shell.enable = true;
      configs.enable = true;
    };

    multiplexer.autoAttach.backend = "herdr";
  };

  secrets = {
    "git/forgejo-token".path = ../demenik/secrets/git.sops.yaml;
    "git/github-token".path = ../demenik/secrets/git.sops.yaml;
    "git/overleaf-git-token".path = ../demenik/secrets/git.sops.yaml;
    "nvim/gitlab-tokens".path = ../demenik/secrets/git.sops.yaml;
    "nvim/wakatime".path = ../demenik/secrets/wakatime.sops.yaml;
  };

  nixosConfig = {pkgs, ...}: {
    users.users.demenik = {
      description = "Dominik";
      extraGroups = ["wheel"];
      shell = pkgs.zsh;
    };

    home-manager.backupFileExtension = "backup";
  };

  homeConfig = {
    programs.home-manager.enable = true;

    programs.herdr.settings.ui.host_cursor = "native";
  };
}
