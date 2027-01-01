{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    inputs.niri-flake.nixosModules.niri
  ];

  environment.systemPackages = with pkgs; [
    alsa-utils # for alsamixer
    pavucontrol
    pulseaudio # for pactl
  ];

  services = {
    accounts-daemon.enable = true; # Required for flatpak+xdg
    flatpak.enable = true;
    pipewire = {
      enable = true;
      alsa = {
        enable = true;
        support32Bit = true;
      };
      pulse.enable = true;
      wireplumber.enable = true;
    };
  };

  security.rtkit.enable = true;

  xdg.portal = {
    enable = true; # xdg portal is used for tunneling permissions to flatpak
    # For sessions without their own (DESKTOP-)portals.conf: any portal.
    config.common.default = "*";
    config.niri = {
      default = [
        "gnome"
        "gtk"
      ];
      "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
    };
    extraPortals = [
      pkgs.xdg-desktop-portal-gnome
      pkgs.xdg-desktop-portal-gtk
      pkgs.xdg-desktop-portal-wlr # Backend for wayland roots
    ];
    wlr.enable = true;
  };

  services.printing.enable = true;
  hardware = {
    graphics.enable32Bit = true;
  };

  programs.steam.enable = true;
  fileSystems."/mnt/steam" = {
    inherit (config.fileSystems."/") device fsType;
    options = [
      "defaults"
      "noatime"
      "compress=zstd"
      "autodefrag"
      "subvol=@steam"
      "user"
      "exec"
    ];
  };

  systemd.tmpfiles.rules = [
    "d /mnt/steam 0755 dwf users"
  ];

  # Wayland session: niri compositor, greetd login, and portals.
  nixpkgs.overlays = [
    inputs.niri-flake.overlays.niri
  ];

  programs.niri = {
    enable = true;
    package = pkgs.niri-unstable;
  };
  # The flake's cachix builds niri against its own nixpkgs, not ours, so
  # it would rarely hit; don't trust a third-party substituter for that.
  niri-flake.cache.enable = false;

  services.xserver.enable = false;

  # The virtual consoles' 16 colours, and so tuigreet's, from tokyonight-moon's
  # terminal colours (tokyonight.nvim's extras/alacritty/tokyonight_moon.toml,
  # as used by alacritty): black red green yellow blue magenta cyan white,
  # then their bright variants.
  console.colors = [
    "1b1d2b"
    "ff757f"
    "c3e88d"
    "ffc777"
    "82aaff"
    "c099ff"
    "86e1fc"
    "828bb8"
    "444a73"
    "ff8d94"
    "c7fb6d"
    "ffd8ab"
    "9ab8ff"
    "caabff"
    "b2ebff"
    "c8d3f5"
  ];

  services.greetd = {
    enable = true;
    settings = {
      default_session = {
        # greetd runs this through sh -c. The theme takes ANSI colour names
        # (the palette above): gray and darkgray are white and bright black,
        # white is bright white.
        command = lib.escapeShellArgs [
          "${pkgs.tuigreet}/bin/tuigreet"
          "--remember"
          "--remember-session"
          "--asterisks"
          # Like waybar's clock (home-manager/profiles/desktop/waybar.nix).
          "--time"
          "--time-format"
          "%a %d/%m  %R"
          "--theme"
          (lib.concatStringsSep ";" [
            "text=white"
            "time=magenta"
            "greet=gray"
            "border=darkgray"
            "title=blue"
            "prompt=blue"
            "input=white"
            "action=gray"
            "button=blue"
          ])
        ];
        user = "greeter";
      };
    };
  };

  security.pam.services.swaylock = { };
}
