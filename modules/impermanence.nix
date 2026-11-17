{ lib, ... }: {
  fileSystems."/persist".neededForBoot = true;

  sops.age.keyFile = lib.mkForce
    "/persist/var/lib/sops-nix/key.txt";

  sops.age.sshKeyPaths = lib.mkForce [
    "/persist/etc/ssh/ssh_host_ed25519_key"
  ];

  services.openssh.hostKeys = lib.mkForce [
    {
      type = "rsa";
      bits = 4096;
      path = "/persist/etc/ssh/ssh_host_rsa_key";
    }
    {
      type = "ed25519";
      path = "/persist/etc/ssh/ssh_host_ed25519_key";
    }
    {
      type = "mldsa44-ed25519";
      path =
        "/persist/etc/ssh/ssh_host_mldsa44_ed25519_key";
    }
  ];

  environment.etc."machine-id".source =
    "/persist/etc/machine-id";

  environment.persistence."/persist" = {
    hideMounts = true;

    directories = [
      "/etc/nixos"
      "/var/lib/nixos"
      "/var/lib/userborn"
      {
        directory = "/var/lib/sops-nix";
        mode = "0700";
      }
      "/var/lib/NetworkManager"
      {
        directory =
          "/etc/NetworkManager/system-connections";
        mode = "0700";
      }
      "/var/lib/systemd"
      "/var/log"
    ];

    files = [];
  };
}
