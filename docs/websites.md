# Website operations

Run these commands in either application checkout.

```sh
nix run .#dev
# In a second terminal
PORT=4100 nix run .#preview
```

The development command installs the locked npm dependencies offline if
`node_modules` is absent. After changing the lock, use `nix develop -c npm ci`.
Keep the server on loopback. The default `nix run` serves the standalone build.

| Command | Purpose |
| --- | --- |
| `nix fmt` | Format Nix and application sources |
| `nix run .#lint`, `nix run .#typecheck` | Inspect the current checkout |
| `nix flake check --no-update-lock-file`, `nix run .#test` | Check the Git snapshot, including standalone HTTP behavior |
| `nix build`, `nix build .#sbom` | Build the site or its lockfile CycloneDX inventory |
| `nix run .#benchmark` | Measure 100 sequential local homepage requests |
| `nix develop -c npm audit` | Query current advisories separately from offline checks |

Linux also checks Chromium at 360 and 1440 pixels with axe. Check keyboard
navigation and screen readers separately. Keep generated files, environment
files and credentials out of Git. Review every lifecycle script when changing
npm dependencies. Run `nix shell --inputs-from . nixpkgs#prefetch-npm-deps -c prefetch-npm-deps package-lock.json`
to refresh the dependency hash. Commit both npm files and the new hash.

## Register a site

1. Add a unique name, apex domain, port and profile to [sites.json](../platform/sites.json).
   Inspect defaults with `nix eval --json .#lib.websiteRegistry`.
2. Use a reviewed, immutable infrastructure revision as the app's
   `platform` input with `flake = false`. Import `platform/next` with
   `npmDepsHash`. The npm name selects the registry entry. The version comes
   from package.json. Optional arguments are `node` and `runtimeInputs`
   (functions of pkgs) and `npmBuildScript`. Keep the TypeScript, npm,
   standalone, health, canonical URL and discovery file contracts.
3. Add the exact app revision to the infrastructure inputs. Keep its own
   dependency graph. Update the lock and test both systems. Review the new
   source and maintainers before a native worker starts polling main.
4. Arrange separate approval for tunnel and DNS changes. Use the cf CLI
   unless the project has a Wrangler configuration. Never open an origin port.

## Release

Work on one clean infrastructure review branch per pin. Run
`./scripts/website-release drummemory` to prepare a production change.
The script requires current main and the owner-issued Linux success.
Review the entire lock diff. Verify the exact candidate with
`./scripts/verify-platform` on both hosts. Keep its JSON with release evidence.
The Linux VM stages the actual services, tests isolation and induces failure.

The Linux timer may merge **experimental** fast-forwards only. It validates the
Linux package paths against standalone evaluation and rejects graph changes.
The first source-only input, future platform bumps and toolchain changes need
manual lock review. Stop the old promoter before rolling out this policy.
Do not merge app updates until the new Linux worker and Linux delivery
gate have been activated and verified. The previous generation cannot
enforce new gates. Verify Linux status publication before retiring the Mac relay.

After approval, a production package change requires a root-owned mode 0600
record in `/var/lib/nixos/delivery/approved-<name>` on the host. Record
the exact merged infrastructure SHA after successful staging.

```json
{"revision":"<40 hex characters>","staged":true,"database":"stateless"}
```

Both sites are stateless. Before adding a database, isolate its role,
persistent volume and runtime credentials. Check forward and backward
compatibility against a restored backup. Use `compatible-restore-tested`
only after recording that evidence. The gate checks the operator's
attestation. It cannot validate a future schema or restore data itself.
Never use a manual host switch to skip this gate.

## Recover one site

```sh
./scripts/website-release unixteletype --rollback "$KNOWN_GOOD_INFRA_SHA"
git diff -- flake.nix flake.lock platform/sites.json
```

Use a verified ancestor, check that the other pin is unchanged, and follow
the same staging and PR process. A rollback sets `hold` on the affected
experimental site. Remove it through review after fixing main. Production
rollbacks also require approval. For an unsuccessful host trial, inspect
`journalctl -u nixos-delivery` and [host recovery](../MAINTENANCE.md).
Generation recovery cannot undo a data migration.

## Observe

Run `./scripts/website-metrics '1 hour ago'` on Linux for request counts,
5xx rates, bytes and latency percentiles. Empty samples return null.
Use `systemctl show website-drummemory -p MemoryCurrent -p CPUUsageNSec -p TasksCurrent`
for service counters. Logs omit request details in the custom access format.
Restrict access to error logs. Check the live edge with an HTTP/3-capable
curl using `--http3-only --tlsv1.3`, then repeat with `--http2` and
`--http1.1`. Check the actual negotiated version and the response body.
