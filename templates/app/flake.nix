{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  outputs = { nixpkgs, ... }:
    let
      each = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-darwin" ];
      packages = each (system: {
        default = nixpkgs.legacyPackages.${system}.writeShellApplication {
          name = "hello";
          text = "echo 'Hello from Nix'";
        };
      });
    in {
      inherit packages;
      checks = each (system: {
        smoke = nixpkgs.legacyPackages.${system}.runCommand "test-hello" { } ''
          test "$(${packages.${system}.default}/bin/hello)" = "Hello from Nix"
          touch "$out"
        '';
      });
      devShells = each (system: {
        default = nixpkgs.legacyPackages.${system}.mkShell {
          packages = [ packages.${system}.default ];
        };
      });
    };
}
