# Font families for desktop pieces that take one by name, as ./palette.nix
# does for colours. Both are installed in ./apps.nix and set as fontconfig's
# defaults in ./theme.nix.
{
  # The terminal, and anything else monospaced. The Nerd Font build, for its
  # icons.
  mono = "DejaVuSansM Nerd Font";
  # The desktop's own UI: waybar, notifications, the launcher, the lock
  # screen. Icons there fall back to Symbols Nerd Font.
  sans = "Inter";
  size = 9;
}
