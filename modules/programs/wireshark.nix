{
  name = "wireshark";

  nixos = {
    pkgs,
    lib,
    users,
    ...
  }: {
    programs.wireshark = {
      enable = true;
      package = pkgs.wireshark;
    };

    users.users = lib.genAttrs (map (u: u.username) users) (_: {
      extraGroups = ["wireshark"];
    });
  };
}
