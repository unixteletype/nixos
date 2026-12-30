{ pkgs, module }:
let
  # Exercise a real evaluation and builder without the network or host credentials.
  fixture = pkgs.writeTextDir "flake.nix" ''
    {
      outputs = { ... }: {
        hydraJobs.x86_64-linux.package = derivation {
          name = "verified-hydra-fixture";
          builder = "/bin/sh";
          system = "x86_64-linux";
          args = [ "-c" "echo verified > $out" ];
          allowSubstitutes = false;
        };
      };
    }
  '';
in
pkgs.testers.runNixOSTest {
  name = "hydra-pilot";
  nodes.machine = { lib, config, ... }: {
    imports = [ module ];
    virtualisation.memorySize = 4096;
    nix.enable = true;
    nix.settings = {
      substituters = [ ];
      experimental-features = [
        "nix-command"
        "flakes"
      ];
    };
    engineering.hydra = {
      enable = true;
      sources.fixture = "path:${fixture}";
    };
    environment.systemPackages = [ pkgs.jq ];
    systemd.services =
      lib.genAttrs
        [
          "hydra-builder"
          "hydra-queue-runner"
          "hydra-server"
          "hydra-projects"
        ]
        (_: {
          requires = [ "fixture-secrets.service" ];
          after = [ "fixture-secrets.service" ];
        })
      // {
        fixture-secrets = {
          after = [ "hydra-init.service" ];
          requires = [ "hydra-init.service" ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            UMask = "0077";
          };
          path = [
            config.nix.package
            pkgs.openssl
          ];
          script = ''
            mkdir -p /run/secrets
            openssl rand -hex 32 > /run/secrets/hydra-builder
            openssl rand -hex 32 > /run/secrets/hydra-password
            nix-store --generate-binary-cache-key test-cache-1 /run/secrets/hydra-signing /run/public
            { cat /run/secrets/hydra-password; cat /run/secrets/hydra-password; } |
              /run/current-system/sw/bin/hydra-create-user engineering --role create-projects --password-prompt
          '';
        };
      };
  };
  testScript = ''
    machine.start()
    for unit in ["postgresql.target", "hydra-init.service", "fixture-secrets.service",
                 "hydra-server.service", "hydra-queue-runner.service", "hydra-builder.service",
                 "hydra-evaluator.service", "hydra-projects.service"]:
        machine.wait_for_unit(unit, timeout=100)
    machine.succeed("systemctl restart hydra-projects")
    base = "http://127.0.0.1:3005"
    def api(path: str) -> str:
        return f"curl -fsS -H 'Accept: application/json' {base}/{path}"
    machine.wait_until_succeeds(api("build/1") + " | jq -e '.finished == 1 and .buildstatus == 0'", timeout=150)
    out = machine.succeed(api("build/1") + " | jq -r '.buildoutputs.out.path'").strip()
    machine.succeed(f"grep -Fx verified {out}")
    machine.succeed(f"nix store verify --store {base} --trusted-public-keys \"$(cat /run/public)\" --sigs-needed 1 {out}")
    machine.fail("runuser -u nobody -- test -r /run/secrets/hydra-signing")
    machine.succeed("ss -lnt | grep '127.0.0.1:3005'")
  '';
}
