{
  config,
  lib,
  pkgs,
  ...
}:
let
  palette = import ./palette.nix;
  fonts = import ./fonts.nix;
  inherit (config.lib.formats.rasi) mkLiteral;
in
{
  programs.rofi = {
    enable = true;
    # Arc-Dark's layout, recoloured with tokyonight-moon; selection matches
    # niri's focused border (../niri/default.nix).
    theme = {
      "@import" = "Arc-Dark";
      "*" = lib.mapAttrs (_: mkLiteral) {
        background = palette.bg_dark;
        foreground = palette.fg;
        normal-background = "@background";
        normal-foreground = "@foreground";
        alternate-normal-background = palette.bg;
        alternate-normal-foreground = "@foreground";
        selected-normal-background = palette.blue7;
        selected-normal-foreground = palette.fg;
        active-background = "@background";
        active-foreground = palette.blue;
        alternate-active-background = palette.bg;
        alternate-active-foreground = "@active-foreground";
        selected-active-background = palette.blue7;
        selected-active-foreground = palette.blue;
        urgent-background = "@background";
        urgent-foreground = palette.red;
        alternate-urgent-background = palette.bg;
        alternate-urgent-foreground = "@urgent-foreground";
        selected-urgent-background = palette.red;
        selected-urgent-foreground = palette.bg_dark;
        border-color = palette.blue7;
        separatorcolor = palette.bg_highlight;
        lightbg = palette.bg_highlight;
        lightfg = palette.comment;
        red = palette.red;
        blue = palette.blue;
      };
      window.border-radius = mkLiteral "8px";
      # Rather than the default 50% of the output, which is far too wide on
      # the Dell; about what that is on superion's panel (1128 logical px).
      window.width = mkLiteral "560px";
    };
    plugins = lib.mkDefault (
      with pkgs;
      [
        rofi-calc
        rofi-emoji
      ]
    );
    settings = {
      font = lib.mkDefault "${fonts.sans} ${toString fonts.size}";
      terminal = "alacritty";
      show-icons = true;
      icon-theme = config.gtk.iconTheme.name;
      modi = lib.concatStringsSep "," [
        "calc"
        "drun"
        # "emoji"
        "filebrowser"
        "run"
        "ssh"
      ];
    };
  };
}
