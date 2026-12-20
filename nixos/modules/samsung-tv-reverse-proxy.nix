# Caddy reverse proxy in front of a Samsung Smart TV's local control APIs, so
# Home Assistant (e.g. on another VLAN) can reach the TV through a single
# address on the TV's own subnet. Samsung TVs often refuse pairing/control
# from other subnets, so the proxy should live on the TV's network.
#
# Proxied ports:
#   8001  HTTP websocket remote-control API (legacy/unencrypted)
#   8002  HTTPS websocket remote-control API (wss; TV uses a self-signed cert)
#   9197  UPnP/DLNA device description (DMR)
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.samsung-tv-reverse-proxy;
  certDir = "/var/lib/samsung-tv-reverse-proxy";
in
{
  options.services.samsung-tv-reverse-proxy = {
    enable = lib.mkEnableOption "Caddy reverse proxy for a Samsung Smart TV's control APIs";

    tvAddress = lib.mkOption {
      type = lib.types.nonEmptyStr;
      example = "10.0.30.30";
      description = "IPv4 address of the Samsung TV to proxy to.";
    };

    listenAddress = lib.mkOption {
      type = lib.types.nonEmptyStr;
      default = "0.0.0.0";
      example = "10.0.30.100";
      description = ''
        Local address Caddy binds the proxy ports to. Sites carry no host
        name, so requests are accepted whatever address or Host header the
        client uses.
      '';
    };

    tlsCertificatePath = lib.mkOption {
      type = lib.types.str;
      default = "${certDir}/certificate.pem";
      description = ''
        Certificate served on port 8002. If it or `tlsPrivateKeyPath` is
        missing, a disposable self-signed pair is generated before Caddy
        starts; existing files are left alone. A string rather than a path so
        it is not copied into the Nix store.
      '';
    };

    tlsPrivateKeyPath = lib.mkOption {
      type = lib.types.str;
      default = "${certDir}/key.pem";
      description = ''
        Private key for `tlsCertificatePath`, generated alongside it if
        missing. A string rather than a path so it is not copied into the Nix
        store.
      '';
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Open TCP ports 8001, 8002 and 9197 in the firewall.";
    };
  };

  config = lib.mkIf cfg.enable {
    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [
      8001
      8002
      9197
    ];

    # Clients (Home Assistant's samsungtv integration) don't verify the
    # proxy's certificate, so any self-signed pair will do. Generate one on
    # first start, outside the Nix store, and keep it until it is deleted.
    systemd.services.samsung-tv-reverse-proxy-cert = {
      description = "Generate self-signed TLS certificate for the Samsung TV reverse proxy";
      requiredBy = [ "caddy.service" ];
      before = [ "caddy.service" ];
      path = [ pkgs.openssl ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        cert=${lib.escapeShellArg cfg.tlsCertificatePath}
        key=${lib.escapeShellArg cfg.tlsPrivateKeyPath}
        if [ -s "$cert" ] && [ -s "$key" ]; then
          exit 0
        fi
        for dir in "$(dirname "$cert")" "$(dirname "$key")"; do
          [ -d "$dir" ] || install -d -m 0750 -o root -g ${config.services.caddy.group} "$dir"
        done
        # Same filesystem as the key, so the final mv is atomic.
        tmp=$(mktemp -d "$(dirname "$key")/.tmp.XXXXXX")
        trap 'rm -rf "$tmp"' EXIT
        openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 \
          -nodes -days 3650 -subj /CN=samsung-tv-reverse-proxy \
          -keyout "$tmp/key.pem" -out "$tmp/certificate.pem"
        chown ${config.services.caddy.user}:${config.services.caddy.group} "$tmp/key.pem" "$tmp/certificate.pem"
        chmod 0400 "$tmp/key.pem"
        chmod 0444 "$tmp/certificate.pem"
        mv "$tmp/key.pem" "$key"
        mv "$tmp/certificate.pem" "$cert"
      '';
    };

    services.caddy = {
      enable = true;

      # Manual certs on an IP address; don't let Caddy try to issue
      # certificates or start an HTTP->HTTPS redirect listener on port 80.
      globalConfig = ''
        auto_https off
      '';

      # Host-less site addresses match any Host header; `bind` limits which
      # local address the ports listen on. With no SNI (clients connecting by
      # IP), Caddy still serves the manually loaded certificate on 8002.
      virtualHosts = {
        "https://:8002" = {
          listenAddresses = [ cfg.listenAddress ];
          extraConfig = ''
            tls ${cfg.tlsCertificatePath} ${cfg.tlsPrivateKeyPath}
            reverse_proxy https://${cfg.tvAddress}:8002 {
              transport http {
                # The TV presents a self-signed certificate.
                tls_insecure_skip_verify
              }
            }
          '';
        };

        "http://:8001" = {
          listenAddresses = [ cfg.listenAddress ];
          extraConfig = ''
            reverse_proxy http://${cfg.tvAddress}:8001
          '';
        };

        "http://:9197" = {
          listenAddresses = [ cfg.listenAddress ];
          extraConfig = ''
            reverse_proxy http://${cfg.tvAddress}:9197
          '';
        };
      };
    };
  };
}
