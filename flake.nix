{
  inputs = {
    # For eachDefaultSystem wrapper. Does not depend on nixpkgs.
    flake-utils.url = "github:numtide/flake-utils";

    # Pin centrally to nixpkgs stable, home-manager / nixvim follow suit.
    nixpkgs.url = "github:nixos/nixpkgs/965cbb1e0e40413ce3c4738929a2a4eb1375b51a";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # N.B. There is some weirdness that requires setting
    # module.nixpkgs.source = nixpkgs inside makeNixvimWithModule
    # in order for the nixpkgs pin not to raise a warning.
    nixvim = {
      url = "github:nix-community/nixvim/nixos-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-hardware = {
      url = "github:nixos/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # We use niri-unstable but pin the nixpkgs input it uses to
    # our stable input, which generally works fine. Also pin niri-stable
    # input nixpkgs-stable to our input too to have one less useless
    # thing in the lockfile. As of 2026/07 niri-stable target is a year
    # old despite stable releases since; don't use it.
    niri-flake = {
      url = "github:bugeats/niri-flake"; # Upstream sodiboo/niri-flake incomaptible with 26.11
      inputs = {
        nixpkgs.follows = "nixpkgs";
        nixpkgs-stable.follows = "nixpkgs";
      };
    };

    agentspace = {
      url = "github:shazow/agentspace";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    # Project-specific nixpkgs pins.
    nixpkgs-raspberrypi.url = "github:NixOS/nixpkgs/adc7c6f1bbaa73cda26be2323353b63a05b42f61";
    nixpkgs-jupyterhub-pinned.url = "github:NixOS/nixpkgs/3c8a5fa9a699d6910bbe70490918f1a4adc1e462";
    nixpkgs-ollama.url = "github:NixOS/nixpkgs/f173d0881eff3b21ebb29a2ef8bedbc106c86ea5";

    # numtide's llm-agents.nix: broad collection of agent CLIs incl. claude-code.
    # Deliberately NOT following our nixpkgs, to keep its binary cache hits (its
    # outputs are keyed to its own nixpkgs). Baked into the guest so it's realized
    # once on the host and shared read-only into the VM.
    llm-agents.url = "github:numtide/llm-agents.nix";
  };

  outputs =
    inputs@{
      self,
      flake-utils,
      nixpkgs,
      nixos-hardware,
      home-manager,
      ...
    }:
    {
      homeManagerModules = {
        profiles = {
          bat = import ./home-manager/profiles/bat.nix;
          eza = import ./home-manager/profiles/eza.nix;
          fzf = import ./home-manager/profiles/fzf;
          git = import ./home-manager/profiles/git.nix;
          i3 = import ./home-manager/profiles/x11/i3.nix;
          starship = import ./home-manager/profiles/starship;
          tmux = import ./home-manager/profiles/tmux;
          vivid = import ./home-manager/profiles/vivid.nix;
          zoxide = import ./home-manager/profiles/zoxide.nix;
          zsh = import ./home-manager/profiles/zsh.nix;
        };
      };
    }
    // flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        neovim = inputs.nixvim.legacyPackages.${system}.makeNixvimWithModule {
          module = {
            nixpkgs.source = nixpkgs;
            imports = [ ./neovim/default.nix ];
          };
        };
      in
      {
        packages = {
          inherit neovim;

          # Nest homeConfigurations under packages to both be a recognized location
          # by `home-manager switch --flake` and benefit from `eachDefaultSystem`.
          homeConfigurations =
            with nixpkgs.lib;
            let
              user = "dwf";
              mkHome =
                {
                  hostname ? null,
                  username ? user,
                  stateVersion ? "21.11",
                  homePath ? "/home",
                  homeDirectory ? "${homePath}/${username}",
                  nixpkgs ? inputs.nixpkgs,
                  includeNvim ? hostname != null,
                }:
                home-manager.lib.homeManagerConfiguration {
                  pkgs = nixpkgs.legacyPackages.${system};
                  modules = [
                    (if hostname == null then ./home-manager/hosts else ./home-manager/hosts/${hostname})
                    {
                      home = {
                        inherit username homeDirectory stateVersion;
                        packages = optionals includeNvim [ neovim ];
                      };
                    }
                  ];
                  # hostName: for host-generic modules that want it (e.g.
                  # vms/agentspace/*/wrappers.nix) but can't read it off
                  # osConfig, since this is a standalone (non-NixOS-integrated)
                  # home config.
                  extraSpecialArgs = {
                    inherit inputs;
                  }
                  // optionalAttrs (hostname != null) {
                    hostName = hostname;
                  };
                };
            in
            listToAttrs (
              map
                (
                  hostname:
                  nameValuePair (concatStringsSep "@" ([ user ] ++ optionals (hostname != null) [ hostname ]))
                    (mkHome {
                      inherit hostname;
                    })
                )
                [
                  null
                  "perceptor"
                  "shockwave"
                  "skyquake"
                  "superion"
                  "wheeljack"
                  "soundwave"
                ]
            );

          flpak = import ./pkgs/flpak.nix {
            inherit (nixpkgs) lib;
            pkgs = nixpkgs.legacyPackages.${system};
          };
        }
        // (import ./pkgs/zelda3 { pkgs = nixpkgs.legacyPackages.${system}; });

        # agentspace microVM sandboxes: one per agent CLI, each a thin
        # instantiation (vms/agentspace/<name>/sandbox.nix) of the shared
        # builder in vms/agentspace/lib.nix. `nix run .#claude-vm` /
        # `.#agy-vm` boot straight into that agent on whatever directory
        # they're invoked from; `.#claude-vm-shell` / `.#agy-vm-shell` give a
        # debug shell in the same VM (see apps.nix for how they pick an ssh
        # key, not being tied to a real host's metadata/hosts.nix entry). The
        # per-project PATH wrappers are vms/agentspace/<name>/wrappers.nix,
        # which get their hostName via extraSpecialArgs (see mkHome above).
        apps = nixpkgs.lib.optionalAttrs (system == "x86_64-linux") (
          (import ./vms/agentspace/claude/apps.nix {
            inherit inputs system;
            pkgs = nixpkgs.legacyPackages.${system};
          })
          // (import ./vms/agentspace/agy/apps.nix {
            inherit inputs system;
            pkgs = nixpkgs.legacyPackages.${system};
          })
        );

        checks = {
          # `nix eval` is stubbed out (see M.fetch_hash in the test file), so
          # this needs no network access and can run in the build sandbox.
          nix-fetch-hash = pkgs.runCommand "nix-fetch-hash-tests" { } ''
            export HOME=$TMPDIR
            ${neovim}/bin/nvim --headless -i NONE -c "lua dofile('${./neovim/tests/nix-fetch-hash_test.lua}')"
            touch $out
          '';

          # Pure buffer/treesitter edits (plus conform, which needs no
          # network either), so this also runs fine in the build sandbox.
          nix-module-args = pkgs.runCommand "nix-module-args-tests" { } ''
            export HOME=$TMPDIR
            ${neovim}/bin/nvim --headless -i NONE -c "lua dofile('${./neovim/tests/nix-module-args_test.lua}')"
            touch $out
          '';

          # Calls component.constructor(params) directly and drives
          # on_reset/on_output_lines against a fake task table, so no
          # overseer.nvim runtime or network access is needed.
          on-output-capture-metadata = pkgs.runCommand "on-output-capture-metadata-tests" { } ''
            export HOME=$TMPDIR
            ${neovim}/bin/nvim --headless -i NONE -c "lua dofile('${./neovim/tests/on_output_capture_metadata_test.lua}')"
            touch $out
          '';

          # overseer.run_action is stubbed via package.loaded, so this needs
          # no real task runtime or network access.
          on-start-run-action = pkgs.runCommand "on-start-run-action-tests" { } ''
            export HOME=$TMPDIR
            ${neovim}/bin/nvim --headless -i NONE -c "lua dofile('${./neovim/tests/on_start_run_action_test.lua}')"
            touch $out
          '';

          # Calls component.constructor(params) directly and drives on_init
          # against a fake task table, so no overseer.nvim runtime or
          # network access is needed.
          inject-separated-args = pkgs.runCommand "inject-separated-args-tests" { } ''
            export HOME=$TMPDIR
            ${neovim}/bin/nvim --headless -i NONE -c "lua dofile('${./neovim/tests/inject_separated_args_test.lua}')"
            touch $out
          '';
        };
      }
    )
    // rec {
      nixosModules = rec {
        # Hardware profile for MacBookPro11,1, used by skyquake.
        hardware.macbook-pro-11-1 = {
          imports = [
            # Inherit generic Intel CPU and SSD configuration from nixos-hardware.
            nixos-hardware.nixosModules.common-cpu-intel
            nixos-hardware.nixosModules.common-pc-laptop-ssd
            ./nixos/profiles/macbook-pro-11-1.nix
          ];
        };

        # Reusable Home Assistant guest service and VLAN-isolated container modules.
        home-assistant = {
          service = import ./nixos/modules/home-assistant/service.nix;
          container = import ./nixos/modules/home-assistant/container.nix;
        };

        # Caddy reverse proxy for a Samsung Smart TV's local control APIs.
        samsung-tv-reverse-proxy = import ./nixos/modules/samsung-tv-reverse-proxy.nix;

        # Syntactic sugar for setting up HTTPS reverse proxy gateways with
        # certificates provided by Tailscale.
        tailscale-https-reverse-proxy = import ./nixos/modules/tailscale-https.nix;

        # TigerVNC with noVNC web client frontend all managed by systemd.
        vnc = import ./nixos/modules/vnc.nix;

        machines =
          let
            jupyterhub =
              args:
              import ./nixos/profiles/jupyterhub.nix (
                args
                // {
                  pkgs = inputs.nixpkgs-jupyterhub-pinned.legacyPackages.x86_64-linux;
                }
              );
            mkMachine =
              name: modules:
              [
                { system.configurationRevision = nixpkgs.lib.mkIf (self ? rev) self.rev; }
                ./nixos/profiles/global.nix
                (./. + "/nixos/hosts/${name}")
              ]
              ++ modules;
          in
          nixpkgs.lib.mapAttrs mkMachine {
            bumblebee = [
              tailscale-https-reverse-proxy
              vnc
            ];
            cliffjumper = [
              ./nixos/profiles/disable-efi.nix
              "${nixpkgs}/nixos/modules/virtualisation/google-compute-image.nix"
            ];
            kup = [ ];
            perceptor = [
              tailscale-https-reverse-proxy
              home-assistant.container
            ];
            shockwave = [
              ./nixos/profiles/disable-efi.nix
              nixos-hardware.nixosModules.raspberry-pi-4
              nixos-hardware.nixosModules.common-pc-ssd
              ./nixos/modules/auto-abcde.nix
              tailscale-https-reverse-proxy
            ];
            skyquake = [
              hardware.macbook-pro-11-1
            ];
            soundwave = [
              tailscale-https-reverse-proxy
            ];
            superion = [
              nixos-hardware.nixosModules.framework-13-7040-amd
            ];
            wheeljack = [
              tailscale-https-reverse-proxy
              jupyterhub
              ./nixos/profiles/remote-build.nix
              (import ./nixos/profiles/ollama.nix {
                nixpkgs = inputs.nixpkgs-ollama;
              })
            ];
            wreck-gar = [ ];
          };
      };
      nixosConfigurations =
        let
          mkConfiguration =
            name: modules:
            let
              defaultSystem = "x86_64-linux";
              systemOverrides = {
                shockwave = "aarch64-linux";
              };
            in
            nixpkgs.lib.nixosSystem {
              inherit modules;
              system =
                if (builtins.hasAttr name systemOverrides) then
                  (builtins.getAttr name systemOverrides)
                else
                  defaultSystem;
              specialArgs = { inherit nixosModules inputs; };
            };
          crossCompile = arch: {
            nixpkgs = {
              config.allowUnsupportedSystem = true;
              hostPlatform.system = arch;
              buildPlatform.system = "x86_64-linux";
            };
          };
          raspberryPiZeroW =
            name:
            inputs.nixpkgs-raspberrypi.lib.nixosSystem {
              modules = [
                "${inputs.nixpkgs-raspberrypi}/nixos/modules/installer/sd-card/sd-image-raspberrypi.nix"
                (crossCompile "armv6l-linux")
                ./nixos/profiles/rpi-zero-w
                ./nixos/profiles/global.nix
                ./nixos/profiles/disable-efi.nix
                (./. + "/nixos/hosts/${name}")
              ];
              system = "armv6l-linux";
            };
          raspberryPiZeroWHosts = [ "slamdance" ];
          installerModules = [
            "${nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-graphical-gnome.nix"
            "${nixpkgs}/nixos/modules/installer/cd-dvd/channel.nix"
          ];
        in
        {
          # Build with `nix build .#nixosConfigurations.macbook-pro-11-1-installer.config.system.build.isoImage`
          macbook-pro-11-1-installer = nixpkgs.lib.nixosSystem {
            modules = installerModules ++ [ ./nixos/media/macbook-pro-11-1.nix ];
            system = "x86_64-linux";
          };
          installer-with-sshd = nixpkgs.lib.nixosSystem {
            modules = installerModules ++ [ ./nixos/media/with-sshd.nix ];
            system = "x86_64-linux";
          };
        }
        // nixpkgs.lib.mapAttrs mkConfiguration self.nixosModules.machines
        // builtins.listToAttrs (
          map (n: nixpkgs.lib.nameValuePair n (raspberryPiZeroW n)) raspberryPiZeroWHosts
        );
    };
}
