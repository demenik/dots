{
  nixosConfig = {
    pkgs,
    users,
    ...
  }: let
    # LL fans on led1: 16 LEDs each, 4 inner then 12 outer.
    # Written as one reset/effects/commit transaction (liquidctl's CLI resets the
    # channel on every call, which leaves single LEDs glitching).
    writeFans =
      pkgs.writers.writePython3Bin "desktop-rgb-fans-write" {
        libraries = [pkgs.python3Packages.liquidctl];
      }
      # py
      ''
        import sys
        from liquidctl import find_liquidctl_devices

        FIXED, MEDIUM, FORWARD = 0x04, 0x01, 0x01
        EFFECT = [FIXED, MEDIUM, FORWARD, 0x00, 0xFF]
        colors = [list(bytes.fromhex(c)) for c in sys.argv[1].split("-")]
        devs = find_liquidctl_devices()
        dev = next(d for d in devs if "Commander Pro" in d.description)

        with dev.connect():
            send = dev._send_command
            send(0x37, [0])
            send(0x34, [0])
            send(0x38, [0, 0x01])
            for fan in range(3):
                rings = (
                    (fan * 16 + 4, 12, colors[fan * 2]),
                    (fan * 16, 4, colors[fan * 2 + 1]),
                )
                for start, count, rgb in rings:
                    send(0x35, [0, start, count, *EFFECT, *rgb])
            send(0x33, [0xFF])
      '';
  in {
    hardware.openrazer = {
      enable = true;
      users = map (user: user.username) users;
    };

    services.udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="hid", ATTRS{idVendor}=="1532", TAG+="systemd", ENV{SYSTEMD_USER_WANTS}+="desktop-rgb-hotplug@razer.service"
      ACTION=="add", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3434", TAG+="systemd", ENV{SYSTEMD_USER_WANTS}+="desktop-rgb-hotplug@keychron.service"
    '';

    systemd.services."desktop-rgb-fans@" = {
      description = "Apply theme colors to Commander Pro fans";
      after = ["commander-pro-fan-modes.service"];
      serviceConfig.Type = "oneshot";
      path = with pkgs; [systemd util-linux];
      scriptArgs = "%i";
      script = ''
        [[ "$1" =~ ^([0-9a-f]{6}-){5}[0-9a-f]{6}$ ]] || exit 1

        # Shared with commander-pro-fan-modes, which rebinds the device
        exec 9>/run/commander-pro.lock
        flock 9

        daemon_active=false
        case "$(systemctl is-active coolercontrold.service || true)" in
        active | activating | reloading) daemon_active=true ;;
        esac
        trap '$daemon_active && systemctl start --no-block coolercontrold.service' EXIT

        # Retried as a concurrent nixos switch can cancel the stop job
        if $daemon_active; then
          for _ in $(seq 10); do
            systemctl stop coolercontrold.service && break
            sleep 1
          done
          if systemctl is-active --quiet coolercontrold.service; then exit 1; fi
        fi

        for _ in 1 2 3; do
          ${pkgs.lib.getExe writeFans} "$1" && exit 0
          sleep 2
        done
        exit 1
      '';
    };

    security.polkit.extraConfig =
      # js
      ''
        polkit.addRule(function (action, subject) {
          if (
            action.id == "org.freedesktop.systemd1.manage-units" &&
            action.lookup("verb") == "start" &&
            action.lookup("unit").indexOf("desktop-rgb-fans@") == 0 &&
            subject.isInGroup("wheel")
          ) {
            return polkit.Result.YES;
          }
        });
      '';
  };

  homeConfig = {
    pkgs,
    lib,
    ...
  }: let
    razerStatic =
      pkgs.writers.writePython3Bin "desktop-rgb-razer" {
        libraries = [pkgs.python3Packages.openrazer];
      }
      # py
      ''
        import sys
        from openrazer.client import DeviceManager

        r, g, b = bytes.fromhex(sys.argv[1])
        for dev in DeviceManager().devices:
            for fx in (dev.fx, dev.fx.misc.logo, dev.fx.misc.scroll_wheel):
                if fx is not None:
                    fx.static(r, g, b)
      '';

    apply = pkgs.writeShellApplication {
      name = "desktop-rgb-apply";
      runtimeInputs = with pkgs; [gawk gnugrep coreutils systemd];
      text = ''
        colors="$HOME/.local/state/desktop-rgb/colors.env"
        [ -r "$colors" ] || exit 0

        # Theme hues at fixed saturation.
        # Output: outer/inner hex per fan (outer primary -> tertiary, inner reversed),
        # VIA hue and saturation bytes, then fully saturated primary hex.
        read -r -a c < <(awk -F= '
          { v[$1] = $2 }
          function hex(h, s,   i, f, p, q, t, r, g, b) {
            h = (h % 360 + 360) % 360 / 60; i = int(h); f = h - i
            p = 1 - s; q = 1 - s * f; t = 1 - s * (1 - f)
            if (i == 0) { r = 1; g = t; b = p } else if (i == 1) { r = q; g = 1; b = p }
            else if (i == 2) { r = p; g = 1; b = t } else if (i == 3) { r = p; g = q; b = 1 }
            else if (i == 4) { r = t; g = p; b = 1 } else { r = 1; g = p; b = q }
            return sprintf("%02x%02x%02x", r * 255 + .5, g * 255 + .5, b * 255 + .5)
          }
          END {
            hp = v["PRIMARY_HUE"]; ht = v["TERTIARY_HUE"]
            s = v["PRIMARY_SAT"] < 12 ? 0 : .9
            d = ((ht - hp) % 360 + 540) % 360 - 180
            for (i = 0; i <= 2; i++) printf "%s %s ", hex(hp + d * i / 2, s), hex(hp + d * (1 - i / 2), s)
            printf "%d %d %s\n", (hp % 360) * 255 / 360 + .5, s ? 255 : 0, hex(hp, s ? 1 : 0)
          }' "$colors")

        # Keychron V3 VIA raw HID, RGB matrix set to solid color, not saved to EEPROM
        via() {
          local d
          for d in /sys/class/hidraw/hidraw*; do
            grep -q 'HID_ID=0003:00003434:00000333' "$d/device/uevent" || continue
            [ "$(od -An -tx1 -N3 "$d/device/report_descriptor" | tr -d ' \n')" = 0660ff ] || continue
            {
              printf '%b' "$(printf '\\x%s' 00 "$@")"
              head -c $((32 - $#)) /dev/zero
            } >"/dev/$(basename "$d")"
          done
        }

        via 07 03 02 01 || true
        via 07 03 04 "$(printf %02x "''${c[6]}")" "$(printf %02x "''${c[7]}")" || true

        ${lib.getExe razerStatic} "''${c[8]}" || true

        fans=$(
          IFS=-
          echo "''${c[*]:0:6}"
        )
        systemctl start --no-block "desktop-rgb-fans@$fans.service"
      '';
    };
  in {
    theme.templates.desktop-rgb = {
      target = "~/.local/state/desktop-rgb/colors.env";
      post_hook = lib.getExe apply;
      text = ''
        PRIMARY_HUE={{colors.primary.dark.hue}}
        PRIMARY_SAT={{colors.primary.dark.saturation}}
        TERTIARY_HUE={{colors.tertiary.dark.hue}}
      '';
    };

    systemd.user.tmpfiles.rules = ["d %h/.local/state/desktop-rgb 0755 - - -"];

    systemd.user.services.desktop-rgb = {
      Unit = {
        Description = "Apply theme colors to case fans, keyboard and mouse";
        Wants = ["openrazer-daemon.service"];
        After = ["openrazer-daemon.service"];
      };
      Service = {
        Type = "oneshot";
        ExecStart = lib.getExe apply;
      };
      Install.WantedBy = ["default.target"];
    };

    # Instance is the vendor (razer/keychron). The sleep lets all HID interfaces
    # bind and coalesces their triggers into one run.
    # openrazer's udev hotplug thread can die on a quick replug (FileNotFoundError
    # in device_base.match), after which new devices are never picked up.
    systemd.user.services."desktop-rgb-hotplug@" = {
      Unit.Description = "Reapply theme colors after %i device hotplug";
      Service = {
        Type = "oneshot";
        ExecStartPre = [
          "${pkgs.coreutils}/bin/sleep 2"
          "${pkgs.writeShellScript "desktop-rgb-hotplug-pre" ''
            [ "$1" = razer ] || exit 0
            ${pkgs.systemd}/bin/systemctl --user restart openrazer-daemon.service
          ''} %i"
        ];
        ExecStart = lib.getExe apply;
      };
    };
  };
}
