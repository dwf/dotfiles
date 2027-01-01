# Notifications (through mako) on plugging in and unplugging, and on a low
# battery, with time remaining.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  powerNotify = pkgs.writeShellApplication {
    name = "power-notify";
    runtimeInputs = with pkgs; [
      coreutils
      libnotify
    ];
    text = builtins.readFile ./power-notify.sh;
  };
  target = config.wayland.systemd.target;
in
{
  systemd.user.services.power-notify = {
    Unit = {
      Description = "Notify on power supply changes and low battery";
      PartOf = [ target ];
      After = [ target ];
    };
    Service = {
      ExecStart = lib.getExe powerNotify;
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ target ];
  };
}
