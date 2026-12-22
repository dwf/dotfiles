{ modulesPath, ... }:
{
  imports = [
    "${modulesPath}/installer/cd-dvd/installation-cd-graphical-gnome.nix"
    "${modulesPath}/installer/cd-dvd/channel.nix"
  ];

  nixpkgs.hostPlatform = "x86_64-linux";

  # clone-config.nix only picks up installer modules passed at the top level
  # of nixosSystem, so list the ones imported above for the live ISO's
  # /etc/nixos/configuration.nix.
  installer.cloneConfigIncludes = [
    "<nixpkgs/nixos/modules/installer/cd-dvd/installation-cd-graphical-gnome.nix>"
    "<nixpkgs/nixos/modules/installer/cd-dvd/channel.nix>"
  ];

  services.openssh = {
    enable = true;
    settings.PermitRootLogin = "yes";
  };
}
