{ config, lib, pkgs, ... }:

let
  cfg = config.local.ephemeralRoot;
in
{
  options.local.ephemeralRoot.enable =
    lib.mkEnableOption "Btrfs ephemeral root";

  config = lib.mkIf cfg.enable {
    # Original @root remains available to old
    # boot generations for recovery.
    fileSystems."/".options = lib.mkForce [
      "x-initrd.mount"
      "subvol=@root-ephemeral"
      "noatime"
      "compress=zstd:3"
    ];

    boot.initrd.systemd.initrdBin = [
      pkgs.btrfs-progs
    ];

    boot.initrd.systemd.services.ephemeral-root = {
      description = "Prepare alternate clean Btrfs root";

      requiredBy = [ "sysroot.mount" ];
      before = [ "sysroot.mount" ];
      after = [ "initrd-root-device.target" ];
      requires = [ "initrd-root-device.target" ];

      unitConfig.DefaultDependencies = false;
      serviceConfig.Type = "oneshot";

      script = ''
        set -eu

        top=/run/btrfs-root-reset
        mkdir -p "$top"

        mount -t btrfs -o subvolid=5 \
          /dev/mapper/cryptroot "$top"

        trap 'umount "$top"' EXIT

        btrfs subvolume show "$top/@root" >/dev/null
        btrfs subvolume show "$top/@root-blank" >/dev/null

        test "$(btrfs property get \
          -ts "$top/@root-blank" ro)" = "ro=true"

        if ! btrfs subvolume show \
          "$top/@root-ephemeral" >/dev/null 2>&1
        then
          test ! -e "$top/@root-ephemeral"

          btrfs subvolume snapshot \
            "$top/@root-blank" \
            "$top/@root-ephemeral"
        fi

        btrfs subvolume show \
          "$top/@root-ephemeral" >/dev/null

        echo "Alternate clean root ready."
      '';
    };
  };
}
