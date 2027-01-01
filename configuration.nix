{ ... }: {
  services.desktopManager.plasma6.enable = true;

  imports = [
    ./modules/web-hosting.nix
    ./modules/personal-services.nix
    ./modules/crab-hole.nix
    ./hardware-configuration.nix
    ./modules/boot.nix
    ./modules/plymouth.nix
    ./modules/swap.nix
    ./modules/core.nix
    ./modules/impermanence.nix
    ./modules/ephemeral-root.nix
    ./modules/ssh-hardening.nix
    ./modules/accounts.nix
    ./modules/audio.nix
    ./modules/desktop.nix
    ./modules/nvidia.nix
   #./modules/kwallet.nix
    ./modules/networking.nix
    ./modules/security.nix
    ./modules/security-hardening.nix
    ./modules/users.nix
    ./modules/packages.nix
  ];
  local.ephemeralRoot.enable = true;
}
