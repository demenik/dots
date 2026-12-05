{
  overlays.home = [
    (final: prev: let
      mkLobeIcon = {
        icon,
        version,
        hash,
        fill ? null,
      }:
        final.stdenvNoCC.mkDerivation {
          pname = "lobe-icon-${icon}";
          inherit version;

          src = final.fetchurl {
            url = "https://cdn.jsdelivr.net/npm/@lobehub/icons-static-svg@${version}/icons/${icon}.svg";
            inherit hash;
          };

          dontUnpack = true;
          installPhase =
            ''
              install -Dm644 "$src" "$out/${icon}.svg"
            ''
            + final.lib.optionalString (fill != null) ''
              substituteInPlace "$out/${icon}.svg" --replace-fail currentColor '${fill}'
            '';

          passthru = {
            fileName = "${icon}.svg";
            fmUpdate = {
              inherit version;
              script = "${final.lib.getExe final.curl} -s https://registry.npmjs.org/@lobehub/icons-static-svg/latest | ${final.lib.getExe final.jq} -r .version";
            };
          };
        };
    in {
      herdrIcons = {
        agy = mkLobeIcon {
          icon = "antigravity-color";
          version = "1.107.0";
          hash = "sha256-ZSEoz1Wii7lYVj7jctC9ACCNnm/URvUj93qv2BHu+Mo=";
        };

        claude = mkLobeIcon {
          icon = "claude-color";
          version = "1.106.0";
          hash = "sha256-oxAfMEehGaoRglrZNpUQ8MRyQoyMUtQg4xvGLbRKg2Q=";
        };

        opencode = mkLobeIcon {
          icon = "opencode";
          version = "1.106.0";
          hash = "sha256-fPpunWcm98n6JsfZrvDf7FLSChNzgEVDQPMPEsy/0wI=";
          fill = "#fafafa";
        };
      };
    })
  ];

  home = {
    inputs,
    pkgs,
    lib,
    config,
    ...
  }: let
    inherit (lib) mkOption mkIf types;

    cfg = config.programs.herdr;

    lobeIcon = drv: "${drv}/${drv.fileName}";

    iconArms = lib.concatStrings (
      lib.mapAttrsToList (agent: icon: ''
        ${lib.escapeShellArg agent}) icon=${lib.escapeShellArg "${icon}"} ;;
      '')
      cfg.notificationIcons
    );

    # herdr runs `notify-send --app-name Herdr -- "<agent> <event>" [body]`
    notifySend = pkgs.writeShellApplication {
      name = "notify-send";
      text = ''
        title=""
        prev=""
        for arg in "$@"; do
          if [ "$prev" = "--" ]; then
            title=$arg
            break
          fi
          prev=$arg
        done

        icon=""
        case "''${title%% *}" in
        ${iconArms}esac

        if [ -n "$icon" ]; then
          exec ${pkgs.libnotify}/bin/notify-send --icon "$icon" "$@"
        fi
        exec ${pkgs.libnotify}/bin/notify-send "$@"
      '';
    };

    # nixpkgs hardcodes libnotify's notify-send path into the herdr binary,
    # so a PATH shim is never consulted. Rewrite that store path to one of
    # equal length (same name) holding the shim, avoiding a full rebuild
    libnotifyShim = pkgs.runCommandLocal pkgs.libnotify.name {} ''
      mkdir -p "$out/bin"
      ln -s ${lib.getExe notifySend} "$out/bin/notify-send"
    '';
  in {
    options.programs.herdr.notificationIcons = mkOption {
      type = types.attrsOf (types.either types.path types.str);
      default = {};
      example = {claude = "/path/to/claude.svg";};
      description = ''
        Icons for system toast notifications, keyed by the agent label herdr
        puts first in the notification title (e.g. `claude`, `omp`).
      '';
    };

    config = mkIf (cfg.enable && (cfg.settings.ui.toast.delivery or null) == "system") {
      programs.herdr = {
        notificationIcons = {
          agy = lobeIcon pkgs.herdrIcons.agy;
          claude = lobeIcon pkgs.herdrIcons.claude;
          opencode = lobeIcon pkgs.herdrIcons.opencode;
          omp = "${inputs.omp}/assets/icon.svg";
        };

        unwrappedPackage = lib.addMetaAttrs {inherit (pkgs.herdr.meta) mainProgram;} (pkgs.replaceDirectDependencies {
          drv = pkgs.herdr;
          replacements = [
            {
              oldDependency = pkgs.libnotify;
              newDependency = libnotifyShim;
            }
          ];
        });
      };
    };
  };
}
