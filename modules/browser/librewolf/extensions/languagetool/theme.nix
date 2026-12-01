{
  pkgs,
  lib,
  config,
  firefoxAddons,
  ...
}: let
  profile = config.programs.librewolf.profiles.default;
  cssPath = "${config.home.homeDirectory}/${config.programs.librewolf.profilesPath}/${profile.path}/chrome/languagetool-theme.css";

  # Dark-appearance icons for every appearance
  addon = firefoxAddons.languagetool;
  darkIcons =
    pkgs.runCommand "languagetool-dark-icons.css" {
      nativeBuildInputs = [pkgs.unzip];
      script =
        pkgs.writers.writePython3 "dark-icons" {
          libraries = [pkgs.python3Packages.tinycss2];
          flakeIgnore = ["E501"];
        }
        ./dark-icons.py;
    } ''
      unzip -p ${addon}/share/mozilla/extensions/{ec8030f7-c20a-464f-9b0e-13a3a9e97384}/${addon.addonId}.xpi \
        content/styles/styles.css > styles.css
      $script styles.css > $out
    '';

  v = role: "var(--lt-theme-${role})";
  decls = prefix: vars: lib.concatStrings (lib.mapAttrsToList (name: value: "${prefix}${name}: ${value} !important;\n") vars);
  sels = lib.concatStringsSep ",\n";
  hover = list: sels (map (s: "${s}:hover") list);

  palette =
    lib.genAttrs [
      "surface"
      "surface_container_low"
      "surface_container"
      "surface_container_high"
      "surface_container_highest"
      "on_surface"
      "on_surface_variant"
      "outline"
      "outline_variant"
      "inverse_surface"
      "inverse_on_surface"
      "inverse_primary"
      "primary"
      "on_primary"
      "primary_container"
      "on_primary_container"
      "primary_fixed_dim"
      "secondary"
      "tertiary"
      "on_tertiary"
      "tertiary_container"
      "on_tertiary_container"
      "error"
      "on_error"
      "error_container"
    ] (role: "{{colors.${role}.dark.hex}}")
    // lib.genAttrs' ["primary" "tertiary" "error"] (role: lib.nameValuePair "${role}_hover" "{{colors.${role}.dark.hex | darken 8}}")
    // {scrim = "rgba({{colors.scrim.dark.rgb_csv}}, 0.4)";};

  ltTokens = {
    white = v "surface_container_low";
    black = v "on_surface";
    transparent = "transparent";
    background-light = v "surface_container";
    background-default = v "surface_container_high";
    background-dark = v "surface_container_highest";
    border-light = v "surface_container_highest";
    border-default = v "outline_variant";
    border-dark = v "outline";
    text-very-light = v "outline";
    text-light = v "on_surface_variant";
    text-default = v "on_surface";
    text-dark = v "on_surface";
    overlay = v "surface_container";
    overlay-default = v "surface_container";
    overlay-dark = v "surface_container_low";
    overlay-transparent = v "scrim";
  };

  # AI toolbox
  tbTokens = lib.mapAttrs (_: v) {
    brand-default = "primary";
    brand-medium = "primary_fixed_dim";
    brand-subtle = "primary_container";
    brand-bold = "on_primary_container";
    text-default = "on_surface";
    text-bold = "on_surface";
    text-stark = "on_surface";
    text-subtle = "on_surface_variant";
    text-inverse-default = "inverse_on_surface";
    text-inverse-bold = "inverse_on_surface";
    text-selected = "primary";
    text-link-default = "primary";
    text-link-pressed = "on_primary_container";
    text-link-inverse = "inverse_primary";
    text-disabled = "outline";
    text-error-bold = "error";
    text-warning-bold = "tertiary";
    text-info-bold = "primary";
    text-highlight-bold = "secondary";
    border-default = "outline_variant";
    border-subtle = "surface_container_highest";
    border-medium = "outline_variant";
    border-bold = "outline";
    border-hover = "on_surface_variant";
    border-selected = "primary";
    background-default = "surface_container_low";
    background-paper = "surface_container_low";
    background-elevated = "surface_container";
    background-sunken = "surface_container_high";
    background-neutral-default = "surface_container_high";
    background-neutral-medium = "outline_variant";
    background-neutral-muted = "surface_container_highest";
    background-highlight-subtle = "primary_container";
    background-info-subtle = "primary_container";
    background-warning-subtle = "tertiary_container";
    background-error-subtle = "error_container";
    background-inverse-default = "inverse_surface";
    background-inverse-bold = "inverse_surface";
    background-disabled = "surface_container_highest";
    background-brand-default = "primary";
    icon-default = "on_surface";
    icon-bold = "on_surface";
    icon-boldest = "on_surface";
    icon-subtle = "on_surface_variant";
    icon-inverse-default = "inverse_on_surface";
    icon-inverse-bold = "inverse_on_surface";
    icon-selected = "primary";
    icon-disabled = "outline";
  };

  # Masks redrawn from the extension's fixed-color icons
  svgMask = path: "url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 20 20'%3E%3Cpath fill-rule='evenodd' d='${path}'/%3E%3C/svg%3E\")";
  circleMask = glyph: svgMask "M10 0a10 10 0 1 0 0 20a10 10 0 1 0 0-20z${glyph}";
  masks = {
    check = circleMask "M8.971 11.557l5.294-5.735 1.47 1.356-6.706 7.265-3.736-3.736 1.414-1.414z";
    exclamation = circleMask "M9.5 3a1 1 0 00-.997 1.071l.5 7a1 1 0 001.995 0l.5-7A1 1 0 0010.5 3zM10 16.5a1.5 1.5 0 100-3 1.5 1.5 0 000 3z";
    arrow = circleMask "M11 7.331l1.293 1.293a1 1 0 1 0 1.414-1.414l-2.859-2.859a1.2 1.2 0 0 0-1.697 0L6.293 7.21a1 1 0 0 0 1.414 1.414L9 7.331v7.586a1 1 0 0 0 2 0V7.331z";
    logo = svgMask "M5.902 4.963H4.375v1.625h1.068v4.504c0 .641.513 1.16 1.147 1.16h3.444v-1.624H7.05V6.124c0-.641-.514-1.16-1.148-1.16zM16.05 7.331V6.124c0-.641-.514-1.16-1.148-1.16H9.85c-.634 0-1.148.519-1.148 1.16v1.207h1.607v-.743h1.263v5.665h1.607V6.588h1.263v.743zm-13.915 8.2l1.495 1.08c.326-.462.638-.793.927-.998.236-.166.438-.238.621-.238.206 0 .348.04.482.122.124.075.227.167.476.419.164.166.242.241.35.338.156.14.311.257.48.36A2.68 2.68 0 0 0 8.393 17c.54 0 1.008-.132 1.427-.386a3.24 3.24 0 0 0 .48-.36c.11-.096.187-.173.35-.338l.003-.002c.248-.25.352-.343.476-.418a.86.86 0 0 1 .478-.121.86.86 0 0 1 .478.12c.124.076.228.168.476.419l.002.002c.164.165.242.242.35.338.157.14.312.258.481.36.419.254.887.386 1.427.386.582 0 1.145-.2 1.675-.574.477-.337.93-.818 1.369-1.44l-1.495-1.08c-.326.462-.639.794-.927.998-.236.167-.438.239-.622.239a.87.87 0 0 1-.483-.122c-.124-.075-.228-.168-.477-.42l-.003-.002a7.007 7.007 0 0 0-.349-.337 3.24 3.24 0 0 0-.48-.359 2.676 2.676 0 0 0-1.422-.385c-.538 0-1.005.132-1.422.385-.169.102-.323.22-.48.36a7.017 7.017 0 0 0-.35.336l-.002.003c-.248.25-.353.344-.477.419a.87.87 0 0 1-.483.122.867.867 0 0 1-.482-.122c-.124-.075-.227-.167-.476-.419a7.04 7.04 0 0 0-.35-.338 3.235 3.235 0 0 0-.48-.36 2.681 2.681 0 0 0-1.427-.386c-.582 0-1.144.199-1.674.574-.477.337-.93.818-1.369 1.44z";
  };

  accentButtons = [
    ".lt-popup__button"
    ".lt-popup__switch"
    "lt-dialog .lt-dialog__fix"
    "lt-dialog .lt-toggle-item.lt-toggle-item---checked .lt-toggle-item__toggle"
    "lt-message .lt-message-container__button-wrapper__primary"
    "lt-modal .lt-modal__primary-button"
    "lt-comp-card-content .lt-error-content__suggestion"
  ];
  outlinedButtons = [
    ".lt-popup__button--secondary"
    "lt-dialog .lt-dialog__fix--optional"
    "lt-comp-card-content .lt-error-content__suggestion--optional"
  ];
  neutralButtons = [
    "lt-dialog .lt-dialog__fix--correct-all"
    "lt-comp-card-content .lt-error-content__suggestion--correct-all"
  ];
  errorButtons = [
    "lt-dialog .lt-dialog__fix--delete"
    "lt-dialog .lt-dialog__fix--remove"
    "lt-comp-card-content .lt-error-content__suggestion--delete"
    "lt-comp-card-content .lt-error-content__suggestion--remove"
  ];
  premiumButtons = [
    ".lt-rephrasing-teaser__cta"
    ".lt-premium-errors-teaser .lt-premium-errors-teaser__content__button"
    "lt-dialog .lt-dialog__premium__button"
    "lt-comp-rephrasing-teaser .lt-comp-rephrasing-teaser__cta"
    "lt-comp-card-content .lt-comp-paraphrasing-content__rephrasing-hint"
    "lt-comp-card-content .lt-error-teaser__cta"
    "lt-comp-card-content .lt-error-content__premium-button"
  ];
