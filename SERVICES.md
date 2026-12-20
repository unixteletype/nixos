# Personal services on nixos

The NixOS host runs Synapse, Firefox Sync and Crab-hole. The Mac uses the
same flake and does not run these services.

## Matrix

Use a Matrix client such as Element. Enter `unixteletype.xyz` for discovery
or use `https://matrix.unixteletype.xyz` directly. Sign in with your
existing account. Keep the server name stable once users exist.

Public registration, guest access and URL previews are disabled. Matrix federation is served through the existing Cloudflare HTTPS tunnel. Joining a federated room shares its events with participating servers.
To add a regular user, run `sudo matrix-synapse-register_new_matrix_user --no-admin`
on the server and enter a password at the prompt. Keep the admin API local.
Back up your client's encryption recovery key separately.

## Firefox Sync

One Mozilla account can use the server across multiple devices. Mozilla
handles sign-in. PostgreSQL on nixos holds the sync data. Keep the token
URL private so only the intended account can take the first slot.

On the Mac, copy the full URL without displaying it.

```sh
ssh nixos 'sudo cat /var/lib/firefox-syncserver/token-uri' | pbcopy
```

In a signed-out Firefox desktop profile, open `about:config` and set
`identity.sync.tokenserver.uri` to the copied value. Sign in to your
Mozilla account. Repeat on each client. Keep a backup of your local profile
before migrating. Existing Mozilla-hosted data is not copied by the server.
To test from the server, run `curl -fsS http://127.0.0.1:15000/__heartbeat__`.
The normal response has both `database` and `status` set to `Ok`.

## DNS filtering

Crab-hole accepts UDP on 127.0.0.1 and ::1, port 53. It forwards via
DNS over TLS to Cloudflare. The host resolver and hotspot keep their
original settings. An application must explicitly use the loopback
resolver to benefit from filtering.

Run these commands from the NixOS checkout to compare an ordinary answer
with a blocked domain. The second query should return NXDOMAIN.

```sh
nix shell .#nixosConfigurations.nixos.pkgs.dig -c dig @127.0.0.1 example.com
nix shell .#nixosConfigurations.nixos.pkgs.dig -c dig @::1 doubleclick.net
```

## Ingress, data and recovery

The existing Cloudflare tunnel sends the two new proxied hostnames to
`http://127.0.0.1:8080` with the original Host header. HTTPS terminates at
Cloudflare. nginx exposes Matrix client and federation protocol paths, but not Synapse admin endpoints. A 404 at either new
hostname's root is expected. The main site publishes Matrix client
discovery at `/.well-known/matrix/client`.

The two tunnel routes and their proxied CNAME records are managed in
Cloudflare outside this flake. For rollback remove only those two new
routes and records and restore the previous NixOS generation. Preserve
the four website routes and the final 404 rule.

PostgreSQL uses local peer authentication. Back up both databases
(`matrix-synapse` and `firefox_syncserver`) with pg_dump along with
`/var/lib/matrix-synapse` and `/var/lib/firefox-syncserver`. Store backups
encrypted off the host. The three data directories are bind-mounted from
`/persist`. A boot rollback does not roll back their data or schemas.

## Integration test

The test runs with isolated users, a disposable PostgreSQL cluster and
an offline DNS list. It needs a Nix builder with the `uid-range` feature.
Run from the repository root on Linux.

```sh
nix build --no-link --impure --expr '
  let host = (builtins.getFlake (toString ./.)).nixosConfigurations.nixos;
  in import ./tests/personal-services.nix { inherit (host) pkgs; }
'
```
