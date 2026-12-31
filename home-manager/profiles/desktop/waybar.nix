{ lib, ... }:
let
  palette = import ./palette.nix;
  fonts = import ./fonts.nix;
in
{
  # Its fonts are installed in ./apps.nix.

  # xdg.configFile."fontconfig/conf.d/10-nerd-font-symbols.conf".text = ''
  #   <?xml version="1.0"?>
  #   <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
  #   <fontconfig>
  #     <alias>
  #       <family>monospace</family>
  #       <prefer><family>Symbols Nerd Font Mono</family></prefer>
  #     </alias>
  #     <alias>
  #       <family>sans-serif</family>
  #       <prefer><family>Symbols Nerd Font</family></prefer>
  #     </alias>
  #     <alias>
  #       <family>serif</family>
  #       <prefer><family>Symbols Nerd Font</family></prefer>
  #     </alias>
  #   </fontconfig>
  # '';

  programs.waybar = {
    enable = true;

    settings.mainBar = {
      layer = "top";
      position = "top"; # niri's default config spawns waybar at the top; change to "bottom" if you prefer
      height = 26;
      spacing = 4;

      modules-left = [
        "niri/workspaces"
        "niri/window"
      ];
      modules-center = [ "clock" ];
      modules-right = [
        # Hidden unless something is in use or has failed.
        "privacy"
        "systemd-failed-units"
        "idle_inhibitor"
        "power-profiles-daemon"
        "network"
        "bluetooth"
        "pulseaudio"
        "battery"
        "tray"
      ];

      "niri/workspaces" = {
        format = "{icon}";
        format-icons = {
          active = "󰝥";
          focused = "󰝥";
          default = "󰝦";
          urgent = "󰀨";
        };
      };

      "niri/window" = {
        format = "{}";
        max-length = 60;
        separate-outputs = true;
      };

      clock = {
        format = "󰅐  {:%a %d/%m  %R}";
        tooltip-format = "<tt><small>{calendar}</small></tt>";
      };

      network = {
        format-wifi = "󰖩  {essid}";
        format-ethernet = "󰈀  {ifname}";
        format-disconnected = "󰤭  offline";
        tooltip-format = "{ifname}  {ipaddr}";
        on-click = "";
      };

      pulseaudio = {
        format = "{icon}  {volume}%";
        format-muted = "󰝟  muted";
        format-icons.default = [
          "󰕿"
          "󰖀"
          "󰕾"
        ];
        on-click = "pavucontrol"; # or wpctl / your mixer of choice
      };

      # Microphone, camera and screen sharing in use.
      privacy = {
        icon-size = 14;
      };

      systemd-failed-units = {
        format = "󰀦  {nr_failed}";
      };

      # Click to keep swayidle (./default.nix) from blanking and locking. niri
      # honours it while the bar is on screen, i.e. not under a fullscreen
      # window.
      idle_inhibitor = {
        format = "{icon}";
        format-icons = {
          activated = "󰅶";
          deactivated = "󰛊";
        };
        tooltip-format-activated = "Staying awake";
        tooltip-format-deactivated = "Idling as usual";
      };

      # Click to cycle profiles.
      power-profiles-daemon = {
        format = "{icon}";
        format-icons = {
          power-saver = "󰌪";
          balanced = "󰗑";
          performance = "󰉁";
          default = "󰗑";
        };
      };

      bluetooth = {
        # Hidden while off or absent; just the icon until something connects.
        format = "󰂯";
        format-off = "";
        format-disabled = "";
        format-no-controller = "";
        format-connected = "󰂱  {device_alias}";
        format-connected-battery = "󰂱  {device_alias} {device_battery_percentage}%";
        tooltip-format-connected = "{device_enumerate}";
        tooltip-format-enumerate-connected = "{device_alias}";
      };

      # Remove this whole block on a desktop with no battery.
      battery = {
        format = "{icon}  {capacity}%";
        format-charging = "󰂄  {capacity}%";
        format-icons = [
          "󰁺"
          "󰁼"
          "󰁾"
          "󰂀"
          "󰂂"
        ];
        states = {
          warning = 30;
          critical = 15;
        };
      };

      tray = {
        icon-size = 16;
        spacing = 8;
      };
    };

    # tokyonight-moon (./palette.nix), exposed to the stylesheet as GTK
    # named colours (@blue etc.).
    style =
      lib.concatStrings (lib.mapAttrsToList (name: hex: "@define-color ${name} ${hex};\n") palette)
      + ''
        * {
          font-family: "${fonts.sans}", "Symbols Nerd Font", sans-serif;
          font-size: ${toString fonts.size}pt;
          font-weight: normal;
          /* Fixed-width digits, so the clock and percentages don't shift. */
          font-feature-settings: "tnum";
          min-height: 0;
        }

        window#waybar {
          background: transparent;
          color: @fg;
        }

        /* Each cluster of modules floats as its own rounded pill. */
        .modules-left,
        .modules-center,
        .modules-right {
          background-color: alpha(@bg_dark, 0.92);
          border-radius: 10px;
          /* Like windows under niri (../niri/default.nix): flush with the
             screen's sides, with its gap between the bar and windows. */
          margin: 3px 0 0 0;
          padding: 0 4px;
        }

        #workspaces button {
          padding: 0 7px;
          margin: 3px 2px;
          color: @comment;
          background: transparent;
          border-radius: 8px;
          transition: all 0.2s ease;
        }
        #workspaces button:hover {
          color: @fg;
          background-color: @bg_highlight;
        }
        #workspaces button.active,
        #workspaces button.focused {
          color: @bg_dark;
          background-color: @blue;
        }
        #workspaces button.urgent {
          color: @bg_dark;
          background-color: @red;
        }

        #window     { color: @cyan;    padding: 0 8px; }
        #clock      { color: @magenta; padding: 0 9px; }
        #network    { color: @green;   padding: 0 8px; }
        #pulseaudio { color: @yellow;  padding: 0 8px; }
        #privacy    { padding: 0 8px; }
        #privacy-item { color: @red; }
        #systemd-failed-units { color: @red; padding: 0 8px; }
        #idle_inhibitor { color: @comment; padding: 0 8px; }
        #idle_inhibitor.activated { color: @yellow; }
        /* Its icons differ in width (performance's is half the others'),
           which would shift everything to its left; fit the widest. */
        #power-profiles-daemon { color: @fg_dark; padding: 0 8px; min-width: 1em; }
        #power-profiles-daemon.power-saver { color: @green; }
        #power-profiles-daemon.performance { color: @orange; }
        #bluetooth  { color: @blue;    padding: 0 8px; }
        #battery    { color: @green;   padding: 0 8px; }
        #battery.warning  { color: @orange; }
        #battery.critical { color: @red; }
        #tray       { padding: 0 8px; }

        /* Collapse the window title pill when nothing is focused. */
        window#waybar.empty #window { background: transparent; padding: 0; }

        tooltip {
          background-color: @bg_dark;
          border: 1px solid @blue;
          border-radius: 8px;
        }
        tooltip label { color: @fg; }
      '';
  };
}
