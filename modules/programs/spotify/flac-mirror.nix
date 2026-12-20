{lib, ...}: {
  name = "spotify-flac-mirror";

  moduleOptions = with lib; {
    spotify.flacMirror = {
      sources = mkOption {
        type = types.attrsOf types.str;
        default = {homelab = "Music/homelab";};
        description = "Directories (absolute or relative to home) whose FLACs are mirrored, keyed by their subdirectory name in outputDir";
      };
      outputDir = mkOption {
        type = types.str;
        default = "Music/spotify-alac";
        description = "Directory (absolute or relative to home) for the ALAC copies. Add it as a local files source in Spotify";
      };
    };
  };

  home = {
    pkgs,
    lib,
    config,
    ...
  }: let
    cfg = config.spotify.flacMirror;

    # The Linux Spotify client only reads tags from MP3/MP4 files, so FLACs are
    # mirrored as lossless ALAC in .m4a
    flacMirror = pkgs.writeShellApplication {
      name = "spotify-flac-mirror";
      runtimeInputs = with pkgs; [coreutils findutils ffmpeg-headless inotify-tools];
      text =
        # bash
        ''
          abs() { if [[ $1 == /* ]]; then echo "$1"; else echo "$HOME/$1"; fi; }

          out=$(abs "$1")
          shift
          declare -A sources=()
          for arg in "$@"; do sources[''${arg%%=*}]=$(abs "''${arg#*=}"); done

          encode() {
            ffmpeg -nostdin -v error -y -i "$1" -map 0:a "''${@:3}" -c:a alac \
              -movflags +faststart -f ipod "$2"
          }

          convert() {
            local tmp
            tmp="$(dirname "$2")/.$(basename "$2").part"
            mkdir -p "$(dirname "$2")"
            if encode "$1" "$tmp" -map '0:v:0?' -c:v copy -disposition:v attached_pic ||
              encode "$1" "$tmp"; then
              touch -r "$1" "$tmp"
              mv -f "$tmp" "$2"
              echo "Converted: $1"
            else
              rm -f "$tmp"
              echo "Failed: $1" >&2
            fi
          }

          # Lyrics files Spicy Lyrics looks up next to a track
          lyrics_exts=(ttml elrc lrc)

          # Hard links keep lyrics edits in sync without re-running.
          # Checked by inode, as tools like Syncthing replace files on change
          link_lyrics() {
            local ext
            for ext in "''${lyrics_exts[@]}"; do
              if [[ -e $1.$ext ]]; then
                [[ $1.$ext -ef $2.$ext ]] && continue
                mkdir -p "$(dirname "$2")"
                if ln -f "$1.$ext" "$2.$ext"; then
                  echo "Linked: $1.$ext"
                else
                  echo "Failed to link: $1.$ext" >&2
                fi
              elif [[ -e $2.$ext ]]; then
                rm -f "$2.$ext"
                echo "Removed: $2.$ext"
              fi
            done
          }

          sync_source() {
            local dir=$2 dest="$out/$1" f m rel base ext
            if [[ ! -d $dir ]]; then
              echo "Skipping missing source: $dir" >&2
              return
            fi

            while IFS= read -r -d "" f; do
              rel=''${f#"$dir"/}
              m="$dest/''${rel%.flac}.m4a"
              if [[ ! -e $m || $(stat -c %Y "$f") != $(stat -c %Y "$m") ]]; then
                convert "$f" "$m"
              fi
              link_lyrics "''${f%.flac}" "''${m%.m4a}"
            done < <(find "$dir" -type f -name '*.flac' -not -name '.*' -print0)

            [[ -d $dest ]] || return 0
            local patterns=(-name '*.m4a')
            for ext in "''${lyrics_exts[@]}"; do patterns+=(-o -name "*.$ext"); done
            while IFS= read -r -d "" m; do
              rel=''${m#"$dest"/}
              base="$dir/''${rel%.*}"
              if [[ ! -e $base.flac ]]; then
                rm -f "$m"
                echo "Removed: $m"
              fi
            done < <(find "$dest" -type f \( "''${patterns[@]}" \) -print0)
            find "$dest" -mindepth 1 -type d -empty -delete
          }

          sync_all() {
            local name
            for name in "''${!sources[@]}"; do sync_source "$name" "''${sources[$name]}"; done
          }

          mkdir -p "$out"
          find "$out" -type f -name '.*.part' -delete
          sync_all

          watch=()
          for dir in "''${sources[@]}"; do [[ -d $dir ]] && watch+=("$dir"); done
          if [[ ''${#watch[@]} -eq 0 ]]; then
            echo "No source directory exists" >&2
            exit 1
          fi

          # Debounce: sync once events have been quiet for 5 seconds
          inotifywait -m -r -q -e close_write,create,moved_to,moved_from,delete --format '%w%f' "''${watch[@]}" |
            while IFS= read -r _; do
              while IFS= read -r -t 5 _; do :; done
              sync_all
            done
        '';
    };
  in {
    systemd.user.services.spotify-flac-mirror = {
      Unit.Description = "Mirror FLACs as ALAC for Spotify local files";
      Service = {
        ExecStart = "${lib.getExe flacMirror} ${lib.escapeShellArgs ([cfg.outputDir] ++ lib.mapAttrsToList (name: path: "${name}=${path}") cfg.sources)}";
        Restart = "on-failure";
        RestartSec = 30;
        Nice = 10;
        IOSchedulingClass = "idle";
      };
      Install.WantedBy = ["default.target"];
    };
  };
}
