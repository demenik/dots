{
  name = "limo";

  home = {pkgs, ...}: {
    home.packages = [
      (pkgs.symlinkJoin {
        name = "limo";
        paths = [pkgs.limo];
        nativeBuildInputs = [pkgs.makeWrapper];
        postBuild = ''
          wrapProgram $out/bin/limo \
            --set QT_QPA_PLATFORMTHEME qt5ct \
            --prefix QT_PLUGIN_PATH : ${pkgs.libsForQt5.qt5ct}/${pkgs.libsForQt5.qtbase.qtPluginPrefix}
        '';
      })
    ];
  };
}
