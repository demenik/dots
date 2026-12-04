{
  name = "qt";

  home = {
    lib,
    config,
    ...
  }: let
    isTemplate = config.theme.type == "template";

    qtctSettings = name: {
      Appearance = {
        style = "Fusion";
        custom_palette = true;
        color_scheme_path = "${config.xdg.configHome}/${name}/colors/noctalia.conf";
        icon_theme = config.gtk.iconTheme.name;
      };
    };
  in {
    qt =
      {
        enable = true;
        platformTheme.name =
          if isTemplate
          then "qtct"
          else "gtk";
        style.name = lib.mkIf (!isTemplate) "gtk";
      }
      // lib.optionalAttrs isTemplate {
        qt5ctSettings = qtctSettings "qt5ct";
        qt6ctSettings = qtctSettings "qt6ct";
      };

    theme.templates.qt.enable = true;
  };
}
