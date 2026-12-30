{
  pkgs,
  sites,
  web,
}:
let
  inherit (pkgs) lib;
  inventory = pkgs.writeText "inventory.json" (builtins.toJSON sites);
  experiment = lib.findFirst (name: sites.${name}.profile == "experimental") null (
    builtins.attrNames sites
  );
  trial = lib.optionalAttrs (experiment != null) {
    # Fail a single package at startup. The real delivery watchdog must recover it.
    specialisation.trial.configuration.systemd.services."website-${experiment}".serviceConfig.ExecStart =
      lib.mkForce (
        pkgs.writeShellScript "bad-site" ''
          touch /run/website-${experiment}/failed
          exit 1
        ''
      );
  };
in
pkgs.testers.runNixOSTest {
  name = "website-isolation";
  nodes.machine = { config, ... }: {
    imports = [
      web
      trial
    ];
    virtualisation.memorySize = 3072;
    nix.enable = true;
    system.switch.enable = true;
    environment.systemPackages = [
      pkgs.jq
      (pkgs.writeShellScriptBin "activate-site" (builtins.readFile ../automation/activate))
      (pkgs.writeShellScriptBin "probe" ''
        if ! ${lib.getExe config.system.build.websiteHealth}; then
          touch /var/lib/nixos/delivery/paused
          exit 1
        fi
      '')
    ];
  };
  testScript = ''
    import json
    sites = json.loads(machine.succeed("cat ${inventory}"))
    machine.wait_for_unit("nginx.service")
    origin = "http://127.0.0.1:8080"
    def probe(name: str) -> None:
        site = sites[name]
        host = site["domain"]
        url = origin + site["healthPath"]
        machine.wait_until_succeeds(f"curl -fsS -H 'Host: www.{host}' {url} | jq -e '.status == \"ok\" and .site == \"{host}\"'")
        assert machine.succeed(f"curl -s -o /dev/null -w '%{{http_code}} %{{redirect_url}}' -H 'Host: {host}' '{origin}/a%20b?x=1'") == f"301 https://www.{host}/a%20b?x=1"
        machine.succeed(f"ss -lntH 'sport = :{site['port']}' | grep -F '127.0.0.1:'")
        machine.succeed(f"test $(stat -c %a /run/website-{name}) = 700")

    def pid(name: str) -> str:
        return machine.succeed(f"systemctl show -p MainPID --value website-{name}").strip()

    for name in sites:
        probe(name)
    machine.fail(f"curl -fsS -H 'Host: unknown.invalid' {origin}/")
    for name in sites:
        others = {key: pid(key) for key in sites if key != name}
        for key in others:
            machine.fail(f"runuser -u website-{name} -- ls /run/website-{key}")
        previous = pid(name)
        machine.succeed(f"systemctl kill -s KILL website-{name}")
        machine.wait_until_succeeds(f"test $(systemctl show -p MainPID --value website-{name}) != {previous}")
        probe(name)
        assert all(pid(k) == v for k, v in others.items())

    ${lib.optionalString (experiment != null) ''
      others = {key: pid(key) for key in sites if key != "${experiment}"}
      old = machine.succeed("readlink -f /run/current-system").strip()
      machine.succeed(f"nix-env -p /nix/var/nix/profiles/system --set {old}")
      machine.fail(f"activate-site {old}/specialisation/trial {'2'*40} $(command -v probe)")
      machine.succeed(f"test $(readlink -f /run/current-system) = {old}")
      machine.succeed("test -e /var/lib/nixos/delivery/recovered")
      for name in sites:
          probe(name)
      assert all(pid(k) == v for k, v in others.items()), "unrelated site restarted"
    ''}
  '';
}
