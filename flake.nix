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

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs@{
    nixpkgs,
    flake-parts,
    home-manager,
    musnix,
    sops-nix,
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

              sops-nix.nixosModules.sops

              {
                nix.registry.nixpkgs.flake =
                  inputs.nixpkgs;

                sops = {
                  age.keyFile =
                    "/var/lib/sops-nix/key.txt";

                  secrets.hotspot-env = {
                    sopsFile =
                      ./secrets/hotspot.env.enc;

                    format = "binary";
                    mode = "0400";
                  };
                };

                home-manager = {
                  useGlobalPkgs = true;
                  useUserPackages = true;

                  users.unix = ./home/unix.nix;
                };
              }
            ];
          };
      };
}
