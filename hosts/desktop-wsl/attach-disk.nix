nixDataMount: {
  nixosConfig = {
    systemd.services.attach-nixroot = {
      description = "Attach the NIXROOT disk via Windows";
      unitConfig.DefaultDependencies = false;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        TimeoutStartSec = 90;
      };
      script = ''
        dev=/dev/disk/by-label/NIXROOT
        if [ ! -e "$dev" ]; then
          /mnt/c/Windows/System32/schtasks.exe /run /tn "WSL Mount nixdata"
        fi
        for _ in $(seq 60); do
          [ -e "$dev" ] && exit 0
          sleep 1
        done
        echo "$dev did not appear" >&2
        exit 1
      '';
    };

    fileSystems.${nixDataMount}.options = ["x-systemd.requires=attach-nixroot.service"];
  };
}
