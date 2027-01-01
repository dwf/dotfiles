# Dark GTK and Qt apps, and default fonts, to sit alongside the
# tokyonight-moon desktop.
{ pkgs, ... }:
let
  fonts = import ./fonts.nix;
in
{
  # For apps that ask fontconfig for a generic family, like Chrome.
  fonts.fontconfig.defaultFonts = {
    sansSerif = [ fonts.sans ];
    monospace = [ fonts.mono ];
  };

  gtk = {
    enable = true;
    # Sets org.gnome.desktop.interface color-scheme in dconf, which the
    # GNOME portal hands to GTK 4/libadwaita apps and Chrome.
    colorScheme = "dark";
    # GTK 3 ignores color-scheme; adw-gtk3 makes it look like libadwaita.
    theme = {
      name = "adw-gtk3-dark";
      package = pkgs.adw-gtk3;
    };
    # Otherwise defaulted to the theme above under our stateVersion, which
    # force-loads that GTK 3 theme's CSS into GTK 4 apps.
    gtk4.theme = null;
    # Also used by Qt (below), rofi (./rofi.nix), mako and waybar's privacy
    # indicator, which looks up symbolic icons by name.
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
    # Also used by Qt, through its GTK 3 platform theme below. A point above
    # the desktop's own UI (./fonts.nix), for app content.
    font = {
      name = fonts.sans;
      size = fonts.size + 1;
    };
  };

  qt = {
    enable = true;
    # Qt's own GTK 3 integration (in qtbase): takes its palette and dialogs
    # from the GTK theme above, so no separate Qt style package is needed.
    platformTheme.name = "gtk3";
  };
}
