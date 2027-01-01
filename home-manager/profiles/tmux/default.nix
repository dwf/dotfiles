{ lib, pkgs, ... }:
{
  programs.tmux = {
    enable = true;
    customPaneNavigationAndResize = true; # sets Prefix-hjkl/HJKL mappings.
    baseIndex = 1;
    extraConfig = lib.concatStringsSep "\n" [
      ''
        set -g status-position top
        # Truecolor to the outer terminal. Without this, tmux only learns it
        # from COLORTERM, which ssh doesn't forward, and maps 24-bit colours
        # (starship's palette) to the nearest of 256.
        set -as terminal-features ",alacritty*:RGB"
      ''
      (builtins.readFile ./tmux.conf)
      (builtins.readFile "${pkgs.vimPlugins.tokyonight-nvim}/extras/tmux/tokyonight_moon.tmux")
    ];

    historyLimit = 100000;
    keyMode = "vi";
    terminal = "screen-256color";

    plugins = with pkgs.tmuxPlugins; [
      vim-tmux-navigator
    ];
  };
}
