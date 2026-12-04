{
  name = "limo";

  home = {pkgs, ...}: {
    home.packages = with pkgs; [
      limo
    ];
  };
}
