{
  theme.templates.kdeglobals = {
    target = "~/.config/kdeglobals";
    text =
      # ini
      ''
        [Colors:View]
        BackgroundNormal={{colors.surface.default.rgb_csv}}

        [Colors:Window]
        BackgroundNormal={{colors.surface_container.default.rgb_csv}}
        BackgroundAlternate={{colors.outline_variant.default.rgb_csv}}
        ForegroundNormal={{colors.on_surface.default.rgb_csv}}
        ForegroundInactive={{colors.on_surface_variant.default.rgb_csv}}
        ForegroundPositive={{colors.primary.default.rgb_csv | set_hue 140 | set_saturation 70}}
        ForegroundNeutral={{colors.primary.default.rgb_csv | set_hue 50 | set_saturation 80}}
        ForegroundNegative={{colors.error.default.rgb_csv}}
        ForegroundLink={{colors.secondary.default.rgb_csv}}

        [Colors:Selection]
        BackgroundNormal={{colors.primary.default.rgb_csv}}
        ForegroundNormal={{colors.on_primary.default.rgb_csv}}
      '';
  };
}
