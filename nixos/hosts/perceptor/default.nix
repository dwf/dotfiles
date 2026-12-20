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

    # Create a bridge in order to run the UniFi controller VM on the LAN.
    useDHCP = false;
    bridges.br0.interfaces = [ "enp1s0" ];
    interfaces = {
      enp1s0.useDHCP = false;
      br0.useDHCP = true;
    };
  };

  # Keep L2 bridged VM traffic out of the host's iptables/nftables chains
  # even if Docker or Podman loads br_netfilter on the same host.
  boot = {
    kernelModules = [ "br_netfilter" ];
    kernel.sysctl = {
      "net.bridge.bridge-nf-call-iptables" = 0;
      "net.bridge.bridge-nf-call-ip6tables" = 0;
      "net.bridge.bridge-nf-call-arptables" = 0;
    };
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