in {
  programs.librewolf.profiles.default.userContent = lib.mkBefore ''
    @import url("file://${cssPath}");
    @import url("file://${darkIcons}");
  '';

  theme.templates.languagetool = {
    target = cssPath;
    text =
      # css
      ''
        :root {
        ${decls "--lt-theme-" palette}}

        /* LanguageTool redefines its tokens per appearance */
        :root,
        [data-lt-force-appearance] {
        ${decls "--lt-color-" ltTokens}
          --lt-shadowDefault: 0 0 0 1px ${v "outline_variant"} !important;
          --lt-shadowActive: 0 0 0 1px ${v "outline"} !important;
          --lt-shadow-website-overlay: 0 0 0 1px ${v "outline_variant"} !important;
        }
        [data-lt-force-appearance] {
          color-scheme: dark !important;
        }

        /* Accent */
        ${sels accentButtons},
        .lt-popup__beta-sign,
        lt-dialog .lt-dialog__enable-everywhere {
          background-color: ${v "primary"} !important;
          border-color: ${v "primary"} !important;
          color: ${v "on_primary"} !important;
        }
        ${hover accentButtons},
        lt-dialog .lt-dialog__footer__loading-bar-container__loading-bar--loading-bar-3 {
          background-color: ${v "primary_hover"} !important;
          border-color: ${v "primary_hover"} !important;
        }
        lt-dialog .lt-dialog__header__progress-score__bar,
        lt-dialog .lt-dialog__footer__loading-bar-container__loading-bar--loading-bar-2,
        lt-message .lt-message-container__illustration,
        lt-message .lt-message-container__progressbar {
          background-color: ${v "primary"} !important;
        }
        lt-card .lt-card__button-focused {
          outline-color: ${v "primary"} !important;
        }
        #popup-container .lt-rating-teaser .lt-rating-teaser__review__link,
        lt-comp-card-content .lt-comp-additional-error-suggestion__apply,
        lt-comp-card-content .lt-comp-additional-error-suggestion__caption,
        lt-comp-card-content .lt-comp-card-content__toggle-more,
        lt-comp-card-content .lt-comp-paraphrasing-content__filter__label,
        lt-comp-card-content .lt-comp-synonyms-content__item__button,
        lt-comp-card-content .lt-error-content__footer--picky .lt-error-content__footer__btn,
        lt-comp-card-content .lt-error-content__suggestion--correct-all lt-em,
        lt-comp-diff:hover .lt-comp-diff__item--added,
        lt-dialog .lt-dialog__btn-secondary,
        lt-dialog .lt-dialog__enable-here,
        lt-dialog .lt-dialog__fix--correct-all lt-em,
        lt-dialog .lt-dialog__powered-by b,
        lt-dialog .lt-rating-teaser .lt-rating-teaser__review__link,
        lt-dialog .lt-score .lt-score__label,
        lt-message .lt-message-container__button-wrapper__secondary,
        lt-modal .lt-modal__headline lt-em,
        lt-modal .lt-modal__secondary-button,
        lt-modal .lt-modal__text lt-em {
          color: ${v "primary"} !important;
        }

        /* Outlined and neutral buttons */
        ${sels outlinedButtons} {
          background-color: transparent !important;
          border-color: ${v "primary"} !important;
          color: ${v "primary"} !important;
        }
        ${sels neutralButtons} {
          background-color: var(--lt-color-white) !important;
          border-color: var(--lt-color-border-dark) !important;
          color: var(--lt-color-text-light) !important;
        }
        ${hover (outlinedButtons ++ neutralButtons)} {
          background-color: var(--lt-color-background-default) !important;
        }
        .lt-popup__option--switch-off .lt-popup__switch {
          background-color: var(--lt-color-text-very-light) !important;
        }
        .lt-popup__option--switch-off .lt-popup__switch:hover {
          background-color: var(--lt-color-text-light) !important;
        }

        /* Plan badges */
        .lt-package-badge,
        lt-comp-card-base .lt-comp-card-base__badge {
          background-color: ${v "primary_container"} !important;
          color: ${v "on_primary_container"} !important;
        }
        .lt-package-badge.lt-package-badge--basic:hover,
        lt-comp-card-base .lt-comp-card-base__badge:hover {
          background-color: ${v "primary"} !important;
          color: ${v "on_primary"} !important;
        }

        /* Errors */
        ${sels errorButtons} {
          background-color: ${v "error"} !important;
          border-color: ${v "error"} !important;
          color: ${v "on_error"} !important;
        }
        ${hover errorButtons} {
          background-color: ${v "error_hover"} !important;
          border-color: ${v "error_hover"} !important;
        }
        .lt-popup__onboarding__icon2,
        lt-dialog .lt-dialog__original-phrase__header__title::before {
          background-color: ${v "error"} !important;
        }
        lt-dialog .lt-dialog__needs-language-hint__button,
        lt-dialog .lt-dialog__original-phrase__long-context-phrase lt-em {
          color: ${v "error"} !important;
        }
        lt-dialog .lt-dialog__selector-wrapper.lt-dialog__selector-wrapper--highlight {
          background-color: ${v "error_container"} !important;
        }

        /* Premium */
        ${sels premiumButtons},
        .lt-premium-errors-teaser .lt-premium-errors-teaser__coupon {
          background-color: ${v "tertiary"} !important;
          border-color: ${v "tertiary"} !important;
          color: ${v "on_tertiary"} !important;
        }
        ${hover premiumButtons} {
          background-color: ${v "tertiary_hover"} !important;
          border-color: ${v "tertiary_hover"} !important;
        }
        .lt-popup__hint,
        .lt-premium-errors-teaser {
          background-color: ${v "tertiary_container"} !important;
          border-color: ${v "tertiary"} !important;
          color: ${v "on_tertiary_container"} !important;
        }
        .lt-countdown__digit,
        .lt-premium-errors-teaser .lt-premium-errors-teaser__content__headline,
        .lt-premium-errors-teaser .lt-premium-errors-teaser__coupon .lt-premium-errors-teaser__coupon__title,
        lt-comp-countdown .lt-comp-countdown__digit,
        lt-comp-card-content .lt-error-content__premium-icon {
          background-color: ${v "tertiary_container"} !important;
          color: ${v "on_tertiary_container"} !important;
        }
        .lt-popup__footer__note,
        .lt-rephrasing-teaser__timer__digit,
        .lt-rephrasing-teaser__timer__divider,
        lt-comp-card-content .lt-error-content__footer--premium .lt-error-content__footer__btn,
        lt-comp-card-content .lt-error-content__footer--trial,
        lt-comp-card-content .lt-error-content__footer--trial .lt-error-content__footer__btn,
        lt-comp-card-content .lt-error-teaser__read-more,
        lt-comp-rephrasing-teaser .lt-comp-rephrasing-teaser__timer__digit,
        lt-comp-rephrasing-teaser .lt-comp-rephrasing-teaser__timer__divider,
        lt-dialog .lt-dialog__premium__headline {
          color: ${v "tertiary"} !important;
        }

        /* Status dot (white glyphs) */
        .lt-toolbar__status-icon--has-no-errors {
          background-color: ${v "primary_container"} !important;
        }
        .lt-toolbar__status-icon--has-errors,
        .lt-toolbar__status-icon--failed,
        .lt-toolbar__status-icon--disconnected,
        .lt-toolbar__status-icon--language-unsupported,
        .lt-toolbar__status-icon--needs-attention,
        .lt-toolbar__status-icon--needs-language-hint {
          background-color: ${v "error_container"} !important;
        }
        .lt-toolbar__status-icon--has-premium-errors,
        .lt-toolbar__status-icon--text-too-long,
        .lt-toolbar__status-icon--trial-ended,
        .lt-toolbar__premium-icon,
        .lt-toolbar__premium-icon-dot {
          background-color: ${v "tertiary_container"} !important;
        }

        /* AI toolbox */
        @-moz-document regexp("moz-extension://[^/]+/(toolbox|popup|validator|options)/.*") {
          * {
          ${decls "--tb-color-" tbTokens}}
        }

        /* Editor */
        @-moz-document regexp("moz-extension://[^/]+/validator/validator[.]html([?#].*)?") {
          :root {
            color-scheme: dark !important;
          }
          body,
          .validator__content {
            background-color: ${v "surface"} !important;
            color: ${v "on_surface"} !important;
          }
          .validator__sidebar {
            background-color: ${v "surface_container"} !important;
            color: ${v "on_surface"} !important;
          }
          .validator__footer {
            color: ${v "on_surface_variant"} !important;
          }
          .validator__text-field:empty::before {
            color: ${v "outline"} !important;
          }
          .validator__logo {
            background: ${v "on_surface"} !important;
            mask: ${masks.logo} center / contain no-repeat !important;
          }

          .validator__status-box {
            position: relative !important;
            background-color: ${v "surface_container_low"} !important;
            background-image: none !important;
            border-color: ${v "outline_variant"} !important;
            color: ${v "on_surface"} !important;
          }
          .validator__status-box::before,
          .validator__upgrade-box li::before {
            content: "" !important;
            position: absolute !important;
            width: 20px !important;
            height: 20px !important;
            mask: ${masks.check} center / contain no-repeat !important;
            background-color: ${v "primary"} !important;
          }
          .validator__status-box::before {
            left: 16px !important;
            top: calc(50% - 10px) !important;
          }
          .validator__status-box--has-errors::before,
          .validator__status-box--has-exception::before {
            mask-image: ${masks.exclamation} !important;
            background-color: ${v "error"} !important;
          }
          .validator__status-box--has-premium-errors::before {
            mask-image: ${masks.arrow} !important;
            background-color: ${v "tertiary"} !important;
          }
          .validator__status-box--in-progress::before {
            display: none !important;
          }
          .validator__status-box__button {
            background-color: ${v "tertiary_container"} !important;
            color: ${v "on_tertiary_container"} !important;
          }

          /* Spinner */
          .validator__status-box__loader {
            background: none !important;
            box-sizing: border-box !important;
            border: 2px solid ${v "primary"} !important;
            border-right-color: transparent !important;
            animation: lt-theme-spin 0.8s linear infinite !important;
          }
          @keyframes lt-theme-spin {
            to {
              transform: rotate(360deg);
            }
          }

          /* Upgrade card */
          .validator__upgrade-box {
            background-color: ${v "surface_container_high"} !important;
            color: ${v "on_surface"} !important;
          }
          .validator__upgrade-box li {
            position: relative !important;
            background-image: none !important;
          }
          .validator__upgrade-box li::before {
            left: 0 !important;
            top: 3px !important;
          }
          .validator__upgrade-button {
            background-color: ${v "primary"} !important;
            color: ${v "on_primary"} !important;
          }
          .validator__upgrade-button:hover {
            background-color: ${v "primary_hover"} !important;
          }
        }
      '';
  };
}
