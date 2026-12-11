{lib, ...}: {
  name = "lang-qml";

  moduleOptions = with lib; {
    lang.qml = {
      enable = mkEnableOption "Enable QML language tools";
      onPath = mkOption {
        type = types.bool;
        default = true;
        description = "Add QML lsp/linter/formatter tools to PATH";
      };
    };
  };

  home = {
    pkgs,
    lib,
    config,
    ...
  }: let
    cfg = config.lang.qml;
    packages = let
      qml = pkgs.qt6.qtdeclarative;
      qmlDir = "${qml}/lib/qt-6/qml";
      # -E: honor QML_IMPORT_PATH from dev shells; -I: Qt's own modules aren't found by default
      withEnv = name:
        lib.hiPrio (pkgs.writeShellScriptBin name ''
          exec "${qml}"/bin/"${name}" -E -I "${qmlDir}" "$@"
        '');
    in {
      qmlls = withEnv "qmlls";
      qmllint = withEnv "qmllint";
      qmlformat = qml;
    };
  in
    lib.mkIf cfg.enable {
      home.packages = lib.mkIf cfg.onPath (lib.unique (builtins.attrValues packages));

      home.file.".config/.qmlformat.ini".text = ''
        [General]
        IndentWidth=2
        UseTabs=false
      '';

      lang.meta.qml = {
        enable = true;
        inherit packages;
        lsps = ["qmlls"];
        linters = {
          qml = ["qmllint"];
        };
        formatters = {
          qml = ["qmlformat"];
        };
      };
    };
}
