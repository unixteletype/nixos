{ pkgs, ... }:
{
  services.xserver.enable = true;

  services.xserver.displayManager.startx = {
    enable = true;
    generateScript = true;
  };

  services.xserver.windowManager.dwm = {
    enable = true;
    package = pkgs.dwm.override {
      conf = builtins.readFile ./dwm-config.h;
    };
  };

  services.getty = {
    autologinUser = "unix";
    autologinOnce = true;
  };

  environment.loginShellInit = ''
    if [ -z "$DISPLAY" ] && [ "$(tty)" = "/dev/tty1" ]; then
      exec startx
    fi
  '';

  environment.systemPackages = with pkgs; [
    st
    dmenu
    surf
    brightnessctl
    playerctl
  ];

  programs.firefox.enable = true;
}
