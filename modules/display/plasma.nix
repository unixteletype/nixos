{ config, lib, pkgs, ... }:
lib.mkIf config.services.desktopManager.plasma6.enable {
  services.displayManager = {
    plasma-login-manager.enable = true;
    defaultSession = "plasma";
    autoLogin = {
      enable = true;
      user = "unix";
    };
  };

  systemd.user.services.victus-tv = {
    description = "Restore the closed-lid LG TV layout in Plasma";
    wantedBy = [ "plasma-workspace.target" ];
    after = [ "plasma-plasmashell.service" ];
    partOf = [ "graphical-session.target" ];
    path = [ pkgs.kdePackages.libkscreen ];
    environment.QT_QPA_PLATFORM = "wayland";
    serviceConfig = {
      ExecStart = "${pkgs.python3}/bin/python ${./tv.py}";
      Restart = "on-failure";
      RestartSec = 10;
    };
  };
}
