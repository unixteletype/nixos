{ ... }:
{
  services.xserver.enable = false;

  services.desktopManager.gnome.enable = false;
  services.displayManager.gdm.enable = false;

  services.displayManager.autoLogin.enable = false;
}
