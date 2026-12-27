{ inputs, ... }: {
  perSystem = { pkgs, config, ... }: let
    inherit (pkgs) mkShell;
    web = mkShell { packages = with pkgs; [ nodejs pnpm yarn bun ]; };
    tools = with pkgs; [ git gnumake python314 nodejs cargo rustc ];
  in {
    packages.native-ci = (import ../automation/jobs.nix { inherit pkgs; }).nativeCI;
    packages.website-promote = (import ../automation/jobs.nix { inherit pkgs; }).websitePromote;
    packages.website-promote-agent = pkgs.writeText "org.nixos.website-promote.plist"
      (pkgs.lib.generators.toPlist { escape = true; } {
        Label = "org.nixos.website-promote";
        ProgramArguments = [ (toString config.packages.website-promote) ];
        StartInterval = 300;
        RunAtLoad = true;
        ProcessType = "Background";
      });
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
      website-promotion = pkgs.runCommand "website-promotion-test" {
        nativeBuildInputs = [ pkgs.python3 ];
      } ''
        mkdir -p automation tests
        cp ${../automation/website_promote.py} automation/website_promote.py
        cp ${../tests/test_website_promote.py} tests/test_website_promote.py
        python3 -m unittest discover -s tests -p test_website_promote.py
        touch "$out"
      '';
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
