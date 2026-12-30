{
  inputs = {
    # For eachDefaultSystem wrapper. Does not depend on nixpkgs.
    flake-utils.url = "github:numtide/flake-utils";

    # Pin centrally to nixpkgs stable, home-manager / nixvim follow suit.
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";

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
    # thing in the lockfile. epireyn's fork is the maintained one;
    # sodiboo/niri-flake hasn't been updated since 2026-08.
    niri-flake = {
      url = "github:epireyn/niri-flake";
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
      home-manager,
      ...
    }:
    {
      homeManagerModules = {
        profiles = {
          bat = ./home-manager/profiles/bat.nix;
          eza = ./home-manager/profiles/eza.nix;
          fzf = ./home-manager/profiles/fzf;
          git = ./home-manager/profiles/git.nix;
          starship = ./home-manager/profiles/starship;
          tmux = ./home-manager/profiles/tmux;
          vivid = ./home-manager/profiles/vivid.nix;
          zoxide = ./home-manager/profiles/zoxide.nix;
          zsh = ./home-manager/profiles/zsh.nix;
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
              # Each host file declares all of its own imports (user, home
              # directory, neovim, ...); flake inputs arrive as the `inputs`
              # extra special arg.
              mkHome =
                {
                  hostname ? null,
                }:
                home-manager.lib.homeManagerConfiguration {
                  inherit pkgs;
                  modules = [
                    (if hostname == null then ./home-manager/hosts else ./home-manager/hosts/${hostname})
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
    // {
      # Exported as paths (not imported functions) so that importing one both
      # here and from another flake deduplicates instead of redeclaring options.
      nixosModules = {
        # Reusable Home Assistant guest service and VLAN-isolated container modules.
        home-assistant = {
          service = ./nixos/modules/home-assistant/service.nix;
          container = ./nixos/modules/home-assistant/container.nix;
        };

        # Declarative NixOS containers attached directly to a VLAN via macvlan.
        vlan-container = ./nixos/modules/vlan-container.nix;

        # Caddy reverse proxy for a Samsung Smart TV's local control APIs.
        samsung-tv-reverse-proxy = ./nixos/modules/samsung-tv-reverse-proxy.nix;

        # Syntactic sugar for setting up HTTPS reverse proxy gateways with
        # certificates provided by Tailscale.
        tailscale-https-reverse-proxy = ./nixos/modules/tailscale-https.nix;

        # TigerVNC with noVNC web client frontend all managed by systemd.
        vnc = ./nixos/modules/vnc.nix;

        # Each host's module list. Hosts declare all of their own imports
        # (global.nix, modules, nixos-hardware, ...), so this is just the host
        # directory; it stays a list so other flakes can append to it.
        machines = nixpkgs.lib.genAttrs [
          "bumblebee"
          "cliffjumper"
          "kup"
          "perceptor"
          "shockwave"
          "soundwave"
          "superion"
          "wheeljack"
          "wreck-gar"
        ] (name: [ (./nixos/hosts + "/${name}") ]);
      };

      # Modules that need flake inputs get them via the `inputs` special arg.
      nixosConfigurations =
        let
          mkConfiguration =
            _name: modules:
            nixpkgs.lib.nixosSystem {
              # Set here rather than in a shared module: a flake building
              # nixosModules.machines itself should record its own revision.
              modules = modules ++ [
                { system.configurationRevision = self.rev or self.dirtyRev or null; }
              ];
              specialArgs = { inherit inputs; };
            };
        in
        {
          installer-with-sshd = mkConfiguration "installer-with-sshd" [ ./nixos/media/with-sshd.nix ];
        }
        // nixpkgs.lib.mapAttrs mkConfiguration self.nixosModules.machines;
    };
}
