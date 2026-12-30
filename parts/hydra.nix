{
  inputs,
  config,
  lib,
  ...
}:
let
  module = import ../modules/hydra.nix { sites = config.flake.lib.websiteRegistry; };
in
{
  imports = [
    ../platform/jobs.nix
    ./mac-builder.nix
  ];
  flake.modules.nixos.hydra = module;
  flake.nixosModules.hydra = config.flake.modules.nixos.hydra;
  perSystem = { pkgs, system, ... }: {
    checks = {
      host =
        if system == "x86_64-linux" then
          inputs.self.nixosConfigurations.nixos.config.system.build.toplevel
        else
          inputs.self.darwinConfigurations.unix-677.system;
    }
    // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      hydra = import ../tests/hydra.nix { inherit pkgs module; };
    };
  };
}
