{
  homeConfig = {pkgs, ...}: {
    systemd.user.tmpfiles.rules = [
      "L+ %t/wayland-0 - - - - /mnt/wslg/runtime-dir/wayland-0"
      "L+ %t/wayland-0.lock - - - - /mnt/wslg/runtime-dir/wayland-0.lock"
    ];

    home.packages = [pkgs.wl-clipboard];
  };
}
