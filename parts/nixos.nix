{ inputs, config, ... }:

{
  flake.nixosConfigurations.nixos-fortnite = config.flake.nixosConfigurations.nixos.extendModules {
    modules = [ ./fortnite.nix ];
  };

  flake.nixosConfigurations.nixos = inputs.nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";

    specialArgs = { inherit inputs; };

    modules = [
      ../configuration.nix
      config.flake.modules.nixos.forgejo
      config.flake.modules.nixos.websites
      config.flake.modules.nixos.hydra
      ./interactive.nix
      ../automation/linux.nix
      ../automation/delivery.nix

      inputs.musnix.nixosModules.musnix

      inputs.home-manager.nixosModules.home-manager

      inputs.sops-nix.nixosModules.sops
      inputs.impermanence.nixosModules.impermanence

      ({ config, lib, ... }: {
        engineering = {
          forgejo = {
            enable = true;
            runnerUUID = "e90c3661-16e0-4dfc-97de-ef7b2966b9ae";
          };
          hydra = {
            enable = true;
            credentialDirectory = "/persist/private/engineering";
          };
        };

        # Provision the dedicated owner once, after Hydra initializes its database.
        systemd.services.hydra-projects.unitConfig.ConditionPathExists =
          "/persist/private/engineering/owner-ready";

        environment.persistence."/persist".directories = lib.optional config.engineering.hydra.enable {
          directory = "/var/lib/hydra";
          user = "hydra";
          group = "hydra";
          mode = "0750";
        } ++ lib.optional config.engineering.forgejo.enable {
          directory = "/var/lib/forgejo";
          user = "forgejo";
          group = "forgejo";
          mode = "0750";
        };

        nix.registry.nixpkgs.flake = inputs.nixpkgs;

        sops = {
          age.keyFile = "/var/lib/sops-nix/key.txt";

          secrets.hotspot-env = {
            sopsFile = ../secrets/hotspot.env.enc;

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
      })
    ];
  };
}
