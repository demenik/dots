{
  pkgs,
  config,
  ...
}: let
  cfg = config.programs.librewolf;
  sessionFile = "${config.home.homeDirectory}/${cfg.profilesPath}/${cfg.profiles.default.path}/sessionstore.jsonlz4";

  fixup = pkgs.writers.writePython3Bin "librewolf-session-fixup" {
    libraries = [pkgs.python3Packages.lz4];
    flakeIgnore = ["E203" "E501"];
  } (builtins.readFile ./session.py);
in {
  # sessionstore.jsonlz4 is only written on shutdown, so patching it right after keeps the main window restorable
  systemd.user.paths.librewolf-session-fixup = {
    Unit.Description = "Watch LibreWolf session file";
    Path.PathChanged = sessionFile;
    Install.WantedBy = ["paths.target"];
  };

  systemd.user.services.librewolf-session-fixup = {
    Unit.Description = "Restore main LibreWolf window in saved session";
    Service = {
      Type = "oneshot";
      ExecStart = "${fixup}/bin/librewolf-session-fixup ${sessionFile}";
    };
  };
}
