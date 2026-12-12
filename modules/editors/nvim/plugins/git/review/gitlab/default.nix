{
  pkgs,
  lib,
  config,
  ...
}: let
  hasGitlabSecret = config.sops.secrets ? gitlab-tokens;
  secretPath =
    if hasGitlabSecret
    then config.sops.secrets.gitlab-tokens.path
    else "";
in {
  programs.nixvim = lib.mkIf hasGitlabSecret {
    extraPlugins = [
      {
        plugin = pkgs.vimPlugins.gitlab-nvim;
        optional = true;
      }
    ];

    plugins.lz-n.plugins = [
      {
        __unkeyed-1 = "gitlab.nvim";
        lazy = true;
        before =
          # lua
          ''
            function()
              require("lz.n").trigger_load("diffview.nvim")
            end
          '';
        after =
          # lua
          ''
            function()
              require("gitlab").setup({
                ---@diagnostic disable-next-line: undefined-global
                auth_provider = ${import ./auth_provider.nix secretPath}
              })
            end
          '';
      }
    ];

    userCommands = {
      GitLabReview = {
        desc = "Start a GitLab MR review for the current branch";
        command.__raw = ''
          function()
            require("lz.n").trigger_load("gitlab.nvim")
            require("gitlab").review()
          end
        '';
      };
    };
  };
}
