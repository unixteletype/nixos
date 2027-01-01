{ pkgs, ... }:
{
  services.xserver.enable = true;

  services.xserver.displayManager.startx = {
    enable = true;
    generateScript = true;
  };

  services.xserver.windowManager.dwm = {
    enable = true;
    package = (pkgs.dwm.override {
      conf = builtins.readFile ./dwm-config.h;
    }).overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./display/dwm.patch ];
      postPatch = (old.postPatch or "") + "\ncp ${./display/tv-bar.h} tv-bar.h\n";
    });
  };

  services.getty = {
    autologinUser = "unix";
    autologinOnce = true;
  };

  imports = [ ./display ];

  environment.systemPackages = with pkgs; [
    (pkgs.callPackage ./display/terminal.nix { })
    papirus-icon-theme
    dmenu
    surf
    brightnessctl
    playerctl
  ];

  programs.firefox.enable = true;
}
