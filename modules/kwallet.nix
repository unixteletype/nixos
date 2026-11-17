{ pkgs, ... }: {

  services.displayManager.autoLogin = {
    enable = true;
    user = "unix";
  };

  systemd.services.plasmalogin.serviceConfig.KeyringMode =
    "inherit";

  security.pam.services.plasmalogin-autologin.rules.auth = {
    systemd_loadkey = {
      order = 0;
      control = "optional";
      modulePath =
        "${pkgs.systemd}/lib/security/pam_systemd_loadkey.so";
    };

    plasmalogin = {
      order = 1;
      control = "include";
      modulePath = "plasmalogin";
    };
  };
}
