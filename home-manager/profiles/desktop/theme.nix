# Dark GTK and Qt apps, to sit alongside the tokyonight-moon desktop.
{ pkgs, ... }:
{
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
  };

  qt = {
    enable = true;
    # Qt's own GTK 3 integration (in qtbase): takes its palette and dialogs
    # from the GTK theme above, so no separate Qt style package is needed.
    platformTheme.name = "gtk3";
  };
}
