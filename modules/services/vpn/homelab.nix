{
  name = "homelab-vpn";

  secrets = {
    homelab-vpn = {
      description = "Tailscale Auth Key, starting with 'tskey-auth-...'";
      usedBy = "nixos";
      required = true;
    };
  };

  nixos = {
    pkgs,
    lib,
    config,
    ...
  }: let
    exitNodeAddress = "100.66.79.59";
    homeSubnet = "192.168.178.0/24";

    # tailscaled looks up accepted routes at priority 5270
    routeRules = [
      # Stay on the LAN while at home
      "-4 rule PLACE to ${homeSubnet} lookup main suppress_prefixlength 0 priority 5200"
      # Uni routes of a local uni VPN or campus network win
      "-4 rule PLACE to 134.60.0.0/16 lookup main suppress_prefixlength 0 priority 5200"
      "-6 rule PLACE to 2001:7c0:3100::/40 lookup main suppress_prefixlength 0 priority 5200"
      # vpn.uni-ulm.de, so the local uni VPN works while the homelab is down
      "-4 rule PLACE to 134.60.112.86 lookup main priority 5201"
      "-6 rule PLACE to 2001:7c0:3100:1005::86 lookup main priority 5201"
    ];
    ip = lib.getExe' pkgs.iproute2 "ip";
    applyRules = action: lib.concatMapStrings (rule: "${ip} ${lib.replaceStrings ["PLACE"] [action] rule} || true\n") routeRules;
    authKeyPath = config.sops.secrets.homelab-vpn.path;
  in {
    services.tailscale = {
      enable = true;
      authKeyFile = authKeyPath;

      useRoutingFeatures = "client";
      extraSetFlags = ["--accept-routes"];
    };

    networking.networkmanager = {
      enable = true;

      ensureProfiles.profiles."homelab" = {
        connection = {
          id = "homelab";
          type = "wireguard";
          interface-name = "homelab0";
          autoconnect = false;
        };
        wireguard = {
          private-key = "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fB0Y=";
          private-key-flags = 0;
        };
        ipv4 = {
          method = "manual";
          addresses = "10.255.255.2/32";
          never-default = true;
        };
        ipv6.method = "disabled";
      };

      dispatcherScripts = [
        {
          type = "pre-up";
          source = pkgs.writeShellScript "homelab-vpn-pre-up" ''
            ACTION=$2

            if [ "$CONNECTION_ID" = "homelab" ] && [ "$ACTION" = "pre-up" ]; then
              if ! systemctl start homelab-tailscale-exit-node.service; then
                exit 1
              fi
            fi
          '';
        }
        {
          type = "basic";
          source = pkgs.writeShellScript "homelab-vpn-dispatcher" ''
            ACTION=$2

            if [ "$CONNECTION_ID" = "homelab" ] && [ "$ACTION" = "down" ]; then
              systemctl stop homelab-tailscale-exit-node.service
            fi
          '';
        }
      ];
    };

    systemd.services.tailscale-route-rules = {
      description = "Prefer local routes over accepted Tailscale routes";
      before = ["tailscaled.service"];
      wantedBy = ["multi-user.target"];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = applyRules "del" + applyRules "add";
      preStop = applyRules "del";
    };

    systemd.services."homelab-tailscale-exit-node" = {
      description = "Toggle homelab tailscale exit node route";
      wantedBy = [];
      after = ["tailscaled.service"];
      bindsTo = ["tailscaled.service"];

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;

        ExecStart = "${lib.getExe pkgs.tailscale} set --exit-node=${exitNodeAddress} --exit-node-allow-lan-access=true";

        ExecStop = "${lib.getExe pkgs.tailscale} set --exit-node=";
        ExecStopPost = "-${lib.getExe' pkgs.networkmanager "nmcli"} connection down homelab";
      };
    };
  };
}
