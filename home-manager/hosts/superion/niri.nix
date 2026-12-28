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

  # Output name -> extra KDL nodes for that output's `layout {}` block.
  outputLayouts = {
    "eDP-1" = [
      (kdl.plain "default-column-width" [ (kdl.leaf "proportion" 0.5) ])
    ];
    "Dell Inc. DELL S2725QS 9RBGT84" = [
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
      name = lib.head node.arguments;
    in
    if node.name == "output" && outputLayouts ? ${name} then
      node // { children = node.children ++ [ (kdl.plain "layout" outputLayouts.${name}) ]; }
    else
      node;
in
{
  programs.niri = {
    settings = {
      # Ensure each output in outputLayouts gets an `output` node to extend.
      outputs = lib.mapAttrs (_: _: { }) outputLayouts;

      # Other apps open at the same width on every output, overriding the
      # per-output defaults above.
      window-rules = [
        {
          matches = [ ];
          excludes = [
            { app-id = "^Alacritty$"; }
          ];
          default-column-width.proportion = 0.5;
        }
      ];
    };

    config = map addOutputLayout options.programs.niri.config.default;
  };
}
