{
  pkgs,
  lib,
  config,
  ...
}: let
  slice = "herdr.slice";
  herdr = config.programs.herdr.unwrappedPackage;

  # Client launches (and thus the server they spawn) are moved into a
  # dedicated, prioritized slice. Plain subcommands pass straight through
  scoped = pkgs.writeShellScriptBin "herdr" ''
    real=${lib.getExe herdr}

    case "''${1-}" in
      "" | -*) ;;
      session) [ "''${2-}" = attach ] || exec "$real" "$@" ;;
      *) exec "$real" "$@" ;;
    esac

    if [ -S "''${XDG_RUNTIME_DIR-}/bus" ] && command -v systemd-run >/dev/null \
      && [[ "$(</proc/self/cgroup)" != */${slice}/* ]]; then
      exec systemd-run --user --scope --quiet --collect --slice=${slice} \
        --unit="herdr-$$-$RANDOM" -- "$real" "$@"
    fi
    exec "$real" "$@"
  '';

  # Panes escape back to app.slice, so heavy jobs started inside herdr
  # do not inherit its priority
  paneShell = pkgs.writeShellScript "herdr-pane-shell" ''
    shell="''${SHELL-}"
    if [ ! -x "$shell" ] || [ "$shell" -ef "$0" ]; then
      shell="$(getent passwd "$(id -un)" | cut -d: -f7)"
    fi
    [ -x "$shell" ] || shell=/bin/sh

    if [ -S "''${XDG_RUNTIME_DIR-}/bus" ] && command -v systemd-run >/dev/null; then
      exec systemd-run --user --scope --quiet --collect --slice=app.slice \
        --unit="herdr-pane-$$-$RANDOM" -- "$shell" "$@"
    fi
    exec "$shell" "$@"
  '';
in {
  config = lib.mkIf config.programs.herdr.enable {
    programs.herdr = {
      wrapper.package = pkgs.symlinkJoin {
        name = "herdr-scoped";
        paths = [scoped herdr];
        meta.mainProgram = "herdr";
      };

      settings.terminal.default_shell = "${paneShell}";
    };

    systemd.user.slices.herdr = {
      Unit.Description = "herdr terminal multiplexer";
      Slice = {
        CPUWeight = 1000;
        IOWeight = 1000;
        MemoryMin = "512M";
        MemoryLow = "1G";
      };
    };
  };
}
