{
  config,
  inputs,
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
    config.common.format = "*";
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

  services.greetd = {
    enable = true;
    settings = {
      default_session = {
        command = "${pkgs.tuigreet}/bin/tuigreet --remember --remember-session";
        user = "greeter";
      };
    };
  };

  security.pam.services.swaylock = { };
}
