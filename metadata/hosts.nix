# Per-host metadata keyed by networking.hostName. Used to generalize things
# that used to be hardcoded to one machine.
#
# Each host may set:
#   publicKey      The host user's (passphrased) login key. Trusted for dwf on
#                  every host via nixos/profiles/global.nix, and by this
#                  host's agentspace VMs.
#   agentspaceKey  A passphraseless key at ~/.ssh/agentspace_ed25519 used only
#                  by this host's agentspace VM wrappers (vms/agentspace/lib.nix)
#                  to SSH into the VM. Deliberately NOT trusted anywhere else,
#                  so it grants nothing beyond VMs the local user already runs.
{
  perceptor.agentspaceKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII27Z8qOl60+89By6xAB0jRCilg9FGmclBWqy3RAc5sU dwf@perceptor";
  superion.publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPdP+JZY3fGyoAz1iRO5NVMcc+L43qlrGwhqKoLZfeIq";
  wheeljack.publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMfMWW0Aoj1n1vyN6tKV6vobg6XjDsoSaDGGzF+qjyPO";
  soundwave.publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICE57KT7QbABAqFvunur9tYnMHSmr6NbzMvVMVMLgv/+";
}
