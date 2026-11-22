let
  nixDataMount = "/mnt/nix";
  sharedHomeDirs = [
    "dots"
    "dev"
    "dl"
    "uni"
    "Documents"
    "Downloads"
    "Desktop"
    "Pictures"
    "Music"
    "Videos"
  ];
in {
  imports = [
    (import ./ssh.nix nixDataMount)
    (import ./attach-disk.nix nixDataMount)
    ./wslg.nix
  ];

  system = "x86_64-linux";
  stateVersion = "25.11";
  hmStateVersion = "25.11";

  users = [../../users/demenik-wsl];
  modules = [
    ../default.nix
  ];

  moduleConfig = {
    git.signing = {
      pubKeyPath = "~/.ssh/id_ed25519.pub";
      pubKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAvLK5Of4imQHlPAd+2wQaKf7bTMv34RmEG2TuLvZ966 demenik@desktop";
    };
  };

  nixosConfig = {inputs, ...}: {
    imports = [inputs.nixos-wsl.nixosModules.wsl];

    networking.hostName = "desktop-wsl";

    users.users.demenik.linger = true;

    wsl = {
      enable = true;
      defaultUser = "demenik";
    };

    documentation.enable = false;

    # Windows kills the WSL VM without syncing; keep the unflushed page cache small
    # so files are not left truncated/empty after a hard stop.
    boot.kernel.sysctl = {
      "vm.dirty_expire_centisecs" = 100;
      "vm.dirty_writeback_centisecs" = 100;
    };

    fileSystems =
      {
        ${nixDataMount} = {
          device = "/dev/disk/by-label/NIXROOT";
          fsType = "ext4";
          # nodelalloc: allocate blocks on write so a journaled rename never points at unwritten data
          options = ["relatime" "nofail" "commit=1" "nodelalloc"];
        };
      }
      // builtins.listToAttrs (map (dir: {
          name = "/home/demenik/${dir}";
          value = {
            device = "${nixDataMount}/home/demenik/${dir}";
            fsType = "none";
            options = ["bind" "nofail"];
          };
        })
        sharedHomeDirs);
  };

  homeConfig = {
    programs.git.settings.core = {
      fsync = "committed,index";
      fsyncMethod = "fsync";
    };

    ai.guidelines.sections.wsl = {
      title = "Runtime Environment: NixOS WSL";
      order = 50;
      text = ''
        You are running inside NixOS WSL (Windows Subsystem for Linux) on a Windows 11 desktop machine.

        **Windows drive mounts:**
        - `C:` -> `/mnt/c` (system drive, Windows user home at `/mnt/c/Users/demenik/`)
        - `D:` -> `/mnt/d` (data drive)

        When debugging Windows-side issues or accessing Windows application data, use these mount paths.

        This is a minimal CLI-only environment. The real NixOS ext4 volume (`LABEL=NIXROOT`) is mounted at `${nixDataMount}`.
        Only user-data directories of the home are bind-mounted from it (${builtins.concatStringsSep ", " (map (dir: "`~/${dir}`") sharedHomeDirs)});
        `~/.config`, `~/.local`, `~/.ssh` and all other dotfiles live on the WSL root.
        `~/Nextcloud` is an rclone mount on the bare-metal desktop and is not available here.
      '';
    };
  };
}
