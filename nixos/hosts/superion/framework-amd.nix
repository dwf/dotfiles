{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  # The fingerprint reader is in the power button, out of reach with the lid
  # closed (e.g. docked), where pam_fprintd would otherwise hold up password
  # entry until it times out. Exits 0 iff logind reports the lid closed.
  lidClosed = pkgs.writeShellScript "lid-closed" ''
    [ "$(${config.systemd.package}/bin/busctl get-property \
      org.freedesktop.login1 /org/freedesktop/login1 \
      org.freedesktop.login1.Manager LidClosed)" = "b true" ]
  '';

  # Run before pam_fprintd and skip it (success=1) while the lid is closed;
  # any failure, including the check itself, falls through to fprintd.
  skipFprintdWhenLidClosed = service: {
    order = config.security.pam.services.${service}.rules.auth.fprintd.order - 1;
    control = "[success=1 default=ignore]";
    modulePath = "${config.security.pam.package}/lib/security/pam_exec.so";
    args = [
      "quiet"
      "${lidClosed}"
    ];
  };
in
{
  imports = [
    inputs.nixos-hardware.nixosModules.framework-13-7040-amd
    ../../profiles/amd.nix
  ];
  boot.kernelParams = [
    "amd_pstate=active"
    # Removed: "amdgpu.ppfeaturemask=0xffffffff"
    "amdgpu.sg_display=0"
    "cpufreq.default_governor=powersave"
    "initcall_blacklist=cpufreq_gov_userspace_init,cpufreq_gov_performance_init"
    "pcie_aspm=force"
    "pcie_aspm.policy=powersupersave"
  ];
  boot.kernelPackages = pkgs.linuxPackages_latest;

  hardware = {
    # Workaround for nix-hardware module
    framework.amd-7040.preventWakeOnAC = true;

    bluetooth = {
      enable = true;
      powerOnBoot = false;
    };
  };

  security.pam.services =
    lib.genAttrs [ "swaylock" "sudo" ] (service: {
      rules.auth.skip-fprintd-lid-closed = skipFprintdWhenLidClosed service;
    })
    // {
      # Password-only login (greetd/tuigreet substacks login's auth): a
      # fingerprint login never hands pam_gnome_keyring a password, leaving
      # the keyring locked.
      login.fprintAuth = false;
    };

  powerManagement = {
    cpuFreqGovernor = lib.mkDefault "powersave";
    powertop = {
      enable = true; # Run powertop on boot
      # --auto-tune overrides the udev rule below for devices already
      # connected at boot; replay it afterwards.
      postStart = ''
        ${config.systemd.package}/bin/udevadm trigger --settle --action=change \
          --subsystem-match=usb --attr-match=bInterfaceClass=03
      '';
    };
  };

  services = {
    # powertop --auto-tune autosuspends every USB device. Suspended, input
    # devices and the hubs in front of them lose the events that wake them:
    # stuck keys (missing releases), and mice that ignore motion until a
    # click. Keep devices with an HID boot keyboard (01) or mouse (02)
    # interface awake; a hub can't suspend while a device below it is
    # active, so the hubs in between stay awake too.
    udev.extraRules = ''
      ACTION=="add|change", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_interface", ATTR{bInterfaceClass}=="03", ATTR{bInterfaceProtocol}=="0[12]", RUN+="${pkgs.runtimeShell} -c 'echo on > /sys%p/../power/control'"
    '';

    blueman.enable = true;
    fprintd.enable = true;
    power-profiles-daemon.enable = true;
    thermald.enable = true;

    fwupd = {
      enable = true;
      extraRemotes = [ "lvfs-testing" ]; # Some framework firmware is still in testing
    };
  };
}
