# Closed-lid docking relies on logind seeing an external display, but the
# monitor can drop its hotplug signal in standby. Once swayidle powers the
# monitors off, logind's periodic lid recheck then finds no external display
# and suspends. While the monitors are idle-off, block logind's lid handling
# if we were docked going in, until activity resumes or mains power goes away.
{ lib, pkgs, ... }:
let
  systemd = "${pkgs.systemd}/bin";
  unit = "lid-inhibit-docked-idle.service";

  isDocked = pkgs.writeShellScript "is-docked" ''
    [ "$(${systemd}/busctl get-property org.freedesktop.login1 \
      /org/freedesktop/login1 org.freedesktop.login1.Manager Docked)" = "b true" ]
  '';

  # Runs for as long as any mains supply is online.
  whileOnMains = pkgs.writeShellScript "while-on-mains" ''
    on_mains() {
      for s in /sys/class/power_supply/*; do
        [ -r "$s/online" ] || continue
        read -r type < "$s/type" || continue
        read -r online < "$s/online" || continue
        [ "$type" = Mains ] && [ "$online" = 1 ] && return 0
      done
      return 1
    }
    while on_mains; do ${pkgs.coreutils}/bin/sleep 5; done
  '';
in
{
  systemd.user.services.lid-inhibit-docked-idle = {
    Unit.Description = "Block lid suspend while docked and monitors are idle-off";
    Service = {
      Type = "simple";
      ExecCondition = isDocked;
      ExecStart = lib.escapeShellArgs [
        "${systemd}/systemd-inhibit"
        "--what=handle-lid-switch"
        "--who=swayidle"
        "--why=External monitor may disconnect in standby"
        "--mode=block"
        whileOnMains
      ];
    };
  };

  # One second ahead of the profile's 180 s power-off-monitors timeout, so
  # Docked is checked while the external monitor is still awake.
  services.swayidle.timeouts = [
    {
      timeout = 179;
      command = "${systemd}/systemctl --user start ${unit}";
      resumeCommand = "${systemd}/systemctl --user stop ${unit}";
    }
  ];
}
