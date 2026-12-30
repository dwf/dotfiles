{
  config,
  lib,
  pkgs,
  ...
}:
{
  # Configured elsewhere but just in case.
  home.packages = with pkgs; [
    alacritty
    swaylock
    swayosd
  ];

  programs.niri.settings.binds =
    with config.lib.niri.actions;
    let
      s = lib.splitString " ";
      # Block lid suspend if docked (see ../desktop/docked-idle.nix), then
      # power off the monitors. The start returns once the block is held.
      powerOffMonitors = lib.concatStringsSep "; " [
        "systemctl --user start lid-inhibit-docked-idle.service"
        "niri msg action power-off-monitors"
      ];
    in
    {
      # Both take the lid block only after swayidle's stop-on-activity for
      # the key press has run (../desktop/docked-idle.nix), so it isn't
      # released straight away: after the lock, or after a short pause.
      "Mod+Alt+L" = {
        hotkey-overlay.title = "Lock Screen";
        action.spawn = [
          "sh"
          "-c"
          "{ pidof swaylock || swaylock -f -n -c 000000; } && { ${powerOffMonitors}; }"
        ];
      };
      "Mod+Shift+P" = {
        hotkey-overlay.title = "Power Off Monitors";
        action.spawn = [
          "sh"
          "-c"
          "sleep 0.5; ${powerOffMonitors}"
        ];
      };

      # App spawning
      "Mod+Return" = {
        hotkey-overlay.title = "Open a Terminal: alacritty";
        action.spawn = "alacritty";
      };
      "Mod+d" = {
        hotkey-overlay.title = "Run an Application: rofi";
        action.spawn = s "rofi -show drun";
      };
      "Mod+Shift+d" = {
        hotkey-overlay.title = "Run a Command: rofi";
        action.spawn = s "rofi -show run";
      };

      "Mod+Shift+Slash".action = show-hotkey-overlay;
      "Mod+O" = {
        repeat = false;
        action = toggle-overview;
      };
      # Lets apps that grab all keys (e.g. remote desktops) be escaped.
      "Mod+Escape" = {
        allow-inhibiting = false;
        action = toggle-keyboard-shortcuts-inhibit;
      };

      # Screenshots
      "Print".action.screenshot = { };
      "Ctrl+Print".action.screenshot-screen = { };
      "Alt+Print".action.screenshot-window = { };

      # Media keys
      XF86MonBrightnessUp = {
        allow-when-locked = true;
        action.spawn = s "swayosd-client --brightness raise";
      };
      XF86MonBrightnessDown = {
        allow-when-locked = true;
        action.spawn = s "swayosd-client --brightness lower";
      };

      XF86AudioRaiseVolume = lib.mkDefault {
        allow-when-locked = true;
        action.spawn = s "swayosd-client --output-volume raise";
      };
      XF86AudioLowerVolume = lib.mkDefault {
        allow-when-locked = true;
        action.spawn = s "swayosd-client --output-volume lower";
      };
      XF86AudioMute = lib.mkDefault {
        allow-when-locked = true;
        action.spawn = s "swayosd-client --output-volume mute-toggle";
      };
      XF86AudioMicMute = {
        allow-when-locked = true;
        action.spawn = s "swayosd-client --input-volume mute-toggle";
      };
      XF86AudioPlay = {
        allow-when-locked = true;
        action.spawn = s "swayosd-client --playerctl play-pause";
      };
      XF86AudioPause = {
        allow-when-locked = true;
        action.spawn = s "swayosd-client --playerctl play-pause";
      };
      XF86AudioStop = {
        allow-when-locked = true;
        action.spawn = s "swayosd-client --playerctl stop";
      };
      XF86AudioPrev = {
        allow-when-locked = true;
        action.spawn = s "swayosd-client --playerctl prev";
      };
      XF86AudioNext = {
        allow-when-locked = true;
        action.spawn = s "swayosd-client --playerctl next";
      };

      # Focus management
      "Mod+H".action = focus-column-left;
      "Mod+L".action = focus-column-right;
      "Mod+J".action = focus-window-down;
      "Mod+K".action = focus-window-up;

      "Mod+Left".action = focus-column-left;
      "Mod+Right".action = focus-column-right;
      "Mod+Down".action = focus-window-down;
      "Mod+Up".action = focus-window-up;

      "Mod+Home".action = focus-window-top;
      "Mod+End".action = focus-window-bottom;

      "Mod+WheelScrollRight".action = focus-column-right;
      "Mod+WheelScrollLeft".action = focus-column-left;
      "Mod+Shift+WheelScrollDown".action = focus-column-right;
      "Mod+Shift+WheelScrollUp".action = focus-column-left;

      # Monitors (niri's defaults use Mod+Shift, taken by moves here)
      "Mod+Ctrl+H".action = focus-monitor-left;
      "Mod+Ctrl+J".action = focus-monitor-down;
      "Mod+Ctrl+K".action = focus-monitor-up;
      "Mod+Ctrl+L".action = focus-monitor-right;
      "Mod+Ctrl+Left".action = focus-monitor-left;
      "Mod+Ctrl+Down".action = focus-monitor-down;
      "Mod+Ctrl+Up".action = focus-monitor-up;
      "Mod+Ctrl+Right".action = focus-monitor-right;

      "Mod+Ctrl+Shift+H".action = move-column-to-monitor-left;
      "Mod+Ctrl+Shift+J".action = move-column-to-monitor-down;
      "Mod+Ctrl+Shift+K".action = move-column-to-monitor-up;
      "Mod+Ctrl+Shift+L".action = move-column-to-monitor-right;
      "Mod+Ctrl+Shift+Left".action = move-column-to-monitor-left;
      "Mod+Ctrl+Shift+Down".action = move-column-to-monitor-down;
      "Mod+Ctrl+Shift+Up".action = move-column-to-monitor-up;
      "Mod+Ctrl+Shift+Right".action = move-column-to-monitor-right;

      # Move windows
      "Mod+Shift+H".action = move-column-left;
      "Mod+Shift+J".action = move-window-down;
      "Mod+Shift+K".action = move-window-up;
      "Mod+Shift+L".action = move-column-right;

      "Mod+Shift+Left".action = move-column-left;
      "Mod+Shift+Down".action = move-window-to-workspace-down;
      "Mod+Shift+Up".action = move-window-to-workspace-up;
      "Mod+Shift+Right".action = move-column-right;

      "Mod+Ctrl+Home".action = move-column-to-first;
      "Mod+Ctrl+End".action = move-column-to-last;

      "Mod+Ctrl+WheelScrollRight".action = move-column-right;
      "Mod+Ctrl+WheelScrollLeft".action = move-column-left;
      "Mod+Ctrl+Shift+WheelScrollDown".action = move-column-right;
      "Mod+Ctrl+Shift+WheelScrollUp".action = move-column-left;

      # Move windows into or out of the neighbouring column
      "Mod+BracketLeft".action = consume-or-expel-window-left;
      "Mod+BracketRight".action = consume-or-expel-window-right;

      # Floating and tabs
      "Mod+V".action = toggle-window-floating;
      "Mod+Shift+V".action = switch-focus-between-floating-and-tiling;
      "Mod+W".action = toggle-column-tabbed-display;

      # Window size management
      "Mod+Alt+F".action = fullscreen-window;
      "Mod+Shift+F".action = toggle-windowed-fullscreen;
      "Mod+F".action = maximize-column;
      "Mod+R".action = switch-preset-column-width;
      "Mod+Shift+R".action = switch-preset-column-width-back;
      "Mod+Ctrl+Shift+R".action = switch-preset-window-height;
      "Mod+Ctrl+R".action = reset-window-height;
      "Mod+M".action = maximize-window-to-edges;
      "Mod+Ctrl+F".action = expand-column-to-available-width;
      "Mod+C".action = center-column;
      "Mod+Ctrl+C".action = center-visible-columns;
      "Mod+Minus".action = set-column-width "-10%";
      "Mod+Equal".action = set-column-width "+10%";
      "Mod+Shift+Minus".action = set-window-height "-10%";
      "Mod+Shift+Equal".action = set-window-height "+10%";

      # Workspace management
      "Mod+1".action = focus-workspace 1;
      "Mod+2".action = focus-workspace 2;
      "Mod+3".action = focus-workspace 3;
      "Mod+4".action = focus-workspace 4;
      "Mod+5".action = focus-workspace 5;
      "Mod+6".action = focus-workspace 6;
      "Mod+7".action = focus-workspace 7;
      "Mod+8".action = focus-workspace 8;
      "Mod+9".action = focus-workspace 9;
      "Mod+0".action = focus-workspace 10;

      "Mod+Page_Up".action = focus-workspace-up;
      "Mod+Page_Down".action = focus-workspace-down;
      "Mod+I".action = focus-workspace-up;
      "Mod+U".action = focus-workspace-down;
      "Mod+WheelScrollUp" = {
        cooldown-ms = 150;
        action = focus-workspace-up;
      };
      "Mod+WheelScrollDown" = {
        cooldown-ms = 150;
        action = focus-workspace-down;
      };

      "Mod+Ctrl+Page_Up".action = move-column-to-workspace-up;
      "Mod+Ctrl+Page_Down".action = move-column-to-workspace-down;
      "Mod+Ctrl+I".action = move-column-to-workspace-up;
      "Mod+Ctrl+U".action = move-column-to-workspace-down;
      "Mod+Ctrl+WheelScrollUp" = {
        cooldown-ms = 150;
        action = move-column-to-workspace-up;
      };
      "Mod+Ctrl+WheelScrollDown" = {
        cooldown-ms = 150;
        action = move-column-to-workspace-down;
      };

      "Mod+Shift+Page_Up".action = move-workspace-up;
      "Mod+Shift+Page_Down".action = move-workspace-down;
      "Mod+Shift+I".action = move-workspace-up;
      "Mod+Shift+U".action = move-workspace-down;

      # Move window to workspace
      "Mod+Shift+1".action.move-column-to-workspace = [ 1 ];
      "Mod+Shift+2".action.move-column-to-workspace = [ 2 ];
      "Mod+Shift+3".action.move-column-to-workspace = [ 3 ];
      "Mod+Shift+4".action.move-column-to-workspace = [ 4 ];
      "Mod+Shift+5".action.move-column-to-workspace = [ 5 ];
      "Mod+Shift+6".action.move-column-to-workspace = [ 6 ];
      "Mod+Shift+7".action.move-column-to-workspace = [ 7 ];
      "Mod+Shift+8".action.move-column-to-workspace = [ 8 ];
      "Mod+Shift+9".action.move-column-to-workspace = [ 9 ];
      "Mod+Shift+0".action.move-column-to-workspace = [ 10 ];

      # Consume window from right into current column (stack vertically)
      "Mod+Comma".action = consume-window-into-column;

      # Expel focused window from column (make it its own column)
      "Mod+Period".action = expel-window-from-column;

      "Mod+Shift+Q".action = close-window;
      # Quit niri
      "Mod+Control+Backspace".action = quit;
    };
}
