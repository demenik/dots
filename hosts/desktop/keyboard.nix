{
  nixosConfig = {
    pkgs,
    lib,
    ...
  }: let
    # QMK keycodes (>= 0.19 numbering, as used by the Keychron V3 firmware)
    kc = {
      none = "0x0000"; # KC_NO
      playPause = "0x00AE"; # KC_MPLY
      wheelUp = "0x00D9"; # MS_WHLU
      wheelDown = "0x00DA"; # MS_WHLD
    };

    # Mac (0) and Windows (2) base layers, picked by the OS slider. Fn layers keep defaults.
    baseLayers = [0 2];

    keymap = pkgs.writeText "keychron-v3-keymap.json" (builtins.toJSON {
      keys =
        lib.concatMap (layer: [
          {
            inherit layer;
            row = 3;
            col = 0;
            keycode = kc.none; # Caps Lock
          }
          {
            inherit layer;
            row = 0;
            col = 13;
            keycode = kc.playPause; # Knob press
          }
        ])
        baseLayers;

      encoders =
        lib.concatMap (layer: [
          {
            inherit layer;
            id = 0;
            clockwise = false;
            keycode = kc.wheelUp;
          }
          {
            inherit layer;
            id = 0;
            clockwise = true;
            keycode = kc.wheelDown;
          }
        ])
        baseLayers;
    });

    # Writes the dynamic keymap over VIA raw HID. It lives in the keyboard's
    # EEPROM, so only changed entries are written and boot needs no reapply.
    via =
      pkgs.writers.writePython3Bin "keychron-v3-keymap" {}
      # py
      ''
        import json
        import os
        import select
        import sys
        from pathlib import Path

        HID_ID = "HID_ID=0003:00003434:00000333"
        VIA_USAGE_PAGE = bytes.fromhex("0660ff")
        GET_KEY, SET_KEY, GET_ENC, SET_ENC = 0x04, 0x05, 0x14, 0x15


        def find():
            for d in sorted(Path("/sys/class/hidraw").iterdir()):
                dev = d / "device"
                if HID_ID not in (dev / "uevent").read_text().splitlines():
                    continue
                if (dev / "report_descriptor").read_bytes()[:3] == VIA_USAGE_PAGE:
                    return Path("/dev") / d.name
            sys.exit("Keychron V3 is not attached (no VIA raw HID interface)")


        def command(fd, *data):
            os.write(fd, bytes([0, *data]) + bytes(32 - len(data)))
            if not select.select([fd], [], [], 1)[0]:
                sys.exit(f"Keychron V3: no response to command {data[0]:#04x}")
            res = os.read(fd, 32)
            if res[0] != data[0]:
                sys.exit(f"Keychron V3: command {data[0]:#04x} unsupported")
            return res


        def sync(fd, name, get, set_, addr, want):
            cur = int.from_bytes(command(fd, get, *addr)[4:6], "big")
            if cur == want:
                return
            command(fd, set_, *addr, want >> 8, want & 0xFF)
            new = int.from_bytes(command(fd, get, *addr)[4:6], "big")
            if new != want:
                sys.exit(f"Keychron V3: failed to set {name} to {want:#06x}")
            print(f"Keychron V3: {name}: {cur:#06x} -> {want:#06x}")


        def apply(path):
            with open(path) as f:
                keymap = json.load(f)
            fd = os.open(find(), os.O_RDWR)
            try:
                for k in keymap["keys"]:
                    addr = (k["layer"], k["row"], k["col"])
                    name = "layer {} key ({}, {})".format(*addr)
                    want = int(k["keycode"], 16)
                    sync(fd, name, GET_KEY, SET_KEY, addr, want)
                for e in keymap["encoders"]:
                    addr = (e["layer"], e["id"], int(e["clockwise"]))
                    name = "layer {} encoder {} {}".format(
                        e["layer"], e["id"], "cw" if e["clockwise"] else "ccw"
                    )
                    want = int(e["keycode"], 16)
                    sync(fd, name, GET_ENC, SET_ENC, addr, want)
            finally:
                os.close(fd)


        if sys.argv[1] == "check":
            find()
        else:
            apply(sys.argv[2])
      '';
  in {
    # Aborts the switch when the keyboard is missing
    system.preSwitchChecks.keychron-v3 = "${lib.getExe via} check";

    # NIXOS_ACTION is unset at boot, where the EEPROM already holds the keymap
    system.activationScripts.keychron-v3 = ''
      case "''${NIXOS_ACTION:-}" in
      switch | test) ${lib.getExe via} apply ${keymap} ;;
      esac
    '';
  };
}
