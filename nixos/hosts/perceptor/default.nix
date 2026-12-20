{ inputs, ... }:
{
  boot.initrd.luks.devices.cryptroot.tryEmptyPassphrase = true;

  imports = [
    ./hardware-configuration.nix
    ./jellyfin.nix
    inputs.agentspace.nixosModules.hostVirtiofsdNixStore
  ];

  networking = {
    hostName = "perceptor";
    interfaces.enp1s0.useDHCP = true;  # The rightmost port, closest to power.
  };

  # Serve the Jellyfin container over HTTPS on perceptor's Tailscale domain.
  # tailscaleDomain is injected elsewhere.
  services.tailscale-https-reverse-proxy = {
    enable = true;
    defaultRoute = "10.233.51.2:8096";
  };

  # Socket-activated virtiofsd sharing the host's read-only /nix/store for
  # agentspace microVMs (see vms/agentspace/lib.nix's `nixStoreShareSocket`).
  agentspace.hostVirtiofsdNixStore.enable = true;

  users.users.dwf.extraGroups = [
    # The virtiofsd socket above is group "kvm" (mode 0660).
    "kvm"
  ];

  system.stateVersion = "24.11";
}
