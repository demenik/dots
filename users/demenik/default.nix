{
  username = "demenik";

  overlays.home = [
    (final: prev: {
      mcmojave-cursors = final.stdenv.mkDerivation {
        pname = "mcmojave-cursors";
        version = "24/2/2021";
        src = final.fetchFromGitHub {
          owner = "vinceliuice";
          repo = "McMojave-cursors";
          rev = "7d0bfc1f91028191cdc220b87fd335a235ee4439";
          hash = "sha256-4YqSucpxA7jsuJ9aADjJfKRPgPR89oq2l0T1N28+GV0=";
        };
        dontBuild = true;

        installPhase = ''
          mkdir -p "$out"/share/icons
          cp -pr "$src"/dist "$out"/share/icons/McMojave-cursors
        '';
      };
    })
  ];

  modules = [
    ../../modules/wm/.shells/desktop.nix

    ../../modules/wm/hyprland
    ../../modules/wm/.shells/noctalia

    ../../modules/services/nextcloud-mount.nix
    ../../modules/services/syncthing-music.nix
    ../../modules/services/vpn/homelab.nix
    ../../modules/services/vpn/uni-ulm.nix

    ../../modules/terminal/kitty.nix
    ../../modules/shell/zsh
    ../../modules/shell/.multiplexer/herdr

    ../../modules/cli/sudo-rs.nix
    ../../modules/cli/uutils.nix
    ../../modules/cli/direnv.nix
    ../../modules/cli/devenv.nix

    ../../modules/lang

    ../../modules/editors/nvim
    ../../modules/editors/godot.nix
    ../../modules/editors/vscodium.nix
    ../../modules/editors/android.nix
    ../../modules/editors/idea.nix

    ../../modules/browser/librewolf

    ../../modules/programs/vesktop.nix
    ../../modules/programs/thunderbird.nix
    ../../modules/programs/spotify
    ../../modules/programs/qbittorrent.nix
    ../../modules/programs/libreoffice.nix
    ../../modules/programs/obsidian.nix
    ../../modules/programs/nautilus.nix
    ../../modules/programs/element.nix
    ../../modules/programs/figma.nix
    ../../modules/programs/gimp.nix
    ../../modules/programs/aseprite.nix
    ../../modules/programs/anki.nix
    ../../modules/programs/inkscape.nix
    ../../modules/programs/vlc.nix
    ../../modules/programs/bisq.nix
    ../../modules/programs/wireshark.nix
    ../../modules/programs/craftapps.nix
    ../../modules/programs/zotero.nix

    ../../modules/ai/omp
    ../../modules/ai/opencode.nix
    ../../modules/ai/claude-code
    ../../modules/ai/antigravity-cli.nix
    ../../modules/cli/bat.nix
    ../../modules/cli/btop.nix
    ../../modules/cli/zip.nix
    ../../modules/cli/eza.nix
    ../../modules/cli/fd.nix
    ../../modules/cli/utils.nix
    ../../modules/cli/ssh.nix
    ../../modules/cli/ripgrep.nix
    ../../modules/cli/zoxide.nix
    ../../modules/cli/docker.nix
    ../../modules/cli/adb.nix
    ../../modules/cli/just.nix
  ];
  moduleConfig = {
    pkgs,
    lib,
    config,
    ...
  }: {
    wm.input.keyboard.layout = "de";

    wm.binds = [
      {
        modifiers = ["SUPER"];
        key = "s";
        exec = lib.getExe (pkgs.writeShellApplication {
          name = "start-daily-apps";
          runtimeInputs = with pkgs; [procps];
          text = ''
            run_if_not_running() {
              if ! pgrep "$1" >/dev/null; then
                "$2" &
              fi
            }

            run_if_not_running "${config.browser.windowClass}" "${config.browser.command}"
            run_if_not_running "vesktop" "${lib.getExe pkgs.vesktop}"
            run_if_not_running "spotify-wrap" "${lib.getExe config.programs.spicetify.spicedSpotify}"
          '';
        });
      }
    ];

    theme.type = "template";
    colors = {
      accent = config.colors.base0E;

      base00 = "1e1e2e";
      base01 = "181825";
      base02 = "313244";
      base03 = "45475a";
      base04 = "585b70";
      base05 = "cdd6f4";
      base06 = "f5e0dc";
      base07 = "b4befe";
      base08 = "f38ba8";
      base09 = "fab387";
      base0A = "f9e2af";
      base0B = "a6e3a1";
      base0C = "94e2d5";
      base0D = "89b4fa";
      base0E = "cba6f7";
      base0F = "f2cdcd";
    };

    lang."*".enable = true;

    multiplexer.autoAttach.backend = "herdr";
    programs.herdr.mirror.hosts.homelab.target = "homelab";
  };

  secrets = {
    "git/forgejo-token".path = ./secrets/git.sops.yaml;
    "git/github-token".path = ./secrets/git.sops.yaml;
    "git/overleaf-git-token".path = ./secrets/git.sops.yaml;
    "nvim/gitlab-tokens".path = ./secrets/git.sops.yaml;

    "nextcloud-mount/nextcloud-mount".path = ./secrets/nextcloud-mount.sops.yaml;
    "anki/anki".path = ./secrets/anki.sops.yaml;
    "nvim/wakatime".path = ./secrets/wakatime.sops.yaml;

    "ai/mcp-context7".path = ./secrets/mcp.sops.yaml;
    "ai/mcp-n8n".path = ./secrets/mcp.sops.yaml;
  };

  nixosConfig = {
    imports = [
      ./i18n.nix
    ];

    users.users.demenik = {
      description = "Dominik";
      extraGroups = ["wheel"];
    };

    home-manager.backupFileExtension = "backup";
  };

  homeConfig = {
    imports = [
      ./theme
    ];

    programs.home-manager.enable = true;
  };
}
