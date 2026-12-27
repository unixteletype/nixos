{ inputs, ... }: {
  perSystem = { pkgs, ... }: let
    inherit (pkgs) mkShell;
    web = mkShell { packages = with pkgs; [ nodejs pnpm yarn bun ]; };
    tools = with pkgs; [ git gnumake python314 nodejs cargo rustc ];
  in {
    packages.native-ci = (import ../automation/jobs.nix { inherit pkgs; }).nativeCI;
    packages.nh = pkgs.nh;
    formatter = pkgs.nixfmt;
    devShells = {
      default = mkShell { packages = tools; };
      c = mkShell { packages = with pkgs; [ gnumake autoconf automake gawk clang-tools ]; };
      python = mkShell { packages = with pkgs; [ python314 uv ruff pyright ]; };
      ml = mkShell { packages = [
        (pkgs.python314.withPackages (p: [ p.jupyterlab p.jax p.ollama p.torchvision ]))
      ]; };
      rust = mkShell { packages = with pkgs; [ rustc cargo rustfmt clippy ]; };
      inherit web;
      node = web;
      infrastructure = mkShell { packages = with pkgs; [ opentofu awscli2 sops age jq ]; };
    };
    checks = pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      delivery-recovery = import ../tests/delivery.nix { inherit pkgs; };
      drummemory-routing = import ../tests/website-routing.nix {
        inherit pkgs;
        domain = "drummemory.com";
        vhosts = inputs.self.nixosConfigurations.nixos.config.services.nginx.virtualHosts;
        website = inputs.drummemory.packages.${pkgs.stdenv.hostPlatform.system}.default;
      };
      website-routing = import ../tests/website-routing.nix {
        inherit pkgs;
        vhosts = inputs.self.nixosConfigurations.nixos.config.services.nginx.virtualHosts;
        website = inputs.unixteletype.packages.${pkgs.stdenv.hostPlatform.system}.default;
      };
    } // {
    toolchain = pkgs.runCommandCC "unix-toolchain" { nativeBuildInputs = tools; } ''
      echo 'int main(void) { return 0; }' > main.c
      cc main.c -o smoke
      ./smoke
      git --version
      python3 --version
      node --version
      cargo --version
      rustc --version
      touch "$out"
    '';
    };
  };
}
