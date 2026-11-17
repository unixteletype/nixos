{ config, lib, ... }:

let
  cfg = config.local.ephemeralRoot;
in
{
  options.local.ephemeralRoot.enable =
    lib.mkEnableOption "alternate clean Btrfs root";

  config = lib.mkIf cfg.enable {
    fileSystems."/".options = lib.mkForce [
      "x-initrd.mount"
      "subvol=@root-ephemeral"
      "noatime"
      "compress=zstd:3"
    ];
  };
}
