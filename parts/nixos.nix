{ inputs, config, ... }:

{
  flake.nixosConfigurations.nixos =
    inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";

      specialArgs = { inherit inputs; };

      modules = [
        ../configuration.nix
        config.flake.modules.nixos.websites
        config.flake.modules.nixos.hydra
        config.flake.modules.nixos.hydra
        ./interactive.nix
        ../automation/linux.nix
        ../automation/delivery.nix

        inputs.musnix.nixosModules.musnix

        inputs.home-manager.nixosModules.home-manager

        inputs.sops-nix.nixosModules.sops
        inputs.impermanence.nixosModules.impermanence

        {
          nix.registry.nixpkgs.flake =
            inputs.nixpkgs;

          sops = {
            age.keyFile =
              "/var/lib/sops-nix/key.txt";

            secrets.hotspot-env = {
              sopsFile =
                ../secrets/hotspot.env.enc;

              format = "binary";
              mode = "0400";
            };
          };

          home-manager = {
            sharedModules = [ inputs.disk-explorer.homeManagerModules.default ];
            useGlobalPkgs = true;
            useUserPackages = true;

            users.unix = ../home/unix.nix;
          };
        }
      ];
    };
}
