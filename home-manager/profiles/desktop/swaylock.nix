# Lock screen: the wallpaper, with an unlock indicator in the tokyonight-moon
# palette. Read by every `swaylock` invocation (./default.nix,
# ../niri/binds.nix) from ~/.config/swaylock/config.
{ config, lib, ... }:
let
  palette = import ./palette.nix;
  # swaylock takes rrggbb[aa] colours.
  c = name: lib.removePrefix "#" palette.${name};
  transparent = "00000000";
in
{
  programs.swaylock = {
    enable = true;
    settings = {
      # A missing or unreadable image only logs an error; swaylock still
      # locks, over the colour below.
      image = config.services.wpaperd.settings.any.path;
      scaling = "fill";
      color = c "bg_dark";

      font = "DejaVuSansM Nerd Font";
      indicator-radius = 80;
      indicator-thickness = 6;
      show-failed-attempts = true;
      line-uses-inside = true;
      separator-color = transparent;

      inside-color = "${c "bg_dark"}cc";
      ring-color = c "blue7";
      text-color = c "fg";
      key-hl-color = c "blue";
      bs-hl-color = c "red";

      inside-clear-color = "${c "bg_dark"}cc";
      ring-clear-color = c "yellow";
      text-clear-color = c "yellow";

      inside-ver-color = "${c "bg_dark"}cc";
      ring-ver-color = c "blue";
      text-ver-color = c "blue";

      inside-wrong-color = "${c "bg_dark"}cc";
      ring-wrong-color = c "red";
      text-wrong-color = c "red";

      inside-caps-lock-color = "${c "bg_dark"}cc";
      ring-caps-lock-color = c "orange";
      text-caps-lock-color = c "orange";
      caps-lock-key-hl-color = c "blue";
      caps-lock-bs-hl-color = c "red";
    };
  };
}
