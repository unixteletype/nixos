{ ... }: {
  users.users.unix = {
    isNormalUser = true;

    extraGroups = [
      "networkmanager"
      "wheel"
      "audio"
    ];
  };
}
