# Per-monitor terminal widths: niri window rules can't match on output, but
# layout settings can be overridden per output (niri >= 25.11), so the
# terminal's width comes from the layout and everything else's from a rule.
{
  inputs,
  lib,
  options,
  ...
}:
let
  inherit (inputs.niri-flake.lib) kdl;

  dell = "Dell Inc. DELL S2725QS 9RBGT84";

  # Output name -> extra KDL nodes for that output's `layout {}` block.
  outputLayouts = {
    "eDP-1" = [
      (kdl.plain "default-column-width" [ (kdl.leaf "proportion" 0.5) ])
    ];
    ${dell} = [
      (kdl.plain "default-column-width" [ (kdl.leaf "proportion" 0.25) ])
      (kdl.plain "preset-column-widths" (
        map (kdl.leaf "proportion") [
          (1.0 / 4)
          (1.0 / 3)
          (1.0 / 2)
          (2.0 / 3)
          (3.0 / 4)
        ]
      ))
    ];
  };

  # TODO: niri-flake's settings.outputs.<name> has no `layout` option yet;
  # drop this post-processing once it does.
  addOutputLayout =
    node:
    let
      # Arguments are typed values: { type, value }.
      name = (lib.head node.arguments).value;
    in
    if node.name == "output" && outputLayouts ? ${name} then
      node // { children = node.children ++ [ (kdl.plain "layout" outputLayouts.${name}) ]; }
    else
      node;
in
{
  programs.niri = {
    settings = {
      outputs = lib.mkMerge [
        # Ensure each output in outputLayouts gets an `output` node to extend.
        (lib.mapAttrs (_: _: { }) outputLayouts)
        {
          ${dell} = {
            mode = {
              width = 3840;
              height = 2160;
              refresh = 120.0;
            };
            # VRR only while a window matching a `variable-refresh-rate`
            # rule (below) is on it; niri's own animations don't need it at
            # a fixed 120 Hz.
            variable-refresh-rate = "on-demand";
          };
        }
      ];

      window-rules = [
        {
          # Other apps open at the same width on every output, overriding
          # the per-output defaults above.
          matches = [ ];
          excludes = [
            { app-id = "^Alacritty$"; }
          ];
          default-column-width.proportion = 0.5;
        }
        {
          # Steam games (Proton/XWayland ones report steam_app_<appid>).
          matches = [ { app-id = "^steam_app_"; } ];
          variable-refresh-rate = true;
        }
        {
          # Games whose "fullscreen windowed" mode opens a screen-sized
          # window without requesting fullscreen (their exclusive mode
          # renders blurry). The Last Transmission.
          matches = [ { app-id = "^steam_app_3684440$"; } ];
          open-fullscreen = true;
        }
      ];
    };

    config = map addOutputLayout options.programs.niri.config.default;
  };
}
