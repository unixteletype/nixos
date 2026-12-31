{ config, pkgs, ... }:
let
  reply = "${config.systemd.package}/lib/systemd/systemd-reply-password";
  unlock = pkgs.writeShellScript "unlock-cryptroot" ''
    set -eu
    set -- /run/systemd/ask-password/ask.*
    [ "$#" = 1 ] && [ -f "$1" ] || exit 2
    socket=
    disk=
    while IFS= read -r line; do
      case "$line" in
        Socket=/run/systemd/ask-password/*sck.*) socket=''${line#Socket=} ;;
        Id=cryptsetup:*) disk=yes ;;
      esac
    done < "$1"
    [ -n "$disk" ] && [ -S "$socket" ] || exit 3
    echo READY
    exec ${reply} 1 "$socket"
  '';
in {
  boot.initrd = {
    systemd.tpm2.enable = true;
    luks.devices.cryptroot.crypttabExtraOpts = [ "tpm2-device=auto" ];
    kernelModules = [ "r8169" ];
    systemd = {
      storePaths = [ unlock reply ];
      network.enable = true;
      network.networks."10-victus" = {
        matchConfig.Name = "eno1";
        networkConfig = { DHCP = "ipv4"; IPv6AcceptRA = false; LinkLocalAddressing = "no"; };
        dhcpV4Config.ClientIdentifier = "mac";
        linkConfig.RequiredForOnline = false;
      };
    };
    network.ssh = {
      enable = true;
      port = 2222;
      hostKeys = [ "/persist/private/initrd-ssh/host" ];
      authorizedKeys = [ "restrict ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHLzGoet9J9biQmAKdDufQZNuW1nAKZbQ4mvGldoiNrd victus-unlock" ];
      authorizedKeyFiles = [ ];
      extraConfig = ''
        AllowUsers root@192.168.1.0/24
        DisableForwarding yes
        PermitTTY no
        ForceCommand ${unlock}
      '';
    };
  };
}
