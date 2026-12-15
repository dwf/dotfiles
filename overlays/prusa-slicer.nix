# Overlay: bump prusa-slicer 2.9.7 -> 2.9.8.
#
# Only takes effect while nixpkgs still ships exactly 2.9.7; once that
# changes this passes the nixpkgs package through untouched and warns
# instead, as a reminder to drop it.
final: prev:
let
  expected = "2.9.7";
  inherit (prev.prusa-slicer) version;
in
{
  prusa-slicer =
    if version == expected then
      prev.prusa-slicer.overrideAttrs (
        finalAttrs: _: {
          version = "2.9.8";
          src = final.fetchFromGitHub {
            owner = "prusa3d";
            repo = "PrusaSlicer";
            rev = "version_${finalAttrs.version}";
            hash = "sha256-L0Kt8x9Z4E3Hex46quRTcAZiGnPsbcc1DY7LXa5ANzQ=";
          };
        }
      )
    else
      final.lib.warn (
        "overlays/prusa-slicer.nix: nixpkgs prusa-slicer is ${version}, not ${expected}; "
        + "the 2.9.8 bump is no longer applied and this overlay can be removed."
      ) prev.prusa-slicer;
}
