{ config, lib, ... }:
let
  module = import ../modules/forgejo.nix;
in
{
  flake.modules.nixos.forgejo = module;
  flake.nixosModules.forgejo = config.flake.modules.nixos.forgejo;
  perSystem = { pkgs, system, ... }: {
    checks = lib.optionalAttrs (system == "x86_64-linux") {
      forgejo = pkgs.testers.runNixOSTest {
        name = "private-forgejo";
        nodes.machine = {
          imports = [ module ];
          engineering.forgejo.enable = true;
        };
        testScript = ''
          machine.wait_for_unit("forgejo.service")
          machine.wait_until_succeeds("curl -fsS http://127.0.0.1:3010/api/healthz")
          machine.succeed("ss -ltn | grep 127.0.0.1:3010")
          machine.succeed("curl -fsS http://127.0.0.1:3010/user/sign_up | grep -i 'registration is disabled'")
        '';
      };
    };
  };
}
