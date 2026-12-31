{ pkgs, ... }:
let
  runtime = pkgs.appimage-run.override {
    extraPkgs = p: with p; [ gnutls cacert openssl curl libgcrypt krb5 ];
  };
  launcher = pkgs.writeShellScriptBin "epic-games-launcher" ''
    exec ${runtime}/bin/appimage-run "$HOME/Applications/EpicGamesLauncher.AppImage" "$@"
  '';
  fortnite = pkgs.writeShellScriptBin "fortnite" ''
    exec ${launcher}/bin/epic-games-launcher 'com.epicgames.launcher://apps/fn:4fe75bbc5a674f4f9b356b5c90567da5:Fortnite?action=launch'
  '';
in
{
  environment.systemPackages = [
    launcher
    fortnite
    (pkgs.makeDesktopItem {
      name = "victus-fortnite";
      desktopName = "Fortnite (Epic Games)";
      exec = "${fortnite}/bin/fortnite";
      categories = [ "Game" ];
    })
  ];
  systemd.user.services.epic-auth-agent = {
    description = "Desktop authentication agent for Epic installation";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    serviceConfig.ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
  };
}
