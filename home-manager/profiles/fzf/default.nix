{
  config,
  pkgs,
  lib,
  ...
}:
{
  programs = {
    fzf = {
      enable = true;
      fileWidget = {
        command = "fd --type f --color=always";
        options = [
          "--ansi"
          "--preview '${pkgs.bat}/bin/bat --color=always {}'"
        ];
      };
      changeDirWidget = {
        command = "fd --type d --color=always";
        options = [
          "--ansi"
          "--preview '${pkgs.eza}/bin/eza --color=always --group-directories-first --icons -F {} -1'"
        ];
      };
    };
    bash = lib.mkIf config.programs.fzf.enableBashIntegration {
      initExtra = lib.mkAfter (builtins.readFile ./ripgrep.sh);
    };
    zsh = lib.mkIf config.programs.fzf.enableZshIntegration {
      initContent = lib.mkAfter (builtins.readFile ./ripgrep.sh);
    };
  };

  home = {
    shellAliases = {
      frg = "rfv";
    };
    packages = [
      (pkgs.writeShellScriptBin "git-fzs" (
        builtins.readFile (
          pkgs.replaceVars ./fzf_git_status.sh {
            inherit (pkgs)
              bat
              boxes
              eza
              fzf
              git
              ;
          }
        )
      ))
    ];
  };
}
