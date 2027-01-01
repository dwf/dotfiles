# Home Assistant staging instance, running in a VLAN 50 isolated NixOS
# container alongside the legacy Home Assistant instance.
#
# Uses DHCP on VLAN 50 with a pinned locally-administered MAC address so its
# fixed IP can be managed centrally in UniFi. Private HA config (recorder
# allowlist, dashboards, secrets) is injected by the private flake via
# `services.home-assistant-containers.hass-stage.extraConfig`.
#
# Persistent state lives at `/persist/homeassistant-staging` (ideally a Btrfs
# subvolume created on the root pool, e.g. `@hass-staging`), bind-mounted into
# the container at `/var/lib/hass` with a pinned static `hass` UID/GID.
#
# The container runs its own Tailscale node, serving Home Assistant over HTTPS
# at https://homeassistant-staging.<tailnet>/. Log it in once after first
# start with `nixos-container run hass-stage -- tailscale up`.
{ config, ... }:
let
  inherit (config.services.tailscale-https-reverse-proxy) tailscaleDomain;
in
{
  imports = [ ../../modules/home-assistant/container.nix ];

  services.home-assistant-containers.hass-stage = {
    enable = true;
    hostName = "homeassistant-staging";
    vlanInterface = "vlan50";
    useDHCP = true;
    macAddress = "02:50:00:00:00:01";
    stateDir = "/persist/homeassistant-staging";
    enableTun = true;
    extraConfig = {
      imports = [ ../../modules/tailscale-https.nix ];

      services = {
        tailscale.enable = true;
        tailscale-https-reverse-proxy = {
          enable = true;
          inherit tailscaleDomain;
          defaultRoute = "localhost:8123";
        };

        # Caddy sends X-Forwarded-For, which HA rejects (HTTP 400) unless it
        # comes from a trusted proxy.
        hass.trustedProxies = [
          "127.0.0.1/32"
          "::1/128"
        ];
      };
    };
  };
}
