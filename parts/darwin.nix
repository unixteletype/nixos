{ inputs, config, ... }: {
  flake.darwinConfigurations.unix-677 = inputs.nix-darwin.lib.darwinSystem {
    specialArgs = { inherit inputs; };
    modules = [
      ./interactive.nix
      config.flake.modules.darwin.hydraBuilder
      ../darwin.nix
      ../modules/mac-local-ai.nix
      ../automation/mac.nix
      inputs.home-manager.darwinModules.home-manager
      {
        home-manager = {
          sharedModules = [ inputs.disk-explorer.homeManagerModules.default ];
          useGlobalPkgs = true;
          useUserPackages = true;
          users.unix = {
            services.disk-explorer.enable = true;
            imports = [ ../home/unix ../home/mac-python.nix ../home/mac-cli.nix ];
            home.homeDirectory = "/Users/unix";
            home.stateVersion = "26.11";
          };
        };
      }
    ];
  };
}
