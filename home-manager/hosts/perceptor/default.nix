{ inputs, pkgs, ... }: {
  imports = [
    ../.
    ../../../vms/agentspace/claude/wrappers.nix
    ../../../vms/agentspace/agy/wrappers.nix
  ];

  home.packages = with inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}; [
    claude-code
    antigravity-cli
    antigravity-hub
  ];
}
