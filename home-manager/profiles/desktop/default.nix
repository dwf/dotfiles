{
  config,
  lib,
  pkgs,
  ...
}:
let
  # swayidle runs its commands with a PATH holding only bash (see the
  # home-manager swayidle module), so every command needs an absolute path.
  niri = lib.getExe config.programs.niri.package;
  pidof = "${pkgs.procps}/bin/pidof";
  lockCmd = "${pidof} swaylock || ${lib.getExe' config.programs.swaylock.package "swaylock"} -f"; # ./swaylock.nix
  # Block lid suspend first if docked (see ./docked-idle.nix); the start
  # returns once the block is held.
  powerOffMonitors = lib.concatStringsSep "; " [
    "${pkgs.systemd}/bin/systemctl --user start lid-inhibit-docked-idle.service"
    "${niri} msg action power-off-monitors"
  ];
  powerOnMonitors = "${niri} msg action power-on-monitors";
in
{
  imports = [
    ./apps.nix
    ./color-temperature.nix
    ./cursors.nix
    ./docked-idle.nix
    ./keychain.nix
    ./mako.nix
    ./rofi.nix
    ./swaylock.nix
    ./theme.nix
    ./waybar.nix
    ../niri
  ];

  home.packages = with pkgs; [
    wl-clipboard
  ];

  # A variety of environment variables that make apps behave. niri sets
  # XDG_CURRENT_DESKTOP itself, which picks its portals (nixos/profiles/desktop.nix).
  home.sessionVariables = {
    GDK_BACKEND = "wayland";
    XDG_SESSION_TYPE = "wayland";
    QT_QPA_PLATFORM = "wayland";
    NIXOS_OZONE_WL = "1";
  };

  services = {
    swayidle = {
      enable = true;
      events = {
        "before-sleep" = lockCmd;
      };
      timeouts = [
        {
          timeout = 240;
          command = lockCmd;
        }
        {
          timeout = 180;
          command = powerOffMonitors;
          resumeCommand = powerOnMonitors;
        }
        # While locked, power the monitors back off soon after they were woken
        # and left at the lock screen.
        {
          timeout = 15;
          command = "${pidof} swaylock >/dev/null && { ${powerOffMonitors}; }";
          resumeCommand = powerOnMonitors;
        }
        # {
        #   timeout = 60;
        #   command = "${pkgs.light}/bin/light -O; ${pkgs.light}/bin/light -S 0.5";
        #   resumeCommand = "${pkgs.light}/bin/light -I";
        # }
      ];
    };

    wpaperd = {
      enable = true;
      settings = {
        any.path = "${config.home.homeDirectory}/Pictures/wallpapers/current.jpg";
      };
    };

    swayosd.enable = true;
  };

  # This should obviate running `fc-cache -f`, but did not when upgrading to 25.05.
  fonts.fontconfig.enable = true;
}
