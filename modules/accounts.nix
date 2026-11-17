{ ... }: {
  services.userborn = {
    enable = true;
    passwordFilesLocation = "/persist/etc";
  };

  users.mutableUsers = true;
}
