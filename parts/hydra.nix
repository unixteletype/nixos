{ config, lib, ... }:
let
  sites = config.flake.lib.websiteRegistry;
  module = config.flake.modules.nixos.hydra;
in
{
  imports = [ ../platform/jobs.nix ];

  flake = {
    modules.nixos.hydra =
      import ../modules/hydra.nix { inherit sites; };

    nixosModules.hydra = module;
  };

  perSystem = { pkgs, ... }: {
    checks = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      hydra = import ../tests/hydra.nix {
        inherit pkgs module;
      };
    };
  };
}
