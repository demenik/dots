{
  pkgs,
  lib,
  ...
}: let
  claude-statusline = pkgs.writeShellApplication {
    name = "claude-statusline";
    runtimeInputs = [pkgs.jq pkgs.git];
    text = ''
      mapfile -t f < <(jq -r '
        def pct: if type == "number" then floor | tostring else "" end;
        (.vim.mode // ""),
        (.model.display_name // ""),
        (.effort.level // ""),
        (.context_window.used_percentage | pct),
        (.rate_limits.five_hour.used_percentage | pct),
        (.rate_limits.seven_day.used_percentage | pct),
        (.workspace.current_dir // .cwd // ""),
        (.pr.number // "" | tostring),
        (.pr.review_state // "" | ascii_downcase)
      ')
      vim_mode="''${f[0]}"
      model="''${f[1]}"
      effort="''${f[2]}"
      ctx="''${f[3]}"
      limit_5h="''${f[4]}"
      limit_7d="''${f[5]}"
      dir="''${f[6]}"
      pr_number="''${f[7]}"
      pr_state="''${f[8]}"

      # Colors are ANSI, so segments follow the terminal palette
      parts=()
      seg() {
        parts+=($'\e[3'"$1"'m'"$2"$'\e[0m')
      }

      level() {
        local max=0 v
        for v in "$@"; do
          [ -n "$v" ] && ((v > max)) && max="$v"
        done
        if ((max < 50)); then
          echo 2
        elif ((max < 80)); then
          echo 3
        else
          echo 1
        fi
      }

      if [ -n "$vim_mode" ]; then
        case "''${vim_mode^^}" in
        INSERT) color=2 ;;
        VISUAL*) color=5 ;;
        NORMAL) color=4 ;;
        *) color=6 ;;
        esac
        seg "$color" " ''${vim_mode^^}"
      fi

      if [ -n "$model" ]; then
        seg 5 "󰚩 $model''${effort:+ 󰓅 $effort}"
      fi

      if [ -n "$ctx" ]; then
        seg "$(level "$ctx")" "󰍛 $ctx%"
      fi

      if [ -n "$limit_5h$limit_7d" ]; then
        limits=""
        [ -n "$limit_5h" ] && limits+="󰔟 5h $limit_5h%"
        [ -n "$limit_5h" ] && [ -n "$limit_7d" ] && limits+="  "
        [ -n "$limit_7d" ] && limits+="󰃭 7d $limit_7d%"
        seg "$(level "$limit_5h" "$limit_7d")" "$limits"
      fi

      if [ -n "$dir" ]; then
        branch="$(git -C "$dir" --no-optional-locks branch --show-current 2>/dev/null || true)"
        if [ -z "$branch" ]; then
          branch="$(git -C "$dir" --no-optional-locks rev-parse --short HEAD 2>/dev/null || true)"
        fi
        [ -n "$branch" ] && seg 6 " $branch"
      fi

      if [ -n "$pr_number" ]; then
        case "$pr_state" in
        approved) color=2 state=" 󰄬" ;;
        changes_requested) color=1 state=" 󰅖" ;;
        "") color=4 state="" ;;
        draft) color=7 state=" 󰏫" ;;
        *) color=3 state=" 󰅐" ;;
        esac
        seg "$color" " #$pr_number$state"
      fi

      sep=$'\e[2m · \e[0m'
      for i in "''${!parts[@]}"; do
        ((i > 0)) && printf '%s' "$sep"
        printf '%s' "''${parts[i]}"
      done
    '';
  };
in {
  home.activation.claudeHidePrFooter =
    lib.hm.dag.entryAfter ["writeBoundary"]
    # sh
    ''
      file="$HOME/.claude.json"
      if [ ! -f "$file" ]; then
        run sh -c 'umask 077 && echo "{\"prStatusFooterEnabled\": false}" > "$1"' _ "$file"
      elif ! ${lib.getExe pkgs.jq} -e '.prStatusFooterEnabled == false' "$file" >/dev/null; then
        tmp="$(mktemp "$file.XXXXXX")"
        if ${lib.getExe pkgs.jq} '.prStatusFooterEnabled = false' "$file" >"$tmp"; then
          run mv "$tmp" "$file"
        fi
        rm -f "$tmp"
      fi
    '';

  programs.claude-code.settings.statusLine = {
    type = "command";
    command = lib.getExe claude-statusline;
    hideVimModeIndicator = true;
    refreshInterval = 10;
  };
}
