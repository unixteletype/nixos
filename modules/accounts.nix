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
    "/var/lib/userborn"
  ];

  systemd.services.userborn-import-legacy.unitConfig.RequiresMountsFor = [
    "/persist/etc"
    "/var/lib/nixos"
    "/var/lib/userborn"
  ];
}
