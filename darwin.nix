{ inputs, pkgs, ... }:
{
  nixpkgs.hostPlatform = "aarch64-darwin";
  system.stateVersion = 6;
  system.primaryUser = "unix";
  users.users.unix.home = "/Users/unix";

  # Bootstrap without replacing the already-working Nix installation/daemon.
  nix.enable = false;

  environment.systemPackages = [
    pkgs.nh
    (pkgs.writeShellScriptBin "victus-unlock" ''
      exec /usr/bin/xcrun swift ${./packages/VictusUnlock.swift} "$@"
    '')
    (import ./packages/codex.nix { inherit pkgs; })
  ];
  environment.variables.NH_DARWIN_FLAKE = "/Users/unix/nixos";
  programs.zsh.enable = true;

  security.sudo.extraConfig = ''
    unix ALL=(ALL:ALL) NOPASSWD: ALL
  '';

  # Preserve the existing Touch ID sudo configuration during bootstrap.
  security.pam.services.sudo_local.enable = false;
}
