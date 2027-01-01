# Reusable Home Assistant guest service module.
#
# Kept deliberately free of container/VM runtime concerns so the same module
# can run inside a systemd-nspawn container today or a microVM / dedicated host
# later without rewriting Home Assistant configuration.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.hass;
  yamlFormat = pkgs.formats.yaml { };

  dashboardSubmodule = lib.types.submodule {
    options = {
      title = lib.mkOption {
        type = lib.types.nonEmptyStr;
        example = "Home";
        description = "Sidebar title for the dashboard.";
      };
      icon = lib.mkOption {
        type = lib.types.nonEmptyStr;
        default = "mdi:view-dashboard";
        example = "mdi:home";
        description = "Material Design icon name shown in the sidebar.";
      };
      showInSidebar = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to display the dashboard in the sidebar.";
      };
      requireAdmin = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Restrict access to admin users.";
      };
      file = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "Path to an existing YAML dashboard file (mutually exclusive with `config`).";
      };
      config = lib.mkOption {
        type = lib.types.nullOr (lib.types.attrsOf lib.types.anything);
        default = null;
        description = "Nix attribute set serialized to a YAML dashboard in the Nix store (mutually exclusive with `file`).";
      };
    };
  };

  mkDashboardConfig =
    name: dash:
    {
      mode = "yaml";
      inherit (dash) title icon;
      show_in_sidebar = dash.showInSidebar;
      require_admin = dash.requireAdmin;
      filename =
        if dash.file != null then
          toString dash.file
        else
          toString (yamlFormat.generate "hass-dashboard-${name}.yaml" dash.config);
    };

  recorderInclude = lib.filterAttrs (_: v: v != [ ]) {
    domains = cfg.recorder.include.domains;
    entity_globs = cfg.recorder.include.entityGlobs;
    entities = cfg.recorder.include.entities;
  };

  themeAutomation = lib.optional (cfg.defaultTheme != null) {
    id = "nixos_set_default_theme";
    alias = "Set default theme on startup";
    triggers = [
      {
        trigger = "homeassistant";
        event = "start";
      }
    ];
    actions = [
      {
        action = "frontend.set_theme";
        data = {
          name = cfg.defaultTheme.light;
          mode = "light";
        };
      }
      {
        action = "frontend.set_theme";
        data = {
          name = cfg.defaultTheme.dark;
          mode = "dark";
        };
      }
    ];
  };

  nixosAutomations = themeAutomation ++ cfg.automations;

  baseConfig =
    {
      default_config = { };

      homeassistant = {
        name = cfg.instanceName;
        unit_system = cfg.unitSystem;
        time_zone = config.time.timeZone;
      };

      recorder = {
        purge_keep_days = cfg.recorder.purgeKeepDays;
        commit_interval = cfg.recorder.commitInterval;
      }
      // lib.optionalAttrs (recorderInclude != { }) {
        include = recorderInclude;
      };
    }
    // lib.optionalAttrs cfg.enableUiAutomations {
      "automation ui" = "!include automations.yaml";
    }
    // lib.optionalAttrs (nixosAutomations != [ ]) {
      "automation nixos" = nixosAutomations;
    }
    // lib.optionalAttrs (cfg.dashboards != { }) {
      lovelace.dashboards = lib.mapAttrs mkDashboardConfig cfg.dashboards;
    };

  # Since 2026.11 HA keeps its HTTP server settings in `.storage/http`, editable
  # only from the UI, and ignores YAML. Set the reverse-proxy settings there
  # before HA starts. Only store format version 3 is understood; anything else
  # fails the start rather than risk writing a format HA no longer expects.
  httpStorePatch = pkgs.writeShellScript "hass-http-trusted-proxies" ''
    set -euo pipefail
    store=${lib.escapeShellArg config.services.home-assistant.configDir}/.storage/http
    proxies=${lib.escapeShellArg (builtins.toJSON cfg.trustedProxies)}
    jq=${lib.getExe pkgs.jq}

    if [ ! -e "$store" ]; then
      echo "$store does not exist yet (first start); trusted proxies apply from the next start" >&2
      exit 0
    fi

    version=$("$jq" -r .version "$store")
    if [ "$version" != 3 ]; then
      echo "$store has storage version $version; only version 3 is supported, update services.hass.trustedProxies handling" >&2
      exit 1
    fi

    # Patch the confirmed config and any pending (unconfirmed) one.
    filter='
      def patch: if . == null then null
        else .use_x_forwarded_for = true | .trusted_proxies = $proxies end;
      .data.stable |= patch | .data.pending |= patch'

    if "$jq" -e --argjson proxies "$proxies" "(. | $filter) == ." "$store" >/dev/null; then
      exit 0
    fi

    tmp=$(mktemp "$store.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    "$jq" --argjson proxies "$proxies" "$filter" "$store" > "$tmp"
    chmod 600 "$tmp"
    mv "$tmp" "$store"
    echo "Set trusted proxies in $store: $proxies"
  '';
in
{
  options.services.hass = {
    enable = lib.mkEnableOption "Declarative Home Assistant service with hygiene defaults";

    instanceName = lib.mkOption {
      type = lib.types.nonEmptyStr;
      default = config.networking.hostName;
      example = "Home Assistant (Staging)";
      description = "Display name for the Home Assistant instance.";
    };

    unitSystem = lib.mkOption {
      type = lib.types.enum [
        "metric"
        "us_customary"
      ];
      default = "metric";
      description = "Unit system configured in Home Assistant.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 8123;
      description = ''
        TCP port Home Assistant listens on, used only to open the firewall.
        Since 2026.11 the HTTP server is configured in the UI (Settings >
        System > Network), not in YAML, so this must match the port set there.
      '';
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Open `port` in the local firewall.";
    };

    trustedProxies = lib.mkOption {
      type = lib.types.listOf (lib.types.strMatching "[0-9A-Fa-f.:]+/[0-9]+");
      default = [ ];
      example = [
        "127.0.0.1/32"
        "::1/128"
      ];
      description = ''
        Reverse proxies whose X-Forwarded-For header Home Assistant trusts, in
        CIDR form as HA stores them. When non-empty, X-Forwarded-For handling
        is turned on and these are written into HA's HTTP settings storage
        before every start. When empty, those settings are left alone.
      '';
    };

    uid = lib.mkOption {
      type = lib.types.int;
      default = config.ids.uids.hass;
      description = "Static UID for the `hass` user so persistent state ownership survives container/VM migrations.";
    };

    gid = lib.mkOption {
      type = lib.types.int;
      default = config.ids.gids.hass;
      description = "Static GID for the `hass` group so persistent state ownership survives container/VM migrations.";
    };

    avahi.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Run avahi-daemon alongside Home Assistant for mDNS: resolve `.local`
        names via nss-mdns and publish this instance's hostname. Disables
        systemd-resolved's own mDNS responder to avoid contention on 5353/udp.
      '';
    };

    configWritable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether `/var/lib/hass/configuration.yaml` is writable (defaults to read-only symlink into `/nix/store`).";
    };

    enableUiAutomations = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Include a separate `automations.yaml` under the `automation ui` key alongside Nix-managed `automation nixos`.";
    };

    automations = lib.mkOption {
      type = lib.types.listOf (lib.types.attrsOf lib.types.anything);
      default = [ ];
      description = "Declarative automations emitted under `automation nixos`.";
    };

    defaultTheme = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.submodule {
          options = {
            light = lib.mkOption {
              type = lib.types.nonEmptyStr;
              description = "Theme name applied for light mode on startup.";
            };
            dark = lib.mkOption {
              type = lib.types.nonEmptyStr;
              description = "Theme name applied for dark mode on startup.";
            };
          };
        }
      );
      default = null;
      description = "Optional light/dark theme applied via a startup automation so new clients inherit it under Backend-selected.";
    };

    recorder = {
      purgeKeepDays = lib.mkOption {
        type = lib.types.ints.positive;
        default = 10;
        description = "Number of days of history to keep in SQLite before purging.";
      };
      commitInterval = lib.mkOption {
        type = lib.types.ints.unsigned;
        default = 30;
        description = "Seconds between SQLite commits to batch SSD writes.";
      };
      include = {
        domains = lib.mkOption {
          type = lib.types.listOf lib.types.nonEmptyStr;
          default = [ ];
          description = "Domains explicitly included in the recorder allowlist.";
        };
        entityGlobs = lib.mkOption {
          type = lib.types.listOf lib.types.nonEmptyStr;
          default = [ ];
          description = "Entity glob patterns explicitly included in the recorder allowlist.";
        };
        entities = lib.mkOption {
          type = lib.types.listOf lib.types.nonEmptyStr;
          default = [ ];
          description = "Specific entity IDs explicitly included in the recorder allowlist.";
        };
      };
    };

    dashboards = lib.mkOption {
      type = lib.types.attrsOf dashboardSubmodule;
      default = { };
      description = "YAML dashboards declared under `lovelace.dashboards.<name>` (keys must contain a hyphen).";
    };

    checkDashboardTemplates = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Fail the system build if a button-card JavaScript template (`[[[ ... ]]]`) in a dashboard given as `config` doesn't compile. Checks syntax only; templates aren't run.";
    };

    extraComponents = lib.mkOption {
      type = lib.types.listOf lib.types.nonEmptyStr;
      default = [
        "default_config"
        "met"
      ];
      description = "Additional core Home Assistant components to include Python dependencies for.";
    };

    themes = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Home Assistant theme packages passed through to `services.home-assistant.themes`.";
    };

    customComponents = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Custom Home Assistant component packages.";
    };

    customLovelaceModules = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Custom Lovelace frontend card packages.";
    };

    extraPackages = lib.mkOption {
      type = lib.types.functionTo (lib.types.listOf lib.types.package);
      default = _: [ ];
      description = "Additional Python packages made available to Home Assistant.";
    };

    extraConfig = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      description = "Additional top-level configuration merged into `services.home-assistant.config`.";
    };
  };

  config = lib.mkIf cfg.enable {
    system.checks = lib.optionals cfg.checkDashboardTemplates (
      lib.mapAttrsToList (
        name: dash:
        pkgs.runCommand "hass-dashboard-${name}-template-check"
          {
            nativeBuildInputs = [ pkgs.nodejs ];
            dashboard = builtins.toJSON dash.config;
            passAsFile = [ "dashboard" ];
          }
          ''
            node ${./check-dashboard-templates.js} ${lib.escapeShellArg name} "$dashboardPath"
            touch $out
          ''
      ) (lib.filterAttrs (_: dash: dash.config != null) cfg.dashboards)
    );

    assertions =
      lib.mapAttrsToList (name: dash: {
        assertion = lib.hasInfix "-" name;
        message = "services.hass.dashboards.${name}: Home Assistant requires dashboard keys to contain a hyphen ('-').";
      }) cfg.dashboards
      ++ lib.mapAttrsToList (name: dash: {
        assertion = (dash.file != null) != (dash.config != null);
        message = "services.hass.dashboards.${name}: specify exactly one of `file` or `config`.";
      }) cfg.dashboards
      ++ [
        {
          # HA imports `http:` from YAML once, then ignores it and raises a
          # repair issue on every start.
          assertion = !(cfg.extraConfig ? http);
          message = "services.hass.extraConfig.http: Home Assistant ignores YAML `http:` config since 2026.11; set it in the UI under Settings > System > Network.";
        }
      ];

    users.users.hass.uid = lib.mkForce cfg.uid;
    users.groups.hass.gid = lib.mkForce cfg.gid;

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];

    services.avahi = lib.mkIf cfg.avahi.enable {
      enable = true;
      nssmdns4 = lib.mkDefault true;
      openFirewall = lib.mkDefault true;
      settings.publish = {
        disable-publishing = lib.mkDefault false;
        publish-addresses = lib.mkDefault true;
      };
    };
    # Leave mDNS to avahi (only takes effect where resolved is enabled).
    services.resolved.settings.Resolve.MulticastDNS = lib.mkIf cfg.avahi.enable (lib.mkDefault false);

    services.home-assistant = {
      enable = true;
      configWritable = cfg.configWritable;
      inherit (cfg)
        extraComponents
        customComponents
        customLovelaceModules
        themes
        extraPackages
        ;

      config = lib.recursiveUpdate baseConfig cfg.extraConfig;
    };

    systemd.services.home-assistant.preStart = lib.mkMerge [
      # Ensure the UI automations include target exists before HA validates configuration.yaml.
      (lib.mkIf cfg.enableUiAutomations (
        lib.mkBefore ''
          if [ ! -e ${lib.escapeShellArg config.services.home-assistant.configDir}/automations.yaml ]; then
            echo "[]" > ${lib.escapeShellArg config.services.home-assistant.configDir}/automations.yaml
          fi
        ''
      ))

      # After config setup, so the patch is the last thing before HA starts.
      (lib.mkIf (cfg.trustedProxies != [ ]) (lib.mkAfter "${httpStorePatch}"))
    ];
  };
}
