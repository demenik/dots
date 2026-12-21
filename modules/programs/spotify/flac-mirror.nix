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

    # ffmpeg only writes the tags it knows as iTunes atoms and drops the rest,
    # so tags and cover art are copied by mutagen instead
    copyTags =
      pkgs.writers.writePython3Bin "spotify-flac-mirror-tags" {
        libraries = [pkgs.python3Packages.mutagen];
        flakeIgnore = ["E203" "E501" "W503"];
      }
      # python
      ''
        import base64
        import sys

        from mutagen.flac import FLAC, Picture
        from mutagen.mp4 import MP4, MP4Cover, MP4FreeForm

        # Vorbis comments with a dedicated iTunes atom, everything else is
        # stored as a freeform atom like Picard and foobar2000 do
        TEXT = {
            "title": "\xa9nam",
            "artist": "\xa9ART",
            "albumartist": "aART",
            "album artist": "aART",
            "album": "\xa9alb",
            "composer": "\xa9wrt",
            "date": "\xa9day",
            "genre": "\xa9gen",
            "comment": "\xa9cmt",
            "description": "desc",
            "grouping": "\xa9grp",
            "lyrics": "\xa9lyr",
            "unsyncedlyrics": "\xa9lyr",
            "copyright": "cprt",
            "encodedby": "\xa9too",
            "work": "\xa9wrk",
            "movementname": "\xa9mvn",
            "titlesort": "sonm",
            "artistsort": "soar",
            "albumsort": "soal",
            "albumartistsort": "soaa",
            "composersort": "soco",
        }
        PAIRS = {
            "tracknumber": ("trkn", ("tracktotal", "totaltracks")),
            "discnumber": ("disk", ("disctotal", "totaldiscs")),
        }
        COVER_FORMATS = {
            "image/jpeg": MP4Cover.FORMAT_JPEG,
            "image/jpg": MP4Cover.FORMAT_JPEG,
            "image/png": MP4Cover.FORMAT_PNG,
        }
        FRONT_COVER = 3


        def to_int(value):
            try:
                return int(value.strip() or 0)
            except ValueError:
                return None


        def collect(flac):
            """Group the Vorbis comments by lowercase key, keeping the original
            spelling of the first occurrence for freeform atoms"""
            tags = {}
            for key, value in list.__iter__(flac.tags or []):
                tags.setdefault(key.lower(), (key, []))[1].append(value)
            return tags


        def covers(flac, tags):
            pictures = list(flac.pictures)
            for value in tags.pop("metadata_block_picture", (None, []))[1]:
                try:
                    pictures.append(Picture(base64.b64decode(value)))
                except Exception:
                    print(
                        f"Ignoring invalid embedded picture in {sys.argv[1]}", file=sys.stderr
                    )
            pictures.sort(key=lambda p: p.type != FRONT_COVER)
            return [
                MP4Cover(p.data, COVER_FORMATS[p.mime.lower()])
                for p in pictures
                if p.mime.lower() in COVER_FORMATS
            ]


        def pair(tags, key, total_keys):
            """Parse "3/12" or a number with a separate total tag"""
            number, _, total = tags[key][1][0].partition("/")
            total_key = next((k for k in total_keys if k in tags), None)
            if not total and total_key:
                total = tags[total_key][1][0]
            else:
                total_key = None
            number, total = to_int(number), to_int(total)
            if number is None or total is None:
                return None
            del tags[key]
            if total_key:
                del tags[total_key]
            return [(number, total)]


        def main():
            flac = FLAC(sys.argv[1])
            mp4 = MP4(sys.argv[2])
            if mp4.tags is None:
                mp4.add_tags()
            mp4.tags.clear()

            tags = collect(flac)
            if art := covers(flac, tags):
                mp4["covr"] = art

            for key, (atom, total_keys) in PAIRS.items():
                if key in tags and (value := pair(tags, key, total_keys)):
                    mp4[atom] = value

            if "bpm" in tags and (bpm := to_int(tags["bpm"][1][0])) is not None:
                mp4["tmpo"] = [bpm]
                del tags["bpm"]

            if tags.get("compilation", (None, [""]))[1][0] in ("0", "1"):
                mp4["cpil"] = tags.pop("compilation")[1][0] == "1"

            for lower, (key, values) in tags.items():
                atom = TEXT.get(lower)
                if atom and atom not in mp4:
                    mp4[atom] = values
                else:
                    mp4["----:com.apple.iTunes:" + key] = [
                        MP4FreeForm(v.encode()) for v in values
                    ]

            mp4.save()


        main()
      '';

    # The Linux Spotify client only reads tags from MP3/MP4 files, so FLACs are
    # mirrored as lossless ALAC in .m4a
    flacMirror = pkgs.writeShellApplication {
      name = "spotify-flac-mirror";
      runtimeInputs = with pkgs; [coreutils findutils ffmpeg-headless inotify-tools copyTags];
      text =
        # bash
        ''
          abs() { if [[ $1 == /* ]]; then echo "$1"; else echo "$HOME/$1"; fi; }

          out=$(abs "$1")
          shift
          declare -A sources=()
          for arg in "$@"; do sources[''${arg%%=*}]=$(abs "''${arg#*=}"); done

          convert() {
            local tmp
            tmp="$(dirname "$2")/.$(basename "$2").part"
            mkdir -p "$(dirname "$2")"
            if ffmpeg -nostdin -v error -y -i "$1" -map 0:a -map_metadata -1 -c:a alac \
              -movflags +faststart -f ipod "$tmp" &&
              spotify-flac-mirror-tags "$1" "$tmp"; then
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
