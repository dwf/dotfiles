{ ... }:
let
  palette = import ./palette.nix;
  fonts = import ./fonts.nix;
in
{
  services.mako = {
    enable = true;
    # Styled like niri's windows (../niri/default.nix).
    settings = {
      font = "${fonts.sans} ${toString fonts.size}";
      background-color = palette.bg_dark;
      text-color = palette.fg;
      border-color = palette.blue7;
      border-size = 1;
      border-radius = 8;
      progress-color = "over ${palette.bg_highlight}";
      padding = "8";
      # 9px between notifications; outer-margin adds to it at the edges, for
      # 18px from waybar and the screen side.
      margin = "9";
      outer-margin = "9";

      "urgency=high".border-color = palette.red;
    };
  };
}
