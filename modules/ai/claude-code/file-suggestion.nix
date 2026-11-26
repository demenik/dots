{
  pkgs,
  lib,
  ...
}: let
  claude-file-suggestion = pkgs.writeShellApplication {
    name = "claude-file-suggestion";
    runtimeInputs = [pkgs.jq pkgs.fd pkgs.fzf];
    text = ''
      query="$(jq -r '.query // ""')"
      cd "''${CLAUDE_PROJECT_DIR:-$PWD}" || exit
      fd --hidden --no-ignore --exclude .git --exclude node_modules --color never --strip-cwd-prefix |
        fzf --filter "$query" |
        sed -n '1,15p'
    '';
  };
in {
  programs.claude-code.settings.fileSuggestion = {
    type = "command";
    command = lib.getExe claude-file-suggestion;
  };
}
