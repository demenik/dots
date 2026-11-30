{
  name = "gaming";

  imports = [./wrapper.nix];

  moduleConfig = {
    config,
    lib,
    ...
  }: let
    monitor = config.wm.primaryMonitor;
    getMonitorAttr = path: default:
      if monitor == null
      then default
      else let
        val = lib.attrByPath path null monitor;
      in
        if val == null
        then default
        else val;
  in {
    programs.gaming.wrapper.defaults = {
      gamemode.enable = true;
      gamescope = {
        enable = false;
        args = {
          W = getMonitorAttr ["mode" "width"] 1920;
          H = getMonitorAttr ["mode" "height"] 1080;
          r = builtins.ceil (getMonitorAttr ["mode" "refresh"] 144);
          s = toString (getMonitorAttr ["scale"] 1);
          f = true;

          adaptive-sync = (getMonitorAttr ["vrr"] false) != false;
          hdr-enabled = (getMonitorAttr ["colorMode"] "auto") == "hdr";
        };
      };
      mangohud.enable = true;
    };
  };

  nixos = {
    lib,
    users,
    ...
  }: {
    imports = [./controller.nix];

    users.users = lib.genAttrs (map (u: u.username) users) (_: {
      extraGroups = ["gamemode"];
    });

    hardware.graphics = {
      enable = true;
      enable32Bit = true;
    };

    programs.gamescope = {
      enable = true;
      capSysNice = true;
    };
    programs.gamemode = {
      enable = true;
      enableRenice = true;
      settings = {
        general.renice = true;
      };
    };
  };
}
