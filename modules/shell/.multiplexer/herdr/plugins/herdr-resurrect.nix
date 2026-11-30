{
  overlays.home = [
    (final: prev: {
      herdr-resurrect = final.fetchFromGitHub {
        owner = "ntindle";
        repo = "herdr-resurrect";
        rev = "dab5bed632ccb28b480ae1bd601b4f60a41f66f1";
        hash = "sha256-KnCjJOQriC1d2FhP9Zx/m1aAinNNPSyHrm9+8959LKg=";
      };
    })
  ];

  home = {pkgs, ...}: {
    programs.herdr = {
      plugins = [
        {
          package = pkgs.herdr-resurrect;
          runtimeInputs = with pkgs; [nodejs fzf jq bash procps];
        }
      ];

      settings.keys.command = [
        {
          key = "prefix+ctrl+s";
          type = "plugin_action";
          command = "ntindle.herdr-resurrect.save";
          description = "Resurrect: save snapshot";
        }
        {
          key = "prefix+ctrl+r";
          type = "plugin_action";
          command = "ntindle.herdr-resurrect.restore";
          description = "Resurrect: restore last snapshot";
        }
      ];
    };
  };
}
