# Lock screen (swaylock-effects): a blurred screenshot, with a clock and
# unlock indicator in the tokyonight-moon palette. Read by every `swaylock`
# invocation (./default.nix, ../niri/binds.nix) from
# ~/.config/swaylock/config.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  palette = import ./palette.nix;
  fonts = import ./fonts.nix;
  # swaylock takes rrggbb[aa] colours.
  c = name: lib.removePrefix "#" palette.${name};
  transparent = "00000000";
in
{
  programs.swaylock = {
    enable = true;
    package = pkgs.swaylock-effects;
    settings = {
      # Each output's screenshot (via niri's wlr-screencopy) takes precedence
      # over the wallpaper, which is the fallback if capture fails. A
      # missing or unreadable image only logs an error; swaylock still locks,
      # over the colour below.
      screenshots = true;
      image = config.services.wpaperd.settings.any.path;
      scaling = "fill";
      color = c "bg_dark";
      # A box blur (radius x passes; the radius is also multiplied by the
      # output scale) whose cost grows with passes but not radius, and which
      # runs before the lock screen shows: widen the radius rather than add
      # passes. 3 passes already approximate a Gaussian.
      effect-blur = "25x3";
      effect-vignette = "0.5:0.5";

      # Always shown, with the time and date like waybar's clock.
      indicator = true;
      clock = true;
      timestr = "%R";
      datestr = "%a %d/%m";

      font = fonts.sans;
      indicator-radius = 100;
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
