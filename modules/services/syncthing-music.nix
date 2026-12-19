{lib, ...}: {
  name = "syncthing-music";

  moduleOptions = with lib; {
    syncthing-music.dir = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Folder for the synced music. Default: ~/Music/homelab";
    };
  };

  home = {config, ...}: let
    dir =
      if config.syncthing-music.dir != null
      then config.syncthing-music.dir
      else "${config.home.homeDirectory}/Music/homelab";

    folder = id: path: type: {
      inherit id path type;
      label = id;
      devices = ["homelab"];
    };
  in {
    services.syncthing = {
      enable = true;
      overrideDevices = true;
      overrideFolders = true;

      settings = {
        devices.homelab = {
          id = "SXCDMZC-ZKUU72D-LBNEK7L-CFDINRI-X5AAJZK-BNBHYF2-B7KNCHC-ZI4LNAR";
          addresses = ["tcp://homelab.home.arpa:22001" "tcp://100.66.79.59:22001"];
        };

        folders = {
          music = folder "music" "${dir}/library" "receiveonly";
          music-extra = folder "music-extra" "${dir}/extra" "receiveonly";
          music-inbox = folder "music-inbox" "${dir}/inbox" "sendonly";
        };

        options = {
          globalAnnounceEnabled = false;
          relaysEnabled = false;
          natEnabled = false;
          urAccepted = -1;
          crashReportingEnabled = false;
        };
      };
    };
  };
}
