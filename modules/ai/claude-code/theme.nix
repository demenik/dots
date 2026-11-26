{
  lib,
  config,
  ...
}: let
  isTemplate = config.theme.type == "template";

  c = name: "{{colors.${name}.default.hex}}";
  b16 = config.colors.withHashtag;

  p =
    if isTemplate
    then {
      primary = c "primary";
      secondary = c "secondary";
      tertiary = c "tertiary";
      error = c "error";
      success = "{{colors.primary.default.hex | set_hue 120}}";
      warning = "{{colors.primary.default.hex | set_hue 40}}";
      text = c "on_surface";
      surface = c "surface";
      outline = c "outline";
      outlineVariant = c "outline_variant";
      low = c "surface_container_low";
      high = c "surface_container_high";
      highest = c "surface_container_highest";
    }
    else {
      primary = b16.base0E;
      secondary = b16.base0D;
      tertiary = b16.base0C;
      error = b16.base08;
      success = b16.base0B;
      warning = b16.base0A;
      text = b16.base05;
      surface = b16.base00;
      outline = b16.base03;
      outlineVariant = b16.base02;
      low = b16.base01;
      high = b16.base02;
      highest = b16.base02;
    };

  shimmer = v:
    if isTemplate
    then lib.removeSuffix "}}" v + " | lighten 8}}"
    else v;

  hues = lib.mapAttrs (_: h:
    if isTemplate
    then "{{colors.primary.default.hex | set_hue ${toString h.deg}}}"
    else b16.${h.b16}) {
    red = {
      deg = 0;
      b16 = "base08";
    };
    orange = {
      deg = 30;
      b16 = "base09";
    };
    yellow = {
      deg = 55;
      b16 = "base0A";
    };
    green = {
      deg = 120;
      b16 = "base0B";
    };
    cyan = {
      deg = 185;
      b16 = "base0C";
    };
    blue = {
      deg = 215;
      b16 = "base0D";
    };
    indigo = {
      deg = 245;
      b16 = "base0D";
    };
    purple = {
      deg = 270;
      b16 = "base0E";
    };
    violet = {
      deg = 300;
      b16 = "base0E";
    };
    pink = {
      deg = 330;
      b16 = "base0F";
    };
  };

  subagentOverrides = lib.genAttrs' ["red" "blue" "green" "yellow" "purple" "orange" "pink" "cyan"] (
    name: lib.nameValuePair "${name}_FOR_SUBAGENTS_ONLY" hues.${name}
  );

  rainbowOverrides = lib.concatMapAttrs (name: color: {
    "rainbow_${name}" = color;
    "rainbow_${name}_shimmer" = shimmer color;
  }) (lib.getAttrs ["red" "orange" "yellow" "green" "blue" "indigo" "violet"] hues);

  shimmerOverrides = {
    claudeShimmer = shimmer p.primary;
    claudeBlueShimmer_FOR_SYSTEM_SPINNER = shimmer p.secondary;
    permissionShimmer = shimmer p.tertiary;
    autoAcceptShimmer = shimmer p.tertiary;
    warningShimmer = shimmer p.warning;
    fastModeShimmer = shimmer p.warning;
    inactiveShimmer = shimmer p.outline;
    promptBorderShimmer = shimmer p.outline;
  };

  tint = base: sat: light: "{{colors.${base}.default.hex${
    lib.optionalString (base == "primary") " | set_hue 120"
  } | set_saturation ${toString sat} | set_lightness ${toString light}}}";

  diffOverrides = lib.optionalAttrs isTemplate {
    diffAdded = tint "primary" 25 17;
    diffRemoved = tint "error" 25 17;
    diffAddedDimmed = tint "primary" 15 13;
    diffRemovedDimmed = tint "error" 15 13;
    diffAddedWord = tint "primary" 50 45;
    diffRemovedWord = tint "error" 50 45;
  };

  themeJson = builtins.toJSON {
    name = "Noctalia";
    base = "dark";
    overrides =
      {
        claude = p.primary;
        clawd_body = p.primary;
        clawd_background = p.surface;
        professionalBlue = hues.blue;
        chromeYellow = hues.yellow;
        composerSidebarBackground = p.low;
        claudeBlue_FOR_SYSTEM_SPINNER = p.secondary;
        background = p.secondary;
        skill = p.tertiary;
        effortUltra = p.tertiary;
        inherit (p) text;
        inverseText = p.surface;
        inactive = p.outline;
        subtle = p.outlineVariant;
        suggestion = p.secondary;
        permission = p.tertiary;
        remember = p.secondary;

        inherit (p) success error warning;
        merged = p.tertiary;

        promptBorder = p.outline;
        planMode = p.secondary;
        autoAccept = p.tertiary;
        bashBorder = p.warning;
        ide = p.secondary;
        fastMode = p.warning;

        userMessageBackground = p.low;
        userMessageBackgroundHover = p.high;
        bashMessageBackgroundColor = p.low;
        memoryBackgroundColor = p.low;
        selectionBg = p.highest;

        rate_limit_fill = p.primary;
        rate_limit_empty = p.outlineVariant;
        briefLabelYou = p.secondary;
        briefLabelClaude = p.primary;
      }
      // shimmerOverrides
      // subagentOverrides
      // rainbowOverrides
      // diffOverrides;
  };

  target = ".claude/themes/noctalia.json";
in {
  programs.claude-code.settings.theme = "custom:noctalia";

  home.file.${target} = lib.mkIf (!isTemplate) {text = themeJson;};

  theme.templates.claude-code = lib.mkIf isTemplate {
    target = "~/${target}";
    text = themeJson;
  };
}
