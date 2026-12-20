# Reusable host module for running Home Assistant inside a VLAN-isolated
# declarative NixOS container (`systemd-nspawn` + macvlan).
#
# Supports either DHCP (`useDHCP = true`, recommended with a pinned `macAddress`
# for router reservations) or static IPv4 (`useDHCP = false`, which requires
# `ipAddress`, `gateway`, and `nameservers`). Guest networking uses
# `systemd-networkd` + `systemd-resolved` so pinned MAC addresses and DHCP DNS
# work inside `systemd-nspawn` without `systemd-udevd`.
{
  config,
  lib,
  utils,
  ...
}:
let
  hostConfig = config;
  cfg = config.services.home-assistant-containers;
  enabledContainers = lib.filterAttrs (_: c: c.enable) cfg;
  vlanInterfaces = lib.unique (lib.mapAttrsToList (_: c: c.vlanInterface) enabledContainers);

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

  config = lib.mkIf (enabledContainers != { }) {
    assertions =
      lib.mapAttrsToList (name: c: {
        assertion = builtins.stringLength name <= 11;
        message = "services.home-assistant-containers.${name}: container name must be at most 11 characters (use `hostName` for a longer guest hostname).";
      }) enabledContainers
      ++ lib.mapAttrsToList (name: c: {
        assertion = builtins.stringLength c.vlanInterface <= 12;
        message = "services.home-assistant-containers.${name}: `vlanInterface` ('${c.vlanInterface}') must be at most 12 characters so `mv-${c.vlanInterface}` fits in IFNAMSIZ (15 chars).";
      }) enabledContainers
      ++ lib.mapAttrsToList (name: c: {
        assertion = lib.hasPrefix "/" c.stateDir;
        message = "services.home-assistant-containers.${name}: `stateDir` ('${c.stateDir}') must be an absolute path.";
      }) enabledContainers
      ++ lib.mapAttrsToList (name: c: {
        assertion = c.useDHCP || (c.ipAddress != null && c.gateway != null && c.nameservers != null);
        message = "services.home-assistant-containers.${name}: `ipAddress`, `gateway`, and `nameservers` must be set when `useDHCP = false`.";
      }) enabledContainers
      ++ lib.mapAttrsToList (name: c: {
        assertion = !c.useDHCP || (c.ipAddress == null && c.gateway == null);
        message = "services.home-assistant-containers.${name}: `ipAddress` and `gateway` cannot be set when `useDHCP = true`.";
      }) enabledContainers;

    # Keep the host strictly layer-2 on container VLAN interfaces (no host DHCP
    # or IPv6 SLAAC addresses).
    networking.interfaces = lib.genAttrs vlanInterfaces (_: {
      useDHCP = lib.mkDefault false;
    });
    boot.kernel.sysctl = lib.listToAttrs (
      map (iface: {
        name = "net.ipv6.conf.${iface}.disable_ipv6";
        value = lib.mkDefault 1;
      }) vlanInterfaces
    );

    systemd.tmpfiles.rules = lib.mapAttrsToList (
      _: c: "d ${c.stateDir} 0750 ${toString c.uid} ${toString c.gid} -"
    ) enabledContainers;

    systemd.services = lib.mapAttrs' (
      name: c:
      let
        # nixpkgs only adds device dependencies for `containers.<n>.interfaces`,
        # not `macvlans`. Without this, a `nixos-rebuild switch` that adds the
        # VLAN can start the container before the VLAN netdev exists
        # ("Failed to get device vlanXX: No such device").
        vlanDevice = "sys-subsystem-net-devices-${utils.escapeSystemdPath c.vlanInterface}.device";
      in
      lib.nameValuePair "container@${name}" {
        after = [
          "network-online.target"
          "systemd-tmpfiles-setup.service"
          vlanDevice
        ];
        wants = [ "network-online.target" ];
        bindsTo = [ vlanDevice ];
      }
    ) enabledContainers;

    containers = lib.mapAttrs (name: c: {
      autoStart = c.autoStart;
      privateNetwork = true;
      macvlans = [ c.vlanInterface ];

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

        time.timeZone = lib.mkDefault c.timeZone;

        networking = {
          hostName = c.hostName;
          useDHCP = false;
          useNetworkd = true;
          useHostResolvConf = false;
          nameservers = lib.mkIf (c.nameservers != null) c.nameservers;
          firewall.enable = true;
        };

        services.resolved.enable = true;

        systemd.network.networks."10-mv-${c.vlanInterface}" = {
          matchConfig.Name = "mv-${c.vlanInterface}";
          linkConfig = lib.optionalAttrs (c.macAddress != null) {
            MACAddress = c.macAddress;
          };
          networkConfig =
            (
              if c.useDHCP then
                {
                  DHCP = "ipv4";
                }
              else
                {
                  Address = "${c.ipAddress}/${toString c.prefixLength}";
                  Gateway = c.gateway;
                }
            )
            // lib.optionalAttrs (c.nameservers != null) {
              DNS = c.nameservers;
            };
          dhcpV4Config = lib.mkIf c.useDHCP (
            {
              ClientIdentifier = "mac";
              # Send the hostname explicitly rather than relying on the
              # kernel hostname at DHCP time (nspawn initially sets it to the
              # container name), so the router/UniFi lists the right name.
              SendHostname = true;
              Hostname = c.hostName;
            }
            // lib.optionalAttrs (c.nameservers != null) {
              UseDNS = false;
            }
          );
        };

        system.stateVersion = lib.mkDefault c.stateVersion;
      };
    }) enabledContainers;
  };
}
