# UniFi OS Server VM (libvirt, bridged onto br0).
#
# What this module does declaratively:
#   - On first start of unifi-os-vm.service, downloads the latest Debian 13
#     generic cloud image to /var/lib/libvirt/images/unifi-os.qcow2 and grows
#     it to 30G. An existing disk is never replaced or touched.
#   - Defines the libvirt domain (fixed MAC 52:54:00:10:00:05, so the DHCP
#     reservation and thus the controller's inform address survive rebuilds),
#     marks it autostart, and starts it.
#   - First boot via cloud-init: creates the user with dwf's login keys,
#     installs podman and qemu-guest-agent, enables unattended upgrades
#     (auto-reboot 04:00), and adds 2G of swap.
#
# What it does NOT do -- manual steps after a fresh disk:
#   1. SSH into the VM.
#   2. Download the UniFi OS Server installer from Ubiquiti and run it.
#   3. Restore the controller backup through the UniFi web UI.
#
# To rebuild from scratch: back up the controller, stop and undefine the
# domain, delete /var/lib/libvirt/images/unifi-os.qcow2, restart
# unifi-os-vm.service, then repeat the manual steps above.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  vmName = "unifi-os";
  vmUser = "dwf";
  diskPath = "/var/lib/libvirt/images/${vmName}.qcow2";
  seedPath = "/var/lib/libvirt/images/${vmName}-seed.iso";

  # Collect keys from both `keys` and `keyFiles`, stripping blank lines, comments, and trailing newlines
  userKeys = config.users.users.${vmUser}.openssh.authorizedKeys;
  authorizedKeys = lib.unique (
    lib.filter (line: line != "" && !(lib.hasPrefix "#" line)) (
      map lib.trim (
        lib.concatMap (lib.splitString "\n") (userKeys.keys ++ map builtins.readFile userKeys.keyFiles)
      )
    )
  );

  metaData = pkgs.writeText "${vmName}-meta-data" ''
    instance-id: ${vmName}-01
    local-hostname: ${vmName}
  '';

  userData =
    pkgs.writeText "${vmName}-user-data" # yaml
      ''
        #cloud-config
        users:
          - name: ${vmUser}
            groups: sudo
            shell: /bin/bash
            sudo: ALL=(ALL) NOPASSWD:ALL
            ssh_authorized_keys: ${builtins.toJSON authorizedKeys}

        package_update: true
        package_upgrade: true
        packages:
          - podman
          - slirp4netns
          - passt
          - uidmap
          - curl
          - ca-certificates
          - qemu-guest-agent
          - unattended-upgrades

        write_files:
          - path: /etc/apt/apt.conf.d/20auto-upgrades
            content: |
              APT::Periodic::Update-Package-Lists "1";
              APT::Periodic::Unattended-Upgrade "1";
          - path: /etc/apt/apt.conf.d/51auto-reboot
            content: |
              Unattended-Upgrade::Automatic-Reboot "true";
              Unattended-Upgrade::Automatic-Reboot-Time "04:00";

        runcmd:
          - fallocate -l 2G /swapfile
          - chmod 600 /swapfile
          - mkswap /swapfile
          - swapon /swapfile
          - echo '/swapfile none swap sw 0 0' >> /etc/fstab
          - systemctl enable --now qemu-guest-agent fstrim.timer
      '';

  seedIso =
    pkgs.runCommand "${vmName}-seed.iso"
      {
        nativeBuildInputs = [ pkgs.cdrkit ];
      }
      ''
        mkdir -p seed
        cp ${userData} seed/user-data
        cp ${metaData} seed/meta-data
        genisoimage -output $out -volid cidata -joliet -rock seed
      '';

  domainXml =
    pkgs.writeText "${vmName}.xml" # xml
      ''
        <domain type='kvm'>
          <name>${vmName}</name>
          <uuid>9b7d6f2a-4c1e-4b8d-9a2f-1e3c5d7f9012</uuid>
          <memory unit='MiB'>4096</memory>
          <vcpu placement='static'>2</vcpu>
          <os firmware='efi'>
            <type arch='x86_64' machine='q35'>hvm</type>
            <boot dev='hd'/>
          </os>
          <features>
            <acpi/>
            <apic/>
          </features>
          <cpu mode='host-model'/>
          <clock offset='utc'/>
          <on_poweroff>destroy</on_poweroff>
          <on_reboot>restart</on_reboot>
          <on_crash>restart</on_crash>
          <devices>
            <emulator>/run/libvirt/nix-emulators/qemu-system-x86_64</emulator>
            <disk type='file' device='disk'>
              <driver name='qemu' type='qcow2' discard='unmap'/>
              <source file='${diskPath}'/>
              <target dev='vda' bus='virtio'/>
            </disk>
            <disk type='file' device='cdrom'>
              <driver name='qemu' type='raw'/>
              <source file='${seedPath}'/>
              <target dev='sda' bus='sata'/>
              <readonly/>
            </disk>
            <interface type='bridge'>
              <mac address='52:54:00:10:00:05'/>
              <source bridge='br0'/>
              <model type='virtio'/>
            </interface>
            <serial type='pty'>
              <target port='0'/>
            </serial>
            <console type='pty'>
              <target type='serial' port='0'/>
            </console>
            <channel type='unix'>
              <target type='virtio' name='org.qemu.guest_agent.0'/>
            </channel>
            <rng model='virtio'>
              <backend model='random'>/dev/urandom</backend>
            </rng>
          </devices>
        </domain>
      '';
in
{
  assertions = [
    {
      assertion = authorizedKeys != [ ];
      message = "${vmName}-vm: no SSH keys found in config.users.users.${vmUser}.openssh.authorizedKeys";
    }
  ];

  systemd.services."${vmName}-vm" = {
    description = "Declaratively provision and start the ${vmName} libvirt VM";
    after = [
      "libvirtd.service"
      "network-online.target"
    ];
    requires = [ "libvirtd.service" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];

    path = [
      pkgs.libvirt
      pkgs.qemu_kvm
      pkgs.curl
      pkgs.coreutils
      pkgs.gnugrep
    ];

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };

    script = ''
      set -euo pipefail
      mkdir -p /var/lib/libvirt/images

      # Always sync the Nix-built cloud-init seed ISO
      install -m 644 ${seedIso} ${seedPath}

      # Atomic first-time disk fetch + resize (never overwrites an existing VM disk)
      if [ ! -f ${diskPath} ]; then
        curl -fL \
          https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-amd64.qcow2 \
          -o ${diskPath}.tmp
        qemu-img resize ${diskPath}.tmp 30G
        mv ${diskPath}.tmp ${diskPath}
      fi

      # Idempotently define (or update) domain hardware and start if not running
      virsh -c qemu:///system define ${domainXml}
      virsh -c qemu:///system autostart ${vmName}

      if ! virsh -c qemu:///system domstate ${vmName} | grep -qx running; then
        virsh -c qemu:///system start ${vmName}
      fi
    '';
  };
}
