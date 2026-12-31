{
  config,
  inputs,
  pkgs,
  ...
}:
{
  imports = [
    inputs.niri-flake.homeModules.niri
    ./binds.nix
    ./window-rules.nix
  ];
  nixpkgs.overlays = [
    inputs.niri-flake.overlays.niri
  ];

  home.packages = with pkgs; [
    waybar
    xwayland-satellite
  ];

  programs.niri = {
    enable = true;
    package = pkgs.niri-unstable;
    settings = {
      # Colours from tokyonight-moon, the palette used by the terminal side.
      layout = {
        # Matches the margin around waybar's pills (../desktop/waybar.nix).
        gaps = 6;
        focus-ring.enable = false;
        # Drawn inside the window, so unlike the focus ring it never
        # overlaps neighbours at small gaps.
        border = {
          enable = true;
          width = 2;
          active.color = "#82aaff"; # blue
          inactive.color = "#2f334d"; # bg_highlight
          urgent.color = "#ff757f"; # red
        };
        shadow.enable = true;
        # Workspaces are drawn opaque over the backdrop by default, which
        # would hide the wallpaper once it's placed there (below).
        background-color = "transparent";
      };
      # Show the wallpaper behind the overview and between workspaces,
      # instead of a flat backdrop colour. It stays put rather than moving
      # with workspaces.
      layer-rules = [
        {
          matches = [ { layer = "background"; } ];
          place-within-backdrop = true;
        }
      ];
      outputs."eDP-1".scale = 2.0;
      prefer-no-csd = true;
      input = {
        keyboard = {
          xkb = {
            layout = "us";
            options = "compose:ralt";
          };

          repeat-delay = 300; # ms before repeat starts
          repeat-rate = 50; # characters per second
        };
        touchpad = {
          tap = false;
          natural-scroll = false;
          scroll-method = "two-finger";
          click-method = "clickfinger";
          tap-button-map = "left-right-middle";
          middle-emulation = true;
          disabled-on-external-mouse = false;
        };
      };
      spawn-at-startup = [
        { command = [ "waybar" ]; }
      ];
      debug = {
        # Workaround for https://github.com/YaLTeR/niri/issues/1948
        deactivate-unfocused-windows = [ ];
      };
    };
  };
}
