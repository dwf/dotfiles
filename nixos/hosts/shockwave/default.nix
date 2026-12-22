{
  config,
  inputs,
  pkgs,
  ...
}:
let
  kernelModules = [
    "i2c-dev"
    "i2c-bcm2835"
  ];
in
{
  imports = [
    ../../profiles/global.nix
    ../../profiles/disable-efi.nix
    inputs.nixos-hardware.nixosModules.raspberry-pi-4
    inputs.nixos-hardware.nixosModules.common-pc-ssd
    ../../modules/auto-abcde.nix
    ../../modules/tailscale-https.nix
    ./hardware-configuration.nix
    ./scanner.nix
  ];

  networking = {
    hostName = "shockwave";
    networkmanager.enable = true;
  };

  boot = {
    extraModulePackages = with config.boot.kernelPackages; [ rtl88x2bu ];

    # Serial console on GPIO, even though I'm not using it currently.
    kernelParams = [
      "8250.nr_uarts=1"
      "console=ttyAMA0,115200"
      "console=tty1"
    ];

    loader.generic-extlinux-compatible.enable = true;

    # Load the appropriate driver for the I2C controller.
    inherit kernelModules;

    initrd = {
      inherit kernelModules;
    };
  };

  environment.systemPackages = with pkgs; [
    speedtest-cli
    wirelesstools
  ];

  hardware.i2c.enable = true;
  hardware.raspberry-pi."4".i2c1.enable = true;
  services = {
    hardware.argonone.enable = true;
    auto-abcde = {
      enable = true;
      outputPath = "/data/music";
      maxEncoderProcesses = 4;
    };
  };

  system.stateVersion = "21.11";
}
