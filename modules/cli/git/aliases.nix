{
  pkgs,
  lib,
  ...
}: {
  programs.git.settings.alias = {
    st = "status -sb";
    stt =
      "!"
      + lib.getExe (pkgs.writeShellApplication {
        name = "git-stt";
        runtimeInputs = with pkgs; [git python3];
        text = "python3 " + toString ./stt.py;
      });
    sw = "switch";
    swc = ''!f() { remote=\''${2:-origin}; git fetch "$remote" "$1" && git switch -c "$1" "$remote/$1"; }; f'';
    br = "branch";
    cm = "commit -m";

    amend = "commit --amend --no-edit";
    uncommit = "reset --soft HEAD~1";
    fix =
      "!"
      + lib.getExe (pkgs.writeShellApplication {
        name = "git-fix";
        runtimeInputs = with pkgs; [git];
        text = ''
          if [ -z "''${1:-}" ]; then
            echo "Error: Target commit hash required." >&2
            exit 1
          fi
          if [ -n "$(git branch -r --contains "$1")" ]; then
            read -r -p "Commit $1 was already pushed, rewrite history anyway? [y/N] " answer
            case "$answer" in
            [yY] | [yY][eE][sS]) ;;
            *) exit 1 ;;
            esac
          fi
          git commit --fixup "$1"

          # --autostash cannot stash intent-to-add entries, so untrack them
          # during the rebase and register them again afterwards
          ita=()
          while IFS= read -r -d "" path; do
            ita+=("$path")
          done < <(git diff --name-only -z --diff-filter=A)
          if [ "''${#ita[@]}" -gt 0 ]; then
            git rm --cached --quiet -- "''${ita[@]}"
            trap 'git add --intent-to-add -- "''${ita[@]}"' EXIT
          fi

          GIT_SEQUENCE_EDITOR=true git rebase -i --autosquash --autostash "$1~1"
        '';
      });

    lg = "log --graph --abbrev-commit --decorate --format=format:'%C(bold blue)%h%C(reset) - %C(bold green)(%ar)%C(reset) %C(white)%s%C(reset) %C(dim white)- %an%C(reset)%C(bold yellow)%d%C(reset)' --all";
    search = "!git log -S";

    purge = ''! : git branch ; git branch --merged | egrep -v "(^\*|master|main|dev)" | xargs -r git branch -d'';

    swi =
      "!"
      + lib.getExe (pkgs.writeShellApplication {
        name = "git-swi";
        runtimeInputs = with pkgs; [git ripgrep fzf gnused];
        text = ''
          branch=$(git branch --all | rg -v HEAD | fzf --height 40% --reverse --prompt="Switch to branch: " | sed "s/.* //" | sed "s#remotes/[^/]*/##")
          if [ -n "$branch" ]; then
            git switch "$branch"
          fi
        '';
      });

    spick =
      "!"
      + lib.getExe (pkgs.writeShellApplication {
        name = "git-spick";
        runtimeInputs = with pkgs; [git fzf];
        text = ''
          selected=$(git stash list --color=always | fzf --ansi --reverse --height 50% --prompt "Apply stash: " \
            --preview "git stash show --color=always -p \$(echo {} | cut -d: -f1)")
          stash_id=$(echo "$selected" | cut -d: -f1)
          if [ -n "$stash_id" ]; then
            git stash apply "$stash_id"
          fi
        '';
      });
  };
}
