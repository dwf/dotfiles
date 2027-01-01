# Gitea, running in a VLAN 50 NixOS container, served over HTTPS at
# https://git.<tailnet>/ by the container's own Tailscale node, with git over
# SSH via an sshd inside the container.
#
# Uses DHCP on VLAN 50 with a pinned locally-administered MAC address so its
# fixed IP can be managed centrally in UniFi.
#
# All Gitea state (SQLite database, repositories, custom/) lives at
# `/persist/gitea` (ideally a Btrfs subvolume), bind-mounted into the container
# at `/var/lib/gitea` with a pinned static `gitea` UID/GID.
{ config, ... }:
let
  inherit (config.services.tailscale-https-reverse-proxy) tailscaleDomain;
  stateDir = "/persist/gitea";
  # nixpkgs allocates gitea's UID/GID dynamically; pin it so the host-side
  # state directory's ownership is stable.
  giteaId = 450;
in
{
  imports = [ ../../modules/vlan-container.nix ];

  systemd.tmpfiles.rules = [
    "d ${stateDir} 0750 ${toString giteaId} ${toString giteaId} -"
  ];

  services.vlan-containers.git = {
    enable = true;
    vlanInterface = "vlan50";
    useDHCP = true;
    macAddress = "02:50:00:00:00:02";
    enableTun = true;
    # User namespacing: container root is an unprivileged UID on the host.
    privateUsers = "pick";

    bindMounts."/var/lib/gitea" = {
      hostPath = stateDir;
      isReadOnly = false;
    };

    config =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      {
        imports = [ ../../modules/tailscale-https.nix ];

        users.users.gitea.uid = giteaId;
        users.groups.gitea.gid = giteaId;

        services = {
          gitea = {
            enable = true;
            appName = "gitea@git";
            settings = {
              server = {
                ROOT_URL = "https://git.${tailscaleDomain}/";
                SSH_DOMAIN = "git.${tailscaleDomain}";
              };
              "markup.jupyter" = {
                ENABLED = true;
                FILE_EXTENSIONS = ".ipynb";
                RENDER_COMMAND = "${pkgs.python3Packages.nbconvert}/bin/jupyter-nbconvert --stdin --stdout --to html --template basic";
                IS_INPUT_FILE = false;
              };
              "markup.sanitizer.jupyter" = {
                ELEMENT = "div";
                ALLOW_ATTR = "class";
                REGEXP = "";
              };
              "markup.sanitizer.jupyter.img" = {
                ALLOW_DATA_URI_IMAGES = true;
              };
            };
          };

          # git over SSH as the gitea user.
          openssh = {
            enable = true;
            settings.PasswordAuthentication = false;
          };

          tailscale.enable = true;
          tailscale-https-reverse-proxy = {
            enable = true;
            inherit tailscaleDomain;
            defaultRoute = "localhost:3000";
          };
        };

        # Pygments stylesheet for syntax-highlighted rendered markup. custom/public
        # and custom/templates are regenerated on every boot, so only what this
        # config generates is there; custom/conf (with Gitea's secrets) is
        # left alone.
        system.activationScripts.gitea = lib.stringAfter [ "var" ] (
          let
            giteaCustom = config.services.gitea.customDir;
          in
          ''
            rm -rf ${giteaCustom}/public ${giteaCustom}/templates
            mkdir -p ${giteaCustom}/public/assets/css
            mkdir -p ${giteaCustom}/templates/custom/
            ${pkgs.python3Packages.pygments}/bin/pygmentize -S default -f html -a .highlight > ${giteaCustom}/public/assets/css/pygments.css
            cat >${giteaCustom}/templates/custom/header.tmpl << EOF
            <link rel="stylesheet" href="{{AppSubUrl}}/assets/css/pygments.css" />
            EOF
          ''
        );

        system.stateVersion = "26.11";
      };
  };
}
