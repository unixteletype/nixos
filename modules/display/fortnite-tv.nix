{ pkgs, ... }:
{
  systemd.user.services.fortnite-tv = {
    description = "Restore the closed-lid LG TV layout in Plasma";
    wantedBy = [ "plasma-workspace.target" ];
    after = [ "plasma-plasmashell.service" ];
    partOf = [ "graphical-session.target" ];
    path = [ pkgs.kdePackages.libkscreen ];
    environment.QT_QPA_PLATFORM = "wayland";
    serviceConfig = {
      ExecStart = "${pkgs.python3}/bin/python ${./fortnite-tv.py}";
      Restart = "on-failure";
      RestartSec = 10;
    };
  };
}
