{ pkgs, ... }:
{
  imports = [
    ../.
    ../../profiles/neovim.nix
    ../../profiles/desktop
  ];
}
