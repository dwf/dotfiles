# Config inherited by every single machine I manage with this repository.
{
  lib,
  pkgs,
  ...
}:
let
  hosts = import ../../metadata/hosts.nix;
in
{
  nixpkgs.config.allowUnfree = true;

  # Enable flakes.
  nix = {
    extraOptions = "experimental-features = nix-command flakes";
    settings.trusted-users = [
      "root"
      "@wheel"
    ];
  };

  # Global useDHCP is deprecated.
  networking = {
    useDHCP = false;
    firewall.checkReversePath = "loose";
  };

  environment.systemPackages = with pkgs; [
    fd
    file
    git
    htop
    inetutils
    lsof
    pciutils
    psmisc
    ripgrep
    tmux
    tree
    usbutils
    unzip
    wget
    nfs-utils
    nix-tree
    nh
    wakeonlan
  ];

  boot.loader = {
    systemd-boot.enable = lib.mkDefault true;
    efi = {
      canTouchEfiVariables = lib.mkDefault true;
      efiSysMountPoint = "/boot/efi";
    };
  };

  time.timeZone = lib.mkDefault "Europe/London";
  i18n.defaultLocale = "en_US.UTF-8";

  users.users.dwf = {
    createHome = true;
    home = "/home/dwf";
    description = "David Warde-Farley";
    group = "users";
    extraGroups = [
      "wheel"
      "networkmanager"
      "video" # webcam
      "dialout" # serial port
      "cdrom" # optical
      "audio" # midi
    ];
    useDefaultShell = lib.mkDefault true;
    isNormalUser = true;
    # Only login keys; agentspaceKey entries are for local VMs only.
    openssh.authorizedKeys.keys = lib.concatMap (host: lib.optional (host ? publicKey) host.publicKey) (
      lib.attrValues hosts
    );
  };

  programs.ssh.extraConfig = ''
    SendEnv COLORTERM
  '';

  services = {
    sshd.enable = lib.mkDefault true;
    # With SendEnv above: the terminal's truecolor support, for bat, vivid,
    # tmux and the like in ssh sessions.
    openssh.settings.AcceptEnv = [ "COLORTERM" ];
    tailscale.enable = lib.mkDefault true;
    avahi = {
      enable = lib.mkDefault true;
      nssmdns4 = true;
      settings.publish = {
        disable-publishing = false;
        publish-addresses = true;
      };
    };
  };
}
