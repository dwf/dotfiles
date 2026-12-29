{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  icon = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/wwmm/easyeffects/48a2a33c5495f92a44e0fa8697ccd3818cd9dded/data/com.github.wwmm.easyeffects.svg";
    hash = "sha256-1QUlD9vwCrfOwCSMoWvAGJzlC2tAXefsWvf73nEqmNU=";
  };
  profileSwitchScript = pkgs.replaceVars ./easyeffects-switch.sh {
    inherit icon;
  };
  # Volume/mute for the output actually in use; see volume-target.jq for why
  # that isn't simply the default sink while EasyEffects runs.
  volumeKey = pkgs.writeShellScript "volume-key" ''
    target=$(${pkgs.pipewire}/bin/pw-dump | ${lib.getExe pkgs.jq} -r -f ${./volume-target.jq})
    exec ${config.services.swayosd.package}/bin/swayosd-client --output-volume "$1" \
      ''${target:+--device "$target"}
  '';
  toggleEasyEffects = pkgs.writeShellScript "toggle-easyeffects" ''
    if systemctl is-active --quiet --user easyeffects; then
      systemctl stop --user easyeffects
      notify-send --expire-time 1500 --icon ${icon} "EasyEffects" "Stopped EasyEffects service."
    else
      systemctl start --user easyeffects
      notify-send --expire-time 1500 --icon ${icon} "EasyEffects" "Started EasyEffects service."
    fi
  '';
in
{
  home.file.".local/share/easyeffects/output".source = pkgs.fetchFromGitHub {
    owner = "ceiphr";
    repo = "ee-framework-presets";
    rev = "27885fe00c97da7c441358c7ece7846722fd12fa";
    hash = "sha256-z2WmozMDMUkiAd+BEc/5+DHgFXDbw3FdsvBwgIj0JmI=";
  };

  services.easyeffects = {
    enable = true;
    preset = "lappy_mctopface";
  };

  programs.niri.settings.binds =
    let
      s = lib.splitString " ";
    in
    {
      XF86AudioRaiseVolume = {
        allow-when-locked = true;
        action.spawn = [
          "${volumeKey}"
          "raise"
        ];
      };
      XF86AudioLowerVolume = {
        allow-when-locked = true;
        action.spawn = [
          "${volumeKey}"
          "lower"
        ];
      };
      XF86AudioMute = {
        allow-when-locked = true;
        action.spawn = [
          "${volumeKey}"
          "mute-toggle"
        ];
      };
      "Shift+XF86AudioLowerVolume".action.spawn = s "${toggleEasyEffects}";
      "Shift+XF86AudioRaiseVolume".action.spawn = s "sh ${profileSwitchScript}";
    };
}
