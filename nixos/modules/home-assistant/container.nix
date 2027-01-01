# Home Assistant inside a VLAN-isolated declarative NixOS container
# (`systemd-nspawn` + macvlan). The VLAN and guest networking plumbing lives in
# the generic `../vlan-container.nix`; this module adds the HA service, a
# bind-mounted state directory, and a pinned static `hass` UID/GID.
{
  config,
  lib,
  ...
}:
let
  hostConfig = config;
  cfg = config.services.home-assistant-containers;
  enabledContainers = lib.filterAttrs (_: c: c.enable) cfg;

  containerSubmodule =
    { name, ... }:
    {
      options = {
        enable = lib.mkEnableOption "Home Assistant container `${name}`";

        autoStart = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Start the container automatically at boot.";
        };

        hostName = lib.mkOption {
          type = lib.types.nonEmptyStr;
          default = name;
          example = "homeassistant-staging";
          description = "Hostname configured inside the container (may be longer than the container name).";
        };

        vlanInterface = lib.mkOption {
          type = lib.types.nonEmptyStr;
          example = "vlan50";
          description = ''
            Host layer-2 VLAN interface attached to the container via macvlan.
            Must be at most 12 characters so the guest `mv-<iface>` name fits
            within Linux's 15-character IFNAMSIZ limit.
          '';
        };

        useDHCP = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = ''
            Obtain IPv4 address, gateway, and DNS via DHCP on the VLAN interface.
            Pair with `macAddress` so the container keeps a stable lease/reservation.
          '';
        };

        ipAddress = lib.mkOption {
          type = lib.types.nullOr lib.types.nonEmptyStr;
          default = null;
          example = "10.0.50.20";
          description = "Static IPv4 address assigned to the container on the VLAN (required when `useDHCP = false`).";
        };

        prefixLength = lib.mkOption {
          type = lib.types.ints.between 1 32;
          default = 24;
          description = "IPv4 CIDR prefix length for `ipAddress` (used when `useDHCP = false`).";
        };

        gateway = lib.mkOption {
          type = lib.types.nullOr lib.types.nonEmptyStr;
          default = null;
          example = "10.0.50.1";
          description = "IPv4 default gateway on the container's VLAN (required when `useDHCP = false`).";
        };

        nameservers = lib.mkOption {
          type = lib.types.nullOr (lib.types.nonEmptyListOf lib.types.nonEmptyStr);
          default = null;
          example = [ "10.0.50.1" ];
          description = "DNS nameservers reachable from the container's VLAN (required when `useDHCP = false`; overrides DHCP DNS if set with `useDHCP = true`).";
        };

        macAddress = lib.mkOption {
          type = lib.types.nullOr lib.types.nonEmptyStr;
          default = null;
          example = "02:50:00:00:00:01";
          description = "Optional static locally-administered MAC address for the container's macvlan interface.";
        };

        enableTun = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Allow the container to create TUN devices (e.g. to run Tailscale).";
        };

        stateDir = lib.mkOption {
          type = lib.types.str;
          default = "/persist/${name}";
          example = "/persist/homeassistant-staging";
          description = "Host directory (e.g. Btrfs subvolume or ZFS dataset) bind-mounted to `/var/lib/hass`.";
        };

        uid = lib.mkOption {
          type = lib.types.int;
          default = hostConfig.ids.uids.hass;
          description = "Static UID shared between host `stateDir` ownership and container `hass` user.";
        };

        gid = lib.mkOption {
          type = lib.types.int;
          default = hostConfig.ids.gids.hass;
          description = "Static GID shared between host `stateDir` ownership and container `hass` group.";
        };

        timeZone = lib.mkOption {
          type = lib.types.nonEmptyStr;
          default = hostConfig.time.timeZone;
          description = "Timezone configured inside the container.";
        };

        stateVersion = lib.mkOption {
          type = lib.types.nonEmptyStr;
          default = hostConfig.system.stateVersion;
          description = "`system.stateVersion` for the container.";
        };

        extraConfig = lib.mkOption {
          type = lib.types.deferredModule;
          default = { };
          description = ''
            Additional NixOS module configuration evaluated inside the container
            (e.g. `services.hass.*` settings, recorder allowlists, dashboards, secrets).
          '';
        };
      };
    };
in
{
  options.services.home-assistant-containers = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule containerSubmodule);
    default = { };
    description = "Declarative VLAN-isolated Home Assistant containers.";
  };

  imports = [ ../vlan-container.nix ];

  config = lib.mkIf (enabledContainers != { }) {
    assertions = lib.mapAttrsToList (name: c: {
      assertion = lib.hasPrefix "/" c.stateDir;
      message = "services.home-assistant-containers.${name}: `stateDir` ('${c.stateDir}') must be an absolute path.";
    }) enabledContainers;

    systemd.tmpfiles.rules = lib.mapAttrsToList (
      _: c: "d ${c.stateDir} 0750 ${toString c.uid} ${toString c.gid} -"
    ) enabledContainers;

    services.vlan-containers = lib.mapAttrs (name: c: {
      inherit (c)
        enable
        autoStart
        hostName
        vlanInterface
        useDHCP
        ipAddress
        prefixLength
        gateway
        nameservers
        macAddress
        enableTun
        timeZone
        stateVersion
        ;

      bindMounts."/var/lib/hass" = {
        hostPath = c.stateDir;
        isReadOnly = false;
      };

      config = {
        imports = [
          ./service.nix
          c.extraConfig
        ];

        services.hass = {
          enable = true;
          instanceName = lib.mkDefault c.hostName;
          uid = c.uid;
          gid = c.gid;
        };
      };
    }) enabledContainers;
  };
}
