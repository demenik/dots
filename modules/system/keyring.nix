{
  name = "keyring";
  modules = [../wm/portal.nix];

  nixos = {
    lib,
    config,
    ...
  }: let
    systemctl = lib.getExe' config.systemd.package "systemctl";
  in {
    services.gnome.gnome-keyring.enable = true;

    environment.extraInit =
      lib.mkIf config.services.gnome.gcr-ssh-agent.enable
      # sh
      ''
        if [ -z "''${SSH_AUTH_SOCK-}" ]; then
          __gcr_sock=$(${systemctl} --user show -P Listen gcr-ssh-agent.socket 2>/dev/null) || __gcr_sock=
          __gcr_sock=''${__gcr_sock%" ("*}
          if [ -n "$__gcr_sock" ]; then export SSH_AUTH_SOCK="$__gcr_sock"; fi
          unset __gcr_sock
        fi
      '';

    security.pam.services = {
      login.enableGnomeKeyring = true;
      greetd.enableGnomeKeyring = true;
    };

    xdg.portal.config.common = {
      "org.freedesktop.impl.portal.Secret" = "gnome-keyring";
    };
  };
}
