{ lib, pkgs, ... }:
{
  programs.rofi = {
    enable = true;
    theme = "Arc-Dark";
    plugins = lib.mkDefault (
      with pkgs;
      [
        rofi-calc
        rofi-emoji
      ]
    );
    settings = {
      font = lib.mkDefault "DejaVu Sans Mono 8";
      terminal = "alacritty";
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
