{ lib, ... }: {
  fileSystems."/persist".neededForBoot = true;

  sops.age.keyFile =
    lib.mkForce "/persist/var/lib/sops-nix/key.txt";

  environment.persistence."/persist" = {
    hideMounts = true;

    directories = [
      "/etc/nixos"
      "/var/lib/nixos"
      {
        directory = "/var/lib/sops-nix";
        mode = "0700";
      }
      "/var/lib/NetworkManager"
      {
        directory = "/etc/NetworkManager/system-connections";
        mode = "0700";
      }
      "/var/log"
    ];

    files = [
      "/etc/machine-id"
      "/etc/ssh/ssh_host_ed25519_key"
      "/etc/ssh/ssh_host_ed25519_key.pub"
      "/etc/ssh/ssh_host_rsa_key"
      "/etc/ssh/ssh_host_rsa_key.pub"
    ];
  };
}
