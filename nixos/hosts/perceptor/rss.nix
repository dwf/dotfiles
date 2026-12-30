# Miniflux feed reader, running in a VLAN 50 NixOS container, served over
# HTTPS at https://rss.<tailnet>/ by the container's own Tailscale node.
#
# Uses DHCP on VLAN 50 with a pinned locally-administered MAC address so its
# fixed IP can be managed centrally in UniFi.
#
# Miniflux keeps all its state in a container-local PostgreSQL, whose data
# directory lives at `/persist/rss/postgresql` (ideally under a Btrfs
# subvolume). The admin credentials file is read from
# `/persist/rss/secrets/admin-credentials` and must be created by hand:
#
#   ADMIN_USERNAME=...
#   ADMIN_PASSWORD=...
{ config, ... }:
let
  inherit (config.services.tailscale-https-reverse-proxy) tailscaleDomain;
  stateDir = "/persist/rss";
  # Static in nixpkgs (ids.uids.postgres), so host and container agree.
  postgresId = toString config.ids.uids.postgres;
in
{
  imports = [ ../../modules/vlan-container.nix ];

  systemd.tmpfiles.rules = [
    "d ${stateDir} 0755 root root -"
    "d ${stateDir}/postgresql 0750 ${postgresId} ${postgresId} -"
    "d ${stateDir}/secrets 0700 root root -"
  ];

  services.vlan-containers.rss = {
    enable = true;
    vlanInterface = "vlan50";
    useDHCP = true;
    macAddress = "02:50:00:00:00:03";
    enableTun = true;
    # User namespacing: container root is an unprivileged UID on the host.
    privateUsers = "pick";

    bindMounts = {
      "/var/lib/postgresql" = {
        hostPath = "${stateDir}/postgresql";
        isReadOnly = false;
      };
      "/run/secrets/miniflux" = {
        hostPath = "${stateDir}/secrets";
        isReadOnly = true;
      };
    };

    config = {
      imports = [ ../../modules/tailscale-https.nix ];

      services = {
        miniflux = {
          enable = true;
          adminCredentialsFile = "/run/secrets/miniflux/admin-credentials";
          config = {
            CLEANUP_ARCHIVE_READ_DAYS = 180;
            CLEANUP_ARCHIVE_UNREAD_DAYS = 730;
            HTTP_CLIENT_TIMEOUT = 60;
            POLLING_PARSE_ERROR_LIMIT = 10;
            POLLING_FREQUENCY = 90;
          };
        };
        tailscale.enable = true;
        tailscale-https-reverse-proxy = {
          enable = true;
          inherit tailscaleDomain;
          defaultRoute = "localhost:8080";
        };
      };

      system.stateVersion = "26.11";
    };
  };
}
