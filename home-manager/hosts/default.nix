{ lib, pkgs, ... }:
let
  forwardAgentHosts =
    let
      hosts = [
        "bumblebee"
        "cliffjumper"
        "kup"
        "perceptor"
        "shockwave"
        "soundwave"
        "wheeljack"
        "wreck-gar"
      ];
    in
    lib.concatStringsSep " " (hosts ++ (map (h: "${h}.local") hosts));
in
{
  imports = [
    ../profiles/bat.nix
    ../profiles/eza.nix
    ../profiles/fzf
    ../profiles/git.nix
    ../profiles/starship
    ../profiles/tmux
    ../profiles/vivid.nix
    ../profiles/zoxide.nix
    ../profiles/zsh.nix
  ];

  nixpkgs.config.allowUnfree = true;

  # Work around NixOS/nixpkgs#171810
  nixpkgs.config.allowUnfreePredicate = _: true;

  programs = {
    home-manager.enable = true;

    bash.enable = true;

    ssh = {
      enable = true;
      enableDefaultConfig = false;
      settings = {
        "*".compression = true;
        "${forwardAgentHosts}" = {
          forwardAgent = true;
        };
      };
    };
  };

  home = {
    username = "dwf";
    homeDirectory = "/home/dwf";
    stateVersion = "21.11";

    packages = [
      (pkgs.writeShellScriptBin "wol" (
        # You actually need this readFile as you need text, not a storepath reference, which is
        # what replaceVars will give you. So you end up with a script that just contains the
        # storepath, so it tries to execute that but it doesn't have the executable bit set.
        builtins.readFile (
          pkgs.replaceVars ../../scripts/wol.sh { wakeonlan = "${pkgs.wakeonlan}/bin/wakeonlan"; }
        )
      ))
    ];
    sessionVariables.EDITOR = "nvim";
    shellAliases = {
      l = lib.mkDefault "ls";

      # home-manager switch without dotfiles as cwd
      hmsw = "home-manager switch --flake ~/src/dotfiles";

      # Highlight matching lines in a file, preserve coloring in pager
      hl = "rg -N --passthru --color=always";

      # Useful for experimenting with neovim changes before hmsw-ing
      nrnvim = "nix run ~/src/dotfiles#neovim --";

      # xargs that treats lines containing spaces as a single item
      xxargs = "tr '\n' '\0' | xargs -0";
    };
  };
}
