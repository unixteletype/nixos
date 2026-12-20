{ lib, ... }: {
  fileSystems."/persist".neededForBoot = true;

  # A missing bind mount must not create fresh databases or a new identity.
  systemd.services = {
    # PostgreSQL already requires the mount containing its versioned dataDir.
    matrix-synapse.unitConfig.RequiresMountsFor = "/var/lib/matrix-synapse";
    firefox-sync-secrets.unitConfig.RequiresMountsFor = "/var/lib/firefox-syncserver";
  };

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
      {
        directory = "/var/lib/postgresql";
        user = "postgres";
        group = "postgres";
        mode = "0700";
      }
      {
        directory = "/var/lib/matrix-synapse";
        user = "matrix-synapse";
        group = "matrix-synapse";
        mode = "0700";
      }
      {
        directory = "/var/lib/firefox-syncserver";
        mode = "0700";
      }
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
