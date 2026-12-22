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
{ ... }:
{
  imports = [ ../../modules/home-assistant/container.nix ];

  services.home-assistant-containers.hass-stage = {
    enable = true;
    hostName = "homeassistant-staging";
    vlanInterface = "vlan50";
    useDHCP = true;
    macAddress = "02:50:00:00:00:01";
    stateDir = "/persist/homeassistant-staging";
  };
}
