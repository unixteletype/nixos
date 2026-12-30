{
  config,
  inputs,
  lib,
  ...
}:
let
  sites = import ../platform/registry.nix { inherit lib; };
  packagesFor =
    system:
    lib.mapAttrs (
      name: _:
      inputs.${name}.packages.${system}.default or (throw "Missing website package ${name} for ${system}")
    ) sites;
  web = config.flake.modules.nixos.websites;
in
{
  flake = {
    lib.websiteRegistry = sites;
    modules.nixos.websites = import ../modules/websites.nix {
      inherit sites;
      packages = packagesFor "x86_64-linux";
    };
    nixosModules.websites = web;
  };
  perSystem =
    { pkgs, system, ... }:
    let
      packages = packagesFor system;
      named =
        suffix: f: lib.mapAttrs' (name: site: lib.nameValuePair "${name}-${suffix}" (f name site)) sites;
    in
    {
      packages = named "website" (name: _: packages.${name});
      checks = {
        website-registry = import ../tests/website-registry.nix { inherit pkgs sites; };
      }
      // named "runtime" (name: _: inputs.${name}.checks.${system}.runtime)
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux (
        named "routing" (
          name: site:
          import ../tests/website-routing.nix {
            inherit pkgs site;
            vhosts = inputs.self.nixosConfigurations.nixos.config.services.nginx.virtualHosts;
            website = packages.${name};
          }
        )
        // {
          websites = import ../tests/websites.nix { inherit pkgs sites web; };
        }
      );
    };
}
