# Dark GTK and Qt apps, and default fonts, to sit alongside the
# tokyonight-moon desktop.
{ lib, pkgs, ... }:
let
  fonts = import ./fonts.nix;
  palette = import ./palette.nix;

  # libadwaita's named colours, which it builds its CSS variables from.
  adwaitaColors = with palette; {
    window_bg_color = bg;
    window_fg_color = fg;
    # Lists and content; about what NewsFlash's (fixed) article pane draws.
    view_bg_color = bg;
    view_fg_color = fg;
    headerbar_bg_color = bg_dark;
    headerbar_fg_color = fg;
    headerbar_backdrop_color = bg_dark;
    sidebar_bg_color = bg_dark;
    sidebar_fg_color = fg;
    sidebar_backdrop_color = bg_dark;
    secondary_sidebar_bg_color = bg_dark;
    secondary_sidebar_fg_color = fg;
    secondary_sidebar_backdrop_color = bg_dark;
    dialog_bg_color = bg_dark;
    dialog_fg_color = fg;
    popover_bg_color = bg_dark;
    popover_fg_color = fg;
    card_fg_color = fg;
    # Light accents, so dark text on them.
    accent_bg_color = blue;
    accent_fg_color = bg_dark;
    destructive_bg_color = red;
    destructive_fg_color = bg_dark;
    success_bg_color = green;
    success_fg_color = bg_dark;
    warning_bg_color = yellow;
    warning_fg_color = bg_dark;
    error_bg_color = red;
    error_fg_color = bg_dark;
  };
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
    # Loaded above apps' own CSS, so it also overrides themes built into
    # apps (e.g. NewsFlash's); pick their default (Adwaita) theme.
    gtk4.extraCss = lib.concatStrings (
      lib.mapAttrsToList (name: color: "@define-color ${name} ${color};\n") adwaitaColors
    );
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
