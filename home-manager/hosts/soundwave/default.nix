{ pkgs, ... }:
{
  imports = [
    ../.
    ../../profiles/desktop
  ];

  home.packages = with pkgs; [ calibre ];
}
