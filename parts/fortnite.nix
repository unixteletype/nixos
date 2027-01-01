{ inputs, lib, ... }:
{
  imports = [
    inputs.cachyos.nixosModules.cachyos-eac
    inputs.cachyos.nixosModules.epic-eac
  ];

  nixpkgs.overlays = [ inputs.cachyos.overlays.pinned ];

  specialisation.fortnite.configuration = {
    imports = [
      ../modules/epic.nix
      ../modules/display/fortnite-tv.nix
    ];
    services.desktopManager.plasma6.enable = true;
    services.displayManager = {
      plasma-login-manager.enable = true;
      defaultSession = "plasma";
      autoLogin = {
        enable = true;
        user = "unix";
      };
    };

    cachyos-eac.enableBootloader = true;
    musnix.kernel.realtime = lib.mkForce false;
    # The binary kernel archive lacks the sources for cpupower.
    powerManagement.cpuFreqGovernor = lib.mkForce null;
    cachyos-eac.enable = true;
    services.epic-eac.enable = true;
  };
}
