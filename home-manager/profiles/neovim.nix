# This flake's own nixvim-based neovim package.
{ inputs, pkgs, ... }:
{
  home.packages = [ inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.neovim ];
}
