nixDataMount: {
  homeConfig = {config, ...}: {
    home.file = builtins.listToAttrs (
      map (name: {
        name = ".ssh/${name}";
        value.source = config.lib.file.mkOutOfStoreSymlink "${nixDataMount}/home/demenik/.ssh/${name}";
      }) [
        "id_ed25519"
        "id_ed25519.pub"
        "lg_tv_key"
        "lg_tv_key.pub"
      ]
    );
  };
}
