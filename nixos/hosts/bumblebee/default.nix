{ config, ... }:
{
  imports = [
    ../../profiles/global.nix
    ../../modules/tailscale-https.nix
    ../../modules/vnc.nix
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";

  networking = {
    hostName = "bumblebee";
    interfaces.ens3.useDHCP = true;
  };

  services = {
    tailscale-https-reverse-proxy = {
      # tailscaleDomain added elsewhere.
      enable = true;
      routes = {
        _vnc = {
          to = "localhost:${toString config.services.vnc.novncPort}";
          stripPrefix = true;
        };
      };
      extraHostConfig = ''
        redir / /dist/
        redir /vnc /vnc/
        redir /vnc/ /_vnc/vnc.html?resize=scale
        route /websockify {
          reverse_proxy http://localhost:${toString config.services.vnc.novncPort}
        }
        redir /dist /dist/
        file_server /dist/* {
          root /var/www
          browse
        }
      '';
    };
    vnc = {
      user = "dwf";
      enable = true;
      geometry = "2560x1600";
      dpi = 192;
    };
  };

  system.stateVersion = "21.11";
}
