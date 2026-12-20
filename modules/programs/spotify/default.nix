{
  name = "spotify";

  modules = [./flac-mirror.nix];

  moduleConfig = {
    wm.windowrules = [
      {
        matchClass = "Spotify";
        workspace = "3";
      }
    ];
  };

  overlays.home = [
    (final: prev: {
      spicy-lyrics = final.stdenvNoCC.mkDerivation (finalAttrs: {
        pname = "spicy-lyrics";
        version = "93a864c0e06b8ad6550bfce9388d96f1235316c9";

        passthru.fmUpdate = {
          inherit (finalAttrs) version;
          script = "${final.lib.getExe final.gitMinimal} ls-remote https://github.com/demenik/spicy-lyrics refs/heads/local-lyrics-files";
        };

        src = final.fetchzip {
          url = "https://github.com/demenik/spicy-lyrics/archive/${finalAttrs.version}.tar.gz";
          hash = "sha256-b2o9PhgmGy8Lx1n3jcJeFtXv8cnws0g0xqPdki+4oh4=";
        };

        # Not auto-updatable: changes whenever bun.lock does.
        node_modules = final.stdenvNoCC.mkDerivation {
          pname = "${finalAttrs.pname}-node-modules";
          inherit (finalAttrs) version src;
          nativeBuildInputs = [final.bun];
          impureEnvVars = final.lib.fetchers.proxyImpureEnvVars;
          dontConfigure = true;
          buildPhase = ''
            export HOME=$TMPDIR
            bun install --frozen-lockfile --ignore-scripts --no-progress
          '';
          installPhase = ''cp -R node_modules "$out"'';
          dontFixup = true;
          outputHash = "sha256-sMw8AG9Uh8w/B02mwBW3wO2We7FFNWmNM/NzaTyeulE=";
          outputHashMode = "recursive";
        };

        nativeBuildInputs = [final.nodejs];
        env.SPICETIFY_SKIP = "true";
        buildPhase = ''
          export HOME=$TMPDIR
          cp -R ${finalAttrs.node_modules} node_modules
          chmod -R u+w node_modules
          node node_modules/@spicemod/creator/dist/bin.mjs build
        '';
        installPhase = ''install -Dm644 dist/spicy-lyrics.js -t "$out"'';
      });
    })
  ];

  home = {
    pkgs,
    inputs,
    lib,
    config,
    ...
  }: let
    spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  in {
    imports = [
      inputs.spicetify-nix.homeManagerModules.default

      ./theme.nix
    ];

    programs.spicetify = {
      enable = true;
      alwaysEnableDevTools = true;

      enabledExtensions = with spicePkgs.extensions; [
        keyboardShortcut
        shuffle
        fullAlbumDate
        showQueueDuration
        playNext
        volumePercentage
        allOfArtist
        {
          src = "${pkgs.spicy-lyrics}";
          name = "spicy-lyrics.js";
        }
      ];

      theme = lib.mkIf (config.theme.type == "colorScheme") spicePkgs.themes.catppuccin;
      colorScheme = lib.mkIf (config.theme.type == "colorScheme") "mocha";

      # https://github.com/spicetify/marketplace/blob/main/resources/snippets.json
      enabledSnippets = [
        # Reveals the playlist gradient header gradient with a fade in effect
        # css
        ''
          @keyframes revealUp {
            0% {
              -webkit-mask-position: 0% 0%;
              mask-position: 0% 0%;
              opacity: 0;
            }
            100% {
              -webkit-mask-position: 0% 100%;
              mask-position: 0% 100%;
              opacity: 1;
            }
          }

          @keyframes revealDown {
            0% {
              -webkit-mask-position: 0% 100%;
              mask-position: 0% 100%;
              opacity: 0;
            }
            100% {
              -webkit-mask-position: 0% 0%;
              mask-position: 0% 0%;
              opacity: 1;
            }
          }

          .main-entityHeader-overlay,
          .main-entityHeader-background,
          .main-entityHeader-backgroundColor {
            -webkit-mask-image: linear-gradient(to bottom, transparent 50%, black 80%);
            mask-image: linear-gradient(to bottom, transparent 50%, black 80%);
            mask-size: 100% 200%;
            -webkit-mask-size: 100% 200%;
            -webkit-mask-position: 0% 0%;
            mask-position: 0% 0%;
            animation: revealUp 2s cubic-bezier(0.19, 1, 0.22, 1) forwards;
          }

          .main-actionBarBackground-background {
            background-image:
              linear-gradient(
                in oklch to bottom,
                rgba(var(--spice-rgb-shadow), 0.6) 0%,
                var(--background-base) 100%
              ),
              var(--background-noise);
          }

          .main-actionBarBackground-background,
          .playlist-playlist-actionBarBackground-background {
            -webkit-mask-image: linear-gradient(to bottom, black 20%, transparent 50%);
            mask-image: linear-gradient(to bottom, black 20%, transparent 50%);
            mask-size: 100% 200%;
            -webkit-mask-size: 100% 200%;
            -webkit-mask-position: 0% 100%;
            mask-position: 0% 100%;
            animation: revealDown 2s cubic-bezier(0.19, 1, 0.22, 1) forwards;
          }
        ''

        # Hides Sidebar ScrollBar near playlist section
        # css
        ''
          #Desktop_LeftSidebar_Id .os-scrollbar-handle,
          .Root__nav-bar .os-scrollbar-handle,
          #Desktop_LeftSidebar_Id .os-scrollbar-track,
          .Root__nav-bar .os-scrollbar-track {
            visibility: hidden;
          }
        ''

        # Thin rounded modern scrollbar
        # css
        ''
          .os-scrollbar-handle {
            width: 0.25rem !important;
            border-radius: 10rem !important;
            transition: width 300ms ease-in-out;
          }
          .os-scrollbar-handle:focus,
          .os-scrollbar-handle:focus-within,
          .os-scrollbar-handle:hover {
            width: 0.35rem !important;
          }
        ''

        # Replaces the highly saturated lyrics backgrounds with a very subtle dark gradient
        # css
        ''
          .lyrics-lyrics-background {
            background-image: linear-gradient(
              315deg,
              var(--lyrics-color-background),
              black
            );
            background-size: 500%;
          }
          .lyrics-lyricsContent-lyric.lyrics-lyricsContent-highlight {
            color: white;
          }
          .lyrics-lyricsContent-lyric {
            color: #424242;
          }
        ''

        # Hides the Mini Player button.
        # css
        ''
          button:has(
            path[d="M16 2.45c0-.8-.65-1.45-1.45-1.45H1.45C.65 1 0 1.65 0 2.45v11.1C0 14.35.65 15 1.45 15h5.557v-1.5H1.5v-11h13V7H16V2.45z"]
          ),
          button:has(
            path[d="M16 2.45c0-.8-.65-1.45-1.45-1.45H1.45C.65 1 0 1.65 0 2.45v11.1C0 14.35.65 15 1.45 15h5.557v-1.5H1.5v-11h13V7H16z"]
          ) {
            display: none;
          }
        ''

        # Hides the Full Screen button.
        # css
        ''
          [data-testid="fullscreen-mode-button"] {
            display: none;
          }
        ''

        # Moves the "Next in queue" section to the top of the Now Playing view
        # css
        ''
          .main-nowPlayingView-section:not(.main-nowPlayingView-queue) {
            order: 99;
          }
        ''

        # Fix music video mode
        # css
        ''
          .main-nowPlayingBar-nowPlayingBar .main-nowPlayingView-coverArtContainer {
            aspect-ratio: 1;
          }
          .x-progressBar-fillColor {
            visibility: visible;
          }
        ''

        # "Playing on" bar above
        # css
        ''
          .main-connectBar-connectBar {
            order: -1;
          }
        ''

        # Hide Lyrics button (replaced by spicyLyrics extension) + fix dot below spicedLyrics button
        # css
        ''
          button[data-testid="lyrics-button"] {
            display: none !important;
          }
          button:has(#SpicyLyricsPageSvg):after {
            transform: unset !important;
          }
        ''
      ];
    };
  };
}
