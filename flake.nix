
{
  description = "Unix's declarative NixOS";

  inputs = {
    nixpkgs.url =
      "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts.url =
      "github:hercules-ci/flake-parts";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    musnix = {
      url = "github:musnix/musnix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs@{
    nixpkgs,
    flake-parts,
    home-manager,
    musnix,
    ...
  }:
    flake-parts.lib.mkFlake
      { inherit inputs; }
      {
        systems = [ "x86_64-linux" ];

        flake.nixosConfigurations.nixos =
          nixpkgs.lib.nixosSystem {
            system = "x86_64-linux";

            specialArgs = { inherit inputs; };

            modules = [
              ./configuration.nix

              musnix.nixosModules.musnix

              home-manager.nixosModules.home-manager

              {
                nix.registry.nixpkgs.flake =
                  inputs.nixpkgs;

                home-manager = {
                  useGlobalPkgs = true;
                  useUserPackages = true;

                  users.unix = { ... }: {
                    home.username = "unix";
                    home.homeDirectory = "/home/unix";

                    home.stateVersion = "26.05";

                    programs.home-manager.enable = true;
                  };
                };
              }
            ];
          };
      };
}

