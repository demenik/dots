{
  lib,
  config,
  ...
}: {
  wayland.windowManager.hyprland.extraConfig =
    lib.mkIf config.wayland.windowManager.hyprland.enable
    # lua
    ''
      local internal_monitor = "eDP-1"
      local external_workspace = "10"
      local workspace_rules = {}

      local function find_target(removed)
        local removed_name = removed and removed.name
        local candidates = {}
        for _, m in ipairs(hl.get_monitors()) do
          if m.name ~= internal_monitor and m.name ~= removed_name and not m.is_mirror then
            table.insert(candidates, m.name)
          end
        end
        table.sort(candidates)
        return candidates[1] or internal_monitor
      end

      local function place_external_workspace(removed)
        local target = find_target(removed)

        for name, rule in pairs(workspace_rules) do
          if name ~= target then
            rule:set_enabled(false)
          end
        end
        if workspace_rules[target] then
          workspace_rules[target]:set_enabled(true)
        else
          workspace_rules[target] = hl.workspace_rule({ workspace = external_workspace, monitor = target })
        end

        local ws = hl.get_workspace(external_workspace)
        if ws and not (ws.monitor and ws.monitor.name == target) then
          hl.dispatch(hl.dsp.workspace.move({ workspace = external_workspace, monitor = target }))
        end
      end

      hl.on("hyprland.start", function()
        place_external_workspace()
      end)
      hl.on("config.reloaded", function()
        place_external_workspace()
      end)
      hl.on("monitor.added", function()
        place_external_workspace()
      end)
      hl.on("monitor.layout_changed", function()
        place_external_workspace()
      end)
      hl.on("monitor.removed", place_external_workspace)
    '';
}
