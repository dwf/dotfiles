{
  programs.niri.settings.window-rules = [
    {
      matches = [ ]; # Empty matches = all windows
      draw-border-with-background = false;
      geometry-corner-radius = 8.0;
      clip-to-geometry = true;
    }
    {
      # Alacritty is semi-transparent (../desktop/apps.nix); blur what shows
      # through so text stays readable.
      matches = [ { app-id = "^Alacritty$"; } ];
      background-effect.blur = true;
    }
    {
      matches = [
        {
          app-id = "^steam$";
          title = "^notificationtoasts.*$";
        }
      ];
      default-floating-position = {
        x = 25;
        y = 25;
        relative-to = "bottom-right";
      };
      open-focused = false;
    }
    {
      matches = [
        {
          app-id = "^steam$";
        }
      ];
      open-maximized = true;
    }
    {
      matches = [
        {
          app-id = "^paradox-launcher-v2$";
        }
      ];
      open-fullscreen = true;
      open-maximized = true;
    }
  ];
}
