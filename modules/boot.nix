{ config, pkgs, ... }:
let
  install = pkgs.writeShellApplication {
    name = "install-victus-boot";
    runtimeInputs = with pkgs; [ coreutils diffutils gnused sbsigntool systemdUkify ];
    text = builtins.readFile ./install-victus-boot.sh;
  };
in
{
  imports = [ ./remote-unlock.nix ];
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot = {
    enable = true;
    extraInstallCommands = ''
      ${install}/bin/install-victus-boot "$1" ${config.boot.loader.efi.efiSysMountPoint}
    '';
  };
}
