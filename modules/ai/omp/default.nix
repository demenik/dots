{
  name = "omp";

  modules = [../default.nix];

  home = {
    inputs,
    pkgs,
    lib,
    config,
    ...
  }: let
    utils = import ../.utils.nix {inherit pkgs lib config;};
  in {
    imports = [inputs.omp.homeManagerModules.default];

    home.file = lib.mkMerge [
      {
        ".omp/agent/AGENTS.md".text = config.ai.guidelines.text;

        # Covers the rules omp's own settings cannot express
        ".omp/agent/extensions/permissions.ts".source = pkgs.replaceVars ./permissions.ts {
          rules = (pkgs.formats.json {}).generate "omp-permissions.json" utils.ompPermissions.extensionRules;
        };

        ".omp/agent/mcp.json".source = (pkgs.formats.json {}).generate "omp-mcp.json" {
          mcpServers =
            lib.mapAttrs (
              name: server:
                utils.mkMcpServer {inherit name server;}
                // {
                  type =
                    if server.type == "remote"
                    then "http"
                    else "stdio";
                }
            )
            config.ai.mcp;
        };
      }

      (utils.mkSkillDirLinks ".omp/agent/skills")

      (lib.mkIf (config.ai.providers != {}) {
        ".omp/agent/models.yml".source = (pkgs.formats.yaml {}).generate "omp-models.yml" {
          providers = lib.mapAttrs (_: provider:
            {
              inherit (provider) baseUrl;
              api = "openai-completions";
              models = lib.mapAttrsToList (id: model:
                {
                  inherit id;
                  inherit (model) name;
                }
                // lib.optionalAttrs (model.contextWindow != null) {
                  inherit (model) contextWindow;
                })
              provider.models;
            }
            // (
              if provider.apiKey != null
              then {inherit (provider) apiKey;}
              else {auth = "none";}
            ))
          config.ai.providers;
        };
      })
    ];

    programs.omp = {
      enable = true;
      package = utils.mkWrappedPackage {package = inputs.omp.packages.${pkgs.stdenv.hostPlatform.system}.omp;};

      settings = {
        setupVersion = 3;

        startup = {
          quiet = true;
          checkUpdate = false;
        };

        modelRoleStorage = "global";
        modelRoles = lib.mkIf (config.ai.providers ? ollama) (let
          general = "ollama/qwen3.5:9b";
          large = "ollama/gemma4:12b";
          fast = "ollama/qwen2.5-coder:7b";
        in {
          default = general;
          task = general;
          slow = large;
          plan = large;
          advisor = large;
          smol = fast;
          commit = fast;
          tiny = fast;
          memory = fast;
          widget = fast;
          judge = fast;
        });

        personality = "default";
        steeringMode = "one-at-a-time";
        interruptMode = "immediate";
        retry.waitForUsageReset = true;
        features.unexpectedStopDetection = "mechanical";

        symbolPreset = "nerd";
        colorBlindMode = false;
        composer = {
          shape = "field";
          tokenRate = true;
        };
        statusLine = {
          preset = "default";
          separator = "powerline-thin";
          transparent = false;
        };
        display.shimmer = "classic";
        tui = {
          vimMode = true;
          vimModeDisplay = "text";
        };

        tools = {
          approvalMode = "write";
          approval = utils.ompPermissions.tools;
        };
        bash = {
          patterns = utils.ompPermissions.bashPatterns;
          allowCompoundCommands = true;
          gitGuard = true;
          direnv = "auto";
        };
        astGrep.enabled = true;
        vault.enabled = true;
        github.enabled = true;
        btw.inject = false;

        completion.notify = "off";
        ask.notify = "off";
        marketplace.autoUpdate = "off";

        theme =
          if config.theme.type == "template"
          then {
            dark = "noctalia";
            light = "noctalia";
          }
          else {
            dark = "dark-catppuccin";
            light = "light-catppuccin";
          };
      };
    };

    theme.templates.omp = {
      target = "~/.omp/agent/themes/noctalia.json";
      text = let
        c = name: "{{colors.${name}.default.hex}}";
        hue = name: deg: "{{colors.${name}.default.hex | set_hue ${toString deg}}}";
      in
        builtins.toJSON {
          name = "noctalia";
          vars = {
            primary = c "primary";
            secondary = c "secondary";
            tertiary = c "tertiary";
            error = c "error";
            success = hue "primary" 120;
            warning = hue "primary" 40;
            info = hue "primary" 190;
            text = c "on_surface";
            subtext = c "on_surface_variant";
            outline = c "outline";
            outlineVariant = c "outline_variant";
            base = c "surface";
            lowest = c "surface_container_lowest";
            low = c "surface_container_low";
            container = c "surface_container";
            high = c "surface_container_high";
            highest = c "surface_container_highest";
          };
          colors = {
            accent = "primary";
            border = "outline";
            borderAccent = "primary";
            borderMuted = "outlineVariant";
            success = "success";
            error = "error";
            warning = "warning";
            muted = "subtext";
            dim = "outline";
            text = "";
            thinkingText = "subtext";

            selectedBg = "highest";
            userMessageBg = "low";
            userMessageText = "";
            customMessageBg = "container";
            customMessageText = "";
            customMessageLabel = "tertiary";
            toolPendingBg = "container";
            toolSuccessBg = "low";
            toolErrorBg = "lowest";
            toolTitle = "secondary";
            toolOutput = "subtext";

            mdHeading = "primary";
            mdLink = "secondary";
            mdLinkUrl = "outline";
            mdCode = "tertiary";
            mdCodeBlock = "text";
            mdCodeBlockBorder = "outlineVariant";
            mdQuote = "subtext";
            mdQuoteBorder = "outlineVariant";
            mdHr = "outlineVariant";
            mdListBullet = "primary";

            toolDiffAdded = "success";
            toolDiffRemoved = "error";
            toolDiffContext = "subtext";

            syntaxComment = "outline";
            syntaxKeyword = "primary";
            syntaxFunction = "secondary";
            syntaxVariable = "text";
            syntaxString = "success";
            syntaxNumber = "warning";
            syntaxType = "tertiary";
            syntaxOperator = "info";
            syntaxPunctuation = "subtext";

            thinkingOff = "outlineVariant";
            thinkingMinimal = "outline";
            thinkingLow = "secondary";
            thinkingMedium = "info";
            thinkingHigh = "primary";
            thinkingXhigh = "tertiary";
            thinkingMax = "error";

            bashMode = "info";
            pythonMode = "warning";

            statusLineBg = "lowest";
            statusLineSep = "outlineVariant";
            statusLineModel = "primary";
            statusLinePath = "secondary";
            statusLineGitClean = "success";
            statusLineGitDirty = "warning";
            statusLineContext = "tertiary";
            statusLineSpend = "info";
            statusLineStaged = "success";
            statusLineDirty = "warning";
            statusLineUntracked = "error";
            statusLineOutput = "subtext";
            statusLineCost = "tertiary";
            statusLineSubagents = "primary";
          };
          export = {
            pageBg = "base";
            cardBg = "low";
            infoBg = "container";
          };
        };
    };
  };
}
