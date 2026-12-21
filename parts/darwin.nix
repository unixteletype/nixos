{ inputs, ... }: {
  flake.darwinConfigurations.unix-677 = inputs.nix-darwin.lib.darwinSystem {
    specialArgs = { inherit inputs; };
    modules = [
        ./interactive.nix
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
            imports = [ ../home/unix ../home/mac-python.nix ];
            home.homeDirectory = "/Users/unix";
            home.stateVersion = "26.11";
          };
        };
      }
    ];
  };
}
