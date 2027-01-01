{ config, pkgs, ... }:
{
  home.pointerCursor = {
    enable = true;
    name = "capitaine-cursors";
    package = pkgs.capitaine-cursors;
    # What niri has drawn all along (its default); it scales this by each
    # output's scale, so it's 48 pixels on superion's panel.
    size = 24;
    x11.enable = config.xsession.enable;
  };
}
