{ pkgs, lib, ... }:
let
  fonts = import ./fonts.nix;
in
{
  home.packages = with pkgs; [
    # joypixels
    libnotify
    # N.B. nix-community/home-manager#6160
    noto-fonts
    inter
    nerd-fonts.dejavu-sans-mono
    nerd-fonts.symbols-only
    nerd-fonts.fantasque-sans-mono
    nerd-fonts.jetbrains-mono
  ];

  programs.alacritty = {
    enable = true;
    settings = {
      general.import = [
        "${pkgs.vimPlugins.tokyonight-nvim}/extras/alacritty/tokyonight_moon.toml"
      ];
      font.normal = {
        family = fonts.mono;
        style = "Regular";
      };
      font.size = fonts.size;
      window = {
        opacity = 0.675;
        # Scaled by the output scale, so logical pixels.
        padding = {
          x = 6;
          y = 6;
        };
        # Spread leftover space (less than a cell) evenly around the grid,
        # rather than all at the right and bottom edges.
        dynamic_padding = true;
      };
      env.TERM = "xterm-256color";
    };
  };

  # Enabling via programs.google-chrome currently broken.
  # https://github.com/nix-community/home-manager/issues/1383#issuecomment-873393000
  programs.chromium = {
    enable = true;
    package = pkgs.google-chrome.override {
      # TODO(dwf): This should be done by writing out chrome-flags.conf.
      commandLineArgs = "--enable-gpu-rasterization --enable-features=VaapiVideoDecoder";
    };
  };

  programs.zk = {
    enable = true;
    settings = {
      tool.fzf-preview = "bat -p --color always {-1}";
    };
  };

  programs.feh.enable = true;
}
