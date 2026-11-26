{
  lib,
  config,
  ...
}:
lib.mkIf (config.programs.herdr.enable or false) {
  programs.claude-code.settings = {
    # herdr already tracks agent state and sends notifications
    preferredNotifChannel = "notifications_disabled";

    # herdr captures the mouse and forwards wheel events, so a constant rate per notch
    # avoids the jumpy speed of Claude Code's auto-detected acceleration
    tui = "fullscreen";
    wheelScrollAccelerationEnabled = false;
    env.CLAUDE_CODE_SCROLL_SPEED = "3";
  };
}
