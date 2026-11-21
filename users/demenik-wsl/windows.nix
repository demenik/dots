{
  homeConfig = {
    pkgs,
    config,
    ...
  }: let
    winHome = "/mnt/c/Users/${config.home.username}";
    powershell = "/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe";

    win = pkgs.writeShellApplication {
      name = "win";
      runtimeInputs = [pkgs.coreutils pkgs.glibc.bin];
      excludeShellChecks = ["SC2016"];
      text = ''
        if [[ $# -eq 0 || $1 == "-" ]]; then
          body=$(cat)
        else
          body="$*"
        fi

        # Windows tools (notably cmd.exe) break on UNC cwds like \\wsl.localhost\...
        case $PWD in
        /mnt/[a-z] | /mnt/[a-z]/*) ;;
        *) cd "${winHome}" || exit ;;
        esac

        # Output is streamed through Out-String, otherwise 'exit' drops pending formatter output
        script='$ErrorActionPreference = "Stop"
        $ProgressPreference = "SilentlyContinue"
        [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
        $OutputEncoding = [Console]::OutputEncoding
        $global:LASTEXITCODE = 0
        try {
        . {
        '"$body"'
        } | Out-String -Stream -Width 512
        } catch {
          [Console]::Error.WriteLine(($_ | Out-String).TrimEnd())
          exit 1
        }
        exit $LASTEXITCODE'

        encoded=$(printf '%s' "$script" | iconv -f UTF-8 -t UTF-16LE | base64 -w0)

        "${powershell}" -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass \
          -OutputFormat Text -EncodedCommand "$encoded" </dev/null \
          2> >(tr -d '\r' >&2) | tr -d '\r'
      '';
    };
  in {
    home.packages = [win];

    ai.guidelines.sections.windows = {
      title = "Running Commands on the Windows Host";
      order = 51;
      text = ''
        Use `win` to run PowerShell (5.1) on the Windows 11 host, e.g. to debug Windows-side issues:
        - `win '<command>'` runs a command; `win` (or `win -`) reads a multi-line script from stdin (use a heredoc).
        - Output is UTF-8 with LF line endings. The exit code is propagated (`$LASTEXITCODE` of native programs, `1` on PowerShell errors, which are printed to stderr).
        - `$ErrorActionPreference` is `Stop`, so the first error aborts the script. Append `-ErrorAction SilentlyContinue` where failures are expected.
        - It runs non-interactively without a profile. Never run anything that waits for input, opens a GUI or needs elevation (UAC); ask the user to run such commands instead.
        - The working directory is kept when it is under `/mnt/<drive>`, otherwise it is `${winHome}` (`$HOME` on Windows).
        - Convert paths with `wslpath -w <linux-path>`/`wslpath -u '<windows-path>'`. Linux paths are reachable from Windows as `\\wsl.localhost\NixOS\...`.
        - Run cmd builtins via `win 'cmd /c ...'`. Prefer structured output (`Select-Object`, `ConvertTo-Json`) over parsing formatted tables.
        - Useful sources: `Get-WinEvent -LogName System -MaxEvents 50`, `Get-Process`, `Get-Service`, `Get-CimInstance Win32_*`, `Get-ItemProperty HKLM:\...`, `$env:LOCALAPPDATA`/`$env:APPDATA` logs.
      '';
    };
  };
}
