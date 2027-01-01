{
  config,
  inputs,
  pkgs,
  ...
}:
{
  imports = [
    ../.
    ../../profiles/neovim.nix
    ../../profiles/desktop
    ./audio.nix
    ./llama-nes.nix
    ./niri.nix
    ./opencode.nix
    ./power-notify.nix
    # `claude-vm`/`agy-vm` wrappers for the agentspace microVMs (the apps
    # they run live alongside in vms/agentspace/<name>/apps.nix, imported by
    # flake.nix). Their `hostName` comes in via extraSpecialArgs (see
    # flake.nix's mkHome).
    ../../../vms/agentspace/claude/wrappers.nix
    ../../../vms/agentspace/agy/wrappers.nix
  ];

  programs = {
    gh.enable = true;
    jujutsu = {
      enable = true;
      settings.user = {
        inherit (config.programs.git.settings.user) name email;
      };
    };
    texlive = {
      enable = true;
      extraPackages = tpkgs: { inherit (tpkgs) scheme-small; };
    };
  };

  services.picom.vSync = true;

  nixpkgs.overlays = [
    inputs.niri-flake.overlays.niri
  ];

  # Larger cursor for the laptop's HiDPI panel.
  home.pointerCursor.size = 48;

  home.packages = with pkgs; [
    calibre
    prusa-slicer
    pv
  ];
}
