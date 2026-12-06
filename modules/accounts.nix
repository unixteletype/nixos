{ ... }: {
  services.userborn = {
    enable = true;
    passwordFilesLocation = "/persist/etc";
    importLegacyState = true;
  };

  users.mutableUsers = true;

  # Userborn supplies these through bind mounts; do not replace mounted files.
  environment.etc."subuid".enable = false;
  environment.etc."subgid".enable = false;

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
