{
  inputs,
  pkgs,
  lib,
  config,
  ...
}: let
  inherit (lib) mkOption types;

  cfg = config.programs.noctalia-shell.wrapper;

  pythonEnv = pkgs.python3.withPackages (ps: cfg.pythonPackages);
  giTypelib = lib.makeSearchPath "lib/girepository-1.0" cfg.giPackages;

  # noctalia is built against nixpkgs-noctalia and cannot load the system's newer
  # mesa or Qt plugins, so provide matching builds of both
  noctaliaPkgs = inputs.nixpkgs-noctalia.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  noctaliaMesa = noctaliaPkgs.mesa;
  # Without a loadable qt6ct, Qt falls back to the hicolor icon theme
  noctaliaQt6ct = noctaliaPkgs.qt6Packages.qt6ct;

  wrapArgs = [
    "--set __EGL_VENDOR_LIBRARY_FILENAMES ${noctaliaMesa}/share/glvnd/egl_vendor.d/50_mesa.json"
    "--prefix QT_PLUGIN_PATH : ${noctaliaQt6ct}/${noctaliaPkgs.qt6Packages.qtbase.qtPluginPrefix}"

    (
      let
        binPath = lib.makeBinPath (cfg.packages ++ [pythonEnv]);
      in
        if (cfg.packages ++ cfg.pythonPackages) != []
        then "--prefix PATH : ${binPath}"
        else ""
    )

    (
      if cfg.giPackages != []
      then "--prefix GI_TYPELIB_PATH : ${giTypelib}"
      else ""
    )
  ];
  finalArgs = lib.concatStringsSep " " (lib.filter (s: s != "") wrapArgs);

  wrappedPackage = pkgs.symlinkJoin {
    name = "noctalia-shell-wrapped";
    paths = [cfg.package];
    buildInputs = [pkgs.makeWrapper];

    postBuild = ''
      if [ -n "${finalArgs}" ]; then
        wrapProgram "$out"/bin/noctalia-shell ${finalArgs}
      fi

      ${cfg.extraPostBuild}
    '';

    meta.mainProgram = "noctalia-shell";
  };
in {
  options.programs.noctalia-shell.wrapper = {
    package = mkOption {
      type = types.package;
      default = inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default;
      description = "The base package to wrap";
    };

    packages = mkOption {
      type = types.listOf types.package;
      default = [];
      description = "List of packages to include";
    };
    pythonPackages = mkOption {
      type = types.listOf types.package;
      default = [];
      description = "List of python packages to include";
    };
    giPackages = mkOption {
      type = types.listOf types.package;
      default = [];
      description = "List of packages to add to GI_TYPELIB_PATH";
    };

    extraPostBuild = mkOption {
      type = types.lines;
      default = "";
      description = "Custom shell commands to run during postBuild";
    };
  };

  config.programs.noctalia-shell.package = wrappedPackage;
}
