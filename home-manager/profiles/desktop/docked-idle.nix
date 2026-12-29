# Closed-lid docking relies on logind seeing an external display, but the
# monitor can drop its hotplug signal in standby. Once the monitors are
# powered off (by swayidle, or by the lock binding in ../niri/binds.nix),
# logind's periodic lid recheck then finds no external display and suspends.
#
# Whenever the monitors are about to be powered off, block logind's lid
# handling if we're docked, until activity resumes (powered-off monitors
# imply idleness, since any input powers them back on) or mains power goes
# away. Undocked, a closed lid suspends as usual. Harmless without a lid.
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

  # ExecStartPost: wait (up to 2 s) until logind lists the block taken by
  # systemd-inhibit (PID $1), so `systemctl start` only returns once it's
  # in effect. Monitors can drop off within milliseconds of powering off.
  waitUntilHeld = pkgs.writeShellScript "wait-until-lid-inhibit-held" ''
    for ((i = 0; i < 40; i++)); do
      ${systemd}/systemd-inhibit --list --no-legend \
        | ${lib.getExe pkgs.gnugrep} -Eq "[[:space:]]$1[[:space:]].*handle-lid-switch" && exit 0
      ${pkgs.coreutils}/bin/sleep 0.05
    done
    echo "lid inhibitor (PID $1) still not listed after 2 s" >&2
  '';
in
{
  systemd.user.services.lid-inhibit-docked-idle = {
    Unit.Description = "Block lid suspend while docked and monitors are off";
    Service = {
      Type = "simple";
      ExecCondition = isDocked;
      ExecStartPost = "${waitUntilHeld} \$MAINPID";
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

  services.swayidle.timeouts = [
    # One second ahead of power-off-monitors at 180 s (./default.nix).
    {
      timeout = 179;
      command = "${systemd}/systemctl --user start ${unit}";
    }
    # Fires only to arm `resume`: stop on the first activity after a short
    # idle spell, which covers both the idle path and the lock binding.
    {
      timeout = 10;
      command = "true";
      resumeCommand = "${systemd}/systemctl --user stop ${unit}";
    }
  ];
}
