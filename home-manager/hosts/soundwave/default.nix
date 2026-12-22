{ pkgs, ... }:
{
  imports = [
    ../.
    ../../profiles/neovim.nix
    ../../profiles/desktop
  ];

  home.packages = with pkgs; [ calibre ];
}
