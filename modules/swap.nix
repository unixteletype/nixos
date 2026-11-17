{ ... }: {
  boot.kernelParams = [
    "systemd.gpt_auto=0"
  ];

  swapDevices = [
    {
      device =
        "/dev/disk/by-partuuid/6434f80f-6bf3-48cb-83af-3e42491c6a30";

      randomEncryption.enable = true;
    }
  ];
}
