{lib, ...}: {
  name = "ollama";

  modules = [./default.nix];

  moduleOptions = with lib; {
    ai.ollama = {
      acceleration = mkOption {
        type = types.nullOr (types.enum ["cpu" "rocm" "cuda" "vulkan"]);
        default = null;
        example = "rocm";
        description = ''
          GPU backend, selecting the matching `ollama-<backend>` package. `null` uses `pkgs.ollama`,
          which follows `nixpkgs.config.rocmSupport` / `cudaSupport` and otherwise runs on the CPU.
        '';
      };

      rocmOverrideGfx = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "10.3.0";
        description = "Value for `HSA_OVERRIDE_GFX_VERSION`, only needed for GPUs ROCm does not officially support";
      };

      host = mkOption {
        type = types.str;
        default = "127.0.0.1";
        description = "Address the Ollama server listens on";
      };

      port = mkOption {
        type = types.port;
        default = 11434;
        description = "Port the Ollama server listens on";
      };

      contextLength = mkOption {
        type = types.ints.positive;
        default = 32768;
        description = ''
          Default context window (`OLLAMA_CONTEXT_LENGTH`). Agent CLIs send large system prompts and
          tool schemas, so Ollama's small built-in default truncates them. Larger values cost VRAM.
        '';
      };

      syncModels = mkOption {
        type = types.bool;
        default = true;
        description = "Remove installed models that are not declared in `ai.ollama.models`";
      };

      models = mkOption {
        default = {};
        description = "Models to pull from <https://ollama.com/library>, keyed by `name:tag`";
        type = types.attrsOf (types.submodule ({name, ...}: {
          options = {
            enable = mkOption {
              type = types.bool;
              default = true;
              description = "Whether to install this model";
            };
            name = mkOption {
              type = types.str;
              default = name;
              description = "Display name shown in agent CLIs";
            };
            contextLength = mkOption {
              type = types.nullOr types.ints.positive;
              default = null;
              description = "Maximum context the model was trained for, if below `ai.ollama.contextLength`";
            };
          };
        }));
      };
    };
  };

  moduleConfig.ai.ollama.models = {
    # General
    "qwen3.5:9b".name = "Qwen 3.5 9B";
    "gemma4:12b".name = "Gemma 4 12B";

    # Coding
    "rnj-1:8b" = {
      name = "Rnj-1 8B (Coding)";
      contextLength = 32768;
    };
    "qwen2.5-coder:7b" = {
      name = "Qwen 2.5 Coder 7B";
      contextLength = 32768;
    };

    # Uncensored
    "huihui_ai/qwen3.5-abliterated:9b".name = "Qwen 3.5 9B Abliterated (Uncensored)";
  };

  nixos = {
    pkgs,
    lib,
    config,
    ...
  }: let
    cfg = config.ai.ollama;
  in {
    # Ollama probes GPUs only once at startup. At boot it can race amdgpu and
    # silently fall back to CPU, so wait until KFD lists a GPU node
    systemd.services.ollama.preStart = lib.mkIf (cfg.acceleration == "rocm") (
      lib.mkBefore
      # sh
      ''
        for _ in $(seq 60); do
          if grep -qsv '^0$' /sys/class/kfd/kfd/topology/nodes/*/gpu_id; then
            break
          fi
          sleep 0.5
        done
      ''
    );

    services.ollama = {
      enable = true;
      package =
        if cfg.acceleration == null
        then pkgs.ollama
        else pkgs."ollama-${cfg.acceleration}";

      inherit (cfg) host port rocmOverrideGfx syncModels;
      loadModels = lib.attrNames (lib.filterAttrs (_: m: m.enable) cfg.models);

      environmentVariables = lib.mapAttrs (_: lib.mkDefault) {
        OLLAMA_CONTEXT_LENGTH = toString cfg.contextLength;
        # Flash attention is required for a quantized KV cache, which roughly
        # halves the VRAM needed for long agent contexts
        OLLAMA_FLASH_ATTENTION = "1";
        OLLAMA_KV_CACHE_TYPE = "q8_0";
      };
    };
  };

  hostInstructions = ''
    Run an Ollama server (e.g. `services.ollama`) on the address configured in `ai.ollama`
    and pull the models declared in `ai.ollama.models`.
  '';

  home = {
    lib,
    config,
    ...
  }: let
    cfg = config.ai.ollama;

    clientHost =
      if lib.elem cfg.host ["0.0.0.0" "::" ""]
      then "127.0.0.1"
      else cfg.host;
    address = "http://${clientHost}:${toString cfg.port}";
  in {
    home.sessionVariables.OLLAMA_HOST = address;

    ai.providers.ollama = {
      name = "Ollama";
      baseUrl = "${address}/v1";

      models = lib.mapAttrs (_: m: {
        inherit (m) name;
        contextWindow =
          if m.contextLength != null
          then lib.min m.contextLength cfg.contextLength
          else cfg.contextLength;
      }) (lib.filterAttrs (_: m: m.enable) cfg.models);
    };
  };
}
