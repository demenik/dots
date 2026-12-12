{pkgs, ...}: {
  imports = [
    ./gitlab
  ];

  home.packages = [
    (pkgs.writeShellApplication {
      name = "review";
      runtimeInputs = with pkgs; [git];
      text = ''
        CURRENT_BRANCH=$(git branch --show-current)

        if [ "$CURRENT_BRANCH" = "main" ]; then
          echo "Error: Review on branch 'main' is not possible."
          exit 1
        elif [ "$CURRENT_BRANCH" = "dev" ]; then
          BASE="main"
        else
          BASE="dev"
        fi

        nvim -c "DiffviewOpen $BASE"
      '';
    })
  ];

  programs.nixvim = {
    plugins = {
      diffview = {
        enable = true;
        package = pkgs.vimPlugins.diffview-nvim;
        lazyLoad.settings.cmd = [
          "DiffviewOpen"
          "DiffviewClose"
          "DiffviewToggleFiles"
          "DiffviewFocusFiles"
          "DiffviewRefresh"
          "DiffviewFileHistory"
          "DiffviewLog"
        ];
      };
    };
  };
}
