{ pkgs, ... }:
let
  lid = pkgs.writeShellScript "victus-lid" (builtins.readFile ./lid.sh);
  server = pkgs.writeShellScript "victus-xserver" (builtins.readFile ./server.sh);
  client = pkgs.writeShellScript "victus-session" (builtins.readFile ./client.sh);
in
{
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

  systemd.user.services.victus-display = {
    description = "Manage Victus HDMI and laptop lid";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    path = [ pkgs.xrandr ];
    serviceConfig = {
      ExecStart = "${pkgs.python3}/bin/python3 ${./display.py}";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  environment.etc."victus/layout.conf".source = ./layout.conf;
  environment.loginShellInit = ''
    if [ -z "$DISPLAY" ] && [ "$(tty)" = /dev/tty1 ] && [ "$(id -un)" = unix ]; then
      export XSERVERRC=${server} XINITRC=${client}
      exec startx
    fi
  '';
}
