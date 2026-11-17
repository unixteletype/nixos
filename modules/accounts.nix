{ ... }: {
  services.userborn = {
    enable = true;
    passwordFilesLocation = "/persist/etc";
    importLegacyState = true;
  };

  users.mutableUsers = true;

  systemd.services.userborn.unitConfig.RequiresMountsFor = [
    "/persist/etc"
    "/var/lib/nixos"
  ];

  systemd.services.userborn-import-legacy.unitConfig.RequiresMountsFor = [
    "/persist/etc"
    "/var/lib/nixos"
  ];
}
