{ config, lib, pkgs, ... }:
let
  plasma = config.services.desktopManager.plasma6.enable;
  python = pkgs.python3.withPackages (p: [ p.pillow ]);
  gallery = pkgs.runCommand "victus-landscapes" { } ''
    mkdir -p "$out"
    ${python}/bin/python ${./landscapes.py} "$out"
  '';
  cursorPath = "${pkgs.kdePackages.breeze}/share/icons:/run/current-system/sw/share/icons";
  lid = pkgs.writeShellScript "victus-lid" (builtins.readFile ./lid.sh);
  server = pkgs.writeShellScript "victus-xserver" (builtins.readFile ./server.sh);
  client = pkgs.writeShellScript "victus-session" (builtins.readFile ./client.sh);
in
{
  imports = [ ./plasma.nix ];

  systemd.services.victus-lid = {
    description = "Keep Victus awake while HDMI is connected";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-logind.service" ];
    path = [ pkgs.systemd pkgs.gnugrep pkgs.coreutils ];
    serviceConfig = {
      ExecStart = lid;
      Restart = "always";
      RestartSec = 3;
    };
  };

  systemd.user.services.victus-gallery = lib.mkIf plasma {
    description = "Rotate the Victus gallery on Plasma";
    wantedBy = [ "plasma-workspace.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "plasma-plasmashell.service" ];
    path = [ pkgs.kdePackages.plasma-workspace pkgs.coreutils ];
    script = ''
      images=(${gallery}/*.jpg)
      while true; do
        slot=$(( $(date +%s) / 900 % ''${#images[@]} ))
        plasma-apply-wallpaperimage "''${images[$slot]}"
        sleep 900
      done
    '';
    serviceConfig = {
      Restart = "on-failure";
      RestartSec = 10;
    };
  };

  systemd.user.services.victus-compositor = lib.mkIf (!plasma) {
    description = "Composite transparent terminal backgrounds";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.picom}/bin/picom --config ${./picom.conf}";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  systemd.user.services.victus-display = lib.mkIf (!plasma) {
    description = "Manage Victus HDMI and laptop lid";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    path = with pkgs; [ xrandr xprop xsetroot xrdb feh xsettingsd ];
    environment = {
      XCURSOR_PATH = cursorPath;
      VICTUS_GALLERY = gallery;
    };
    serviceConfig = {
      ExecStart = "${pkgs.python3}/bin/python3 ${./display.py}";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  environment.etc."victus/layout.conf" = lib.mkIf (!plasma) { source = ./layout.conf; };
  environment.loginShellInit = lib.mkIf (!plasma) ''
    if [ -z "$DISPLAY" ] && [ "$(tty)" = /dev/tty1 ] && [ "$(id -un)" = unix ]; then
      export XCURSOR_PATH=${cursorPath}
      export XSERVERRC=${server} XINITRC=${client}
      exec startx
    fi
  '';
}
