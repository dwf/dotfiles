{
  pkgs,
  inputs,
  ...
}:

{
  imports = [
    ../../profiles/global.nix
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
    ./ext4-sdcard.nix
    ../../profiles/btrfs.nix
    ../../profiles/desktop.nix
    ./framework-amd.nix
    ../../profiles/laptop.nix
    ../../profiles/zsh.nix
    inputs.agentspace.nixosModules.hostVirtiofsdNixStore
  ];

  # Socket-activated virtiofsd sharing the host's read-only /nix/store,
  # reused across every agentspace microVM launch (see
  # ../../../vms/agentspace/lib.nix's `nixStoreShareSocket`) instead of
  # virtie spinning up a fresh virtiofsd per launch for the ro-store share.
  # `socketGroup` defaults to "kvm", which dwf is already a member of below.
  agentspace.hostVirtiofsdNixStore.enable = true;

  programs.dconf.enable = true;

  networking.hostName = "superion";

  services = {
    mullvad-vpn.enable = true;
    printing = {
      enable = true;
      drivers = [ pkgs.brlaser ];
    };
  };

  security.rtkit.enable = true;

  fileSystems."/nix".options = [ "noatime" ];

  hardware.flipperzero.enable = true;
  # udev rules for flashing/live training ZSA keyboards (Ergodox EZ), granted
  # to the logged-in seat user via uaccess.
  hardware.keyboard.zsa.enable = true;

  # Boot splash: the firmware's (Framework) logo with a spinner, which also
  # asks for the LUKS passphrases. amdgpu is already in the initrd (via
  # nixos-hardware), so it starts at native resolution. Quiet the kernel and
  # systemd so their messages don't cover it.
  boot = {
    plymouth.enable = true;
    consoleLogLevel = 3;
    kernelParams = [
      "quiet"
      "udev.log_level=3"
      "rd.udev.log_level=3"
      "systemd.show_status=auto"
      "rd.systemd.show_status=auto"
    ];
  };

  # This didn't get added to hardware-configuration.nix, for some reason.
  boot.initrd.luks.devices."cryptswap".device =
    "/dev/disk/by-uuid/a550eea0-45e0-47b0-89a3-b5cf85625f62";

  users.users.dwf.extraGroups = [
    "libvirtd"
    "kvm"
  ];

  virtualisation = {
    libvirtd.enable = true;
    spiceUSBRedirection.enable = true;
  };

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "23.11"; # Did you read the comment?
}
