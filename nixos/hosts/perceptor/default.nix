{ pkgs, inputs, ... }: {
  boot.initrd.luks.devices.cryptroot.tryEmptyPassphrase = true;

  imports = [
    ../../profiles/global.nix
    ../../modules/tailscale-https.nix
    ./hardware-configuration.nix
    ../../profiles/btrfs.nix
    ../../profiles/zsh.nix
    ./home-assistant.nix
    ./git.nix
    ./jellyfin.nix
    ./rss.nix
    ./unifi-os-vm.nix
    inputs.agentspace.nixosModules.hostVirtiofsdNixStore
  ];

  networking = {
    hostName = "perceptor";

    # Create a bridge in order to run the UniFi controller VM on the LAN.
    useDHCP = false;
    bridges.br0.interfaces = [ "enp1s0" ];
    # Layer-2 VLAN 50 (services network, 10.0.50.x) subinterface on br0 for
    # macvlan-attached containers; the host itself takes no IP on VLAN 50.
    vlans.vlan50 = {
      id = 50;
      interface = "br0";
    };
    interfaces = {
      enp1s0.useDHCP = false;
      br0.useDHCP = true;
      vlan50.useDHCP = false;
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

  virtualisation.libvirtd = {
    enable = true;
    onBoot = "ignore"; # Let `virsh autostart` control which VMs boot
    onShutdown = "shutdown"; # Clean ACPI/guest-agent shutdown instead of RAM suspend
    shutdownTimeout = 120; # Give UniFi's databases time to flush on host reboot
    allowedBridges = [ "br0" ];
    qemu = {
      package = pkgs.qemu_kvm;
      runAsRoot = true;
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
    # Lets dwf run virsh/virt-manager against qemu:///system without sudo; the
    # UniFi OS VM itself is provisioned by a root service either way.
    "libvirtd"
  ];

  system.stateVersion = "24.11";
}
