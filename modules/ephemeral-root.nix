{ config, lib, pkgs, ... }:

let
  cfg = config.local.ephemeralRoot;
in
{
  options.local.ephemeralRoot.enable =
    lib.mkEnableOption
      "one-time guarded Btrfs root renewal";

  config = lib.mkIf cfg.enable {
    boot.initrd.systemd.initrdBin = [
      pkgs.btrfs-progs
    ];

    boot.initrd.systemd.services.ephemeral-root = {
      description = "Preserve old Btrfs root and create clean root";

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

        cleanup() {
          if [ ! -e "$top/@root" ] &&
             [ -d "$top/@root-before-ephemeral" ]; then
            mv "$top/@root-before-ephemeral" \
               "$top/@root" || true
          fi
          umount "$top" || true
        }
        trap cleanup EXIT

        btrfs subvolume show "$top/@root"
        btrfs subvolume show "$top/@root-blank"

        test "$(btrfs property get \
          -ts "$top/@root-blank" ro)" = "ro=true"

        # Only perform the first reset.
        if [ -e "$top/@root-before-ephemeral" ]; then
          echo "First reset already completed."
          exit 0
        fi

        test ! -e "$top/@root-next"

        btrfs subvolume snapshot \
          "$top/@root-blank" "$top/@root-next"

        mv "$top/@root" \
           "$top/@root-before-ephemeral"

        mv "$top/@root-next" "$top/@root"

        echo "Clean Btrfs root prepared."
      '';
    };
  };
}
