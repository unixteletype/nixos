{ inputs, lib, ... }:
{
  imports = [
    inputs.cachyos.nixosModules.cachyos-eac
    inputs.cachyos.nixosModules.epic-eac
  ];

  nixpkgs.overlays = [ inputs.cachyos.overlays.pinned ];

  # The loader is shared. Only the gaming entry uses the signed kernel.
  cachyos-eac.enableBootloader = true;
  specialisation.fortnite.configuration = {
    musnix.kernel.realtime = lib.mkForce false;
    # The binary kernel archive lacks the sources for cpupower.
    powerManagement.cpuFreqGovernor = lib.mkForce null;
    cachyos-eac.enable = true;
    services.epic-eac.enable = true;
  };
}
