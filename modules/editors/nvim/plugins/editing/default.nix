{
  imports = [
    ./nvim-tree.nix
    ./age.nix
    ./sops.nix
    ./ipynb
    ./spellcheck.nix
  ];

  programs.nixvim = {
    plugins = {
      nvim-autopairs = {
        enable = true;
        lazyLoad.settings.event = "InsertEnter";
        settings = {
          mapBs = false;
          checkTs = true;
          tsConfig = {
            lua = ["string" "source"];
            javascript = ["string" "template_string"];
          };
          disabledFiletypes = ["minifiles"];
        };
      };

      mini = {
        modules = {
          move = {};
          splitjoin = {};
          # surround = {};
          trailspace = {};
        };
      };

      rainbow-delimiters.enable = true;

      mini-ai.enable = true;
    };
  };
}
