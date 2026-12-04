{
  imports = [
    ../.full.nix

    ./hardware.nix
    ./audio.nix
  ];

  system = "x86_64-linux";
  stateVersion = "25.11";
  hmStateVersion = "25.11";

  users = [../../users/demenik];
  modules = [
    ../default.nix
    ../../modules/system/boot/lanzaboote.nix
    ../../modules/greeter/greetd/noctalia-greeter.nix
    ../../modules/programs/coolercontrol

    ../../modules/programs/gaming/steam.nix
    ../../modules/programs/gaming/klips.nix
    ../../modules/programs/gaming/limo.nix

    ../../modules/programs/gaming/games/osu.nix
    ../../modules/programs/gaming/games/minecraft.nix

    ../../modules/cli/git

    ../../modules/ai/ollama.nix
  ];

  moduleConfig = {
    git.signing = {
      pubKeyPath = "~/.ssh/id_ed25519.pub";
      pubKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAvLK5Of4imQHlPAd+2wQaKf7bTMv34RmEG2TuLvZ966 demenik@desktop";
    };

    programs.noctalia.bootToWindows.enable = true;

    ai.ollama = {
      acceleration = "rocm";
      contextLength = 131072;
    };
  };

  nixosConfig = {
    networking.hostName = "desktop";
  };
}
