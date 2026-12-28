{ config, pkgs, ... }:
{
  home.pointerCursor = {
    enable = true;
    name = "capitaine-cursors";
    package = pkgs.capitaine-cursors;
    x11.enable = config.xsession.enable;
  };
}
