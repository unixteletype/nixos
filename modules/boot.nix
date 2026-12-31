{ config, pkgs, ... }:
let
  install = pkgs.writeShellApplication {
    name = "install-victus-boot";
    runtimeInputs = with pkgs; [ python3 cryptsetup util-linux systemd coreutils diffutils gnused sbsigntool systemdUkify ];
    runtimeEnv = {
      POLICY = toString (pkgs.writeText "boot-policy.py" (builtins.readFile ./boot-policy.py));
      PCRLOCK = "${pkgs.systemd}/lib/systemd/systemd-pcrlock";
    };
    text = builtins.readFile ./install-victus-boot.sh;
  };
in
{
  system.build.victusBoot = install;
  imports = [ ./remote-unlock.nix ];
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 3;
    extraInstallCommands = ''
      ${install}/bin/install-victus-boot "$1" ${config.boot.loader.efi.efiSysMountPoint}
    '';
  };
}
