{ pkgs }:
pkgs.testers.runNixOSTest {
  name = "personal-services";
  containers.machine =
    { lib, pkgs, ... }:
    {
      imports = [
        ../modules/personal-services.nix
        ../modules/crab-hole.nix
      ];
      system.stateVersion = "26.05";
      environment.systemPackages = [ pkgs.jq ];
      services.nginx = {
        enable = true;
        virtualHosts."unixteletype.xyz" = {
          listen = [
            {
              addr = "127.0.0.1";
              port = 8080;
            }
          ];
          locations."/".return = "404";
        };
      };
      # No Internet in the test machine. Use an offline deny list.
      services.crab-hole.settings.blocklist.lists = lib.mkForce [
        "file://${pkgs.writeText "test-hosts" "0.0.0.0 tracker.example.org\n"}"
      ];
    };

  testScript = ''
    import json
    machine.wait_for_unit("postgresql.target")
    for service in ["matrix-synapse", "firefox-syncserver", "nginx", "crab-hole"]:
        machine.wait_for_unit(service + ".service")

    url = "http://127.0.0.1:8080"
    headers = "-H 'X-Forwarded-Proto: https' -H 'CF-Connecting-IP: 192.0.2.1'"

    def get(path: str, host: str = "matrix.unixteletype.xyz") -> str:
        return f"curl -fsS {headers} -H 'Host: {host}' {url}{path}"

    def status(path: str, host: str = "matrix.unixteletype.xyz") -> str:
        return machine.succeed(f"curl -sS -o /dev/null -w '%{{http_code}}' {headers} -H 'Host: {host}' {url}{path}").strip()

    machine.wait_until_succeeds(get("/_matrix/client/versions") + " | jq -e '.versions | length > 0'")
    discovery = machine.succeed(get("/.well-known/matrix/client", "unixteletype.xyz"))
    assert json.loads(discovery)["m.homeserver"]["base_url"] == "https://matrix.unixteletype.xyz"
    assert status("/_synapse/admin/v1/register") == "404"
    federation = machine.succeed(get("/.well-known/matrix/server", "unixteletype.xyz"))
    assert json.loads(federation)["m.server"] == "matrix.unixteletype.xyz:443"
    machine.succeed(get("/_matrix/federation/v1/version") + " | jq -e '.server.name'")
    machine.succeed(get("/_matrix/key/v2/server") + " | jq -e '.server_name == \"unixteletype.xyz\"'")
    assert status("/_synapse/admin/v1/server_version") == "404"
    machine.succeed("curl -sS -o /dev/null -w '%{http_code}' -H 'Host: matrix.unixteletype.xyz' http://127.0.0.1:8080/_matrix/client/versions | grep -qx 403")
    machine.succeed("matrix-synapse-register_new_matrix_user -u smoke -p disposable-test-only --no-admin")
    machine.wait_until_succeeds("curl -fsS http://127.0.0.1:15000/__heartbeat__ | jq -e '.status == \"Ok\" and .database == \"Ok\"'")
    machine.wait_until_succeeds("su -s /bin/sh postgres -c 'psql -d firefox_syncserver -Atc \"select node from nodes\"' | grep -Fx https://sync.unixteletype.xyz")
    sync = "sync.unixteletype.xyz"
    assert status("/1.0/sync/1.5", sync) == "404"
    assert status("/123abc/1.0/sync/1.5", sync) == "404"
    assert status("/__heartbeat__", sync) == "404"
    machine.succeed("test $(stat -c %a /var/lib/firefox-syncserver/secrets.env) = 400")
    machine.succeed("sha256sum /var/lib/firefox-syncserver/{secrets.env,token-uri} /var/lib/matrix-synapse/{homeserver.signing.key,registration.secret} > /tmp/keys")
    machine.succeed("systemctl restart firefox-sync-secrets matrix-synapse firefox-syncserver")
    machine.succeed("sha256sum -c /tmp/keys")
    machine.wait_until_succeeds(f"curl -sS -o /dev/null -w '%{{http_code}}' {headers} -H 'Host: {sync}' {url}/$(cut -d/ -f4- /var/lib/firefox-syncserver/token-uri) | grep -Ex '40[01]'")
    for resolver in ["127.0.0.1", "::1"]:
        machine.wait_until_succeeds(f"${pkgs.dig}/bin/dig @{resolver} sub.tracker.example.org A +time=1 +tries=1 | grep -F 'status: NXDOMAIN'")
  '';
}
