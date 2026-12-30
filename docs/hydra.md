# Hydra pilot

```sh
# On the trusted Linux builder
nix build --no-link .#checks.x86_64-linux.hydra
./scripts/verify-platform
```

The disposable VM starts PostgreSQL, the server, evaluator, queue runner
and authenticated Linux builder. It applies the project specification twice,
builds an offline fixture and verifies its signed NAR using a temporary key.
The native workers remain authoritative until live parity is demonstrated.

## Before enabling

- Review [the service](../modules/hydra.nix) and builder trust. The NixOS
  module grants daemon trust to the queue runner and Linux builder. Protect
  all three main branches and review changes before they reach a worker.
  Never attach forks or untrusted PRs. Keep the server and RPC on loopback.
- Get approval for credentials and activation. Provision root-only files
  under `/persist/private/engineering/` on Victus. Use `hydra-builder` for a random
  shared builder token, `hydra-password` for the project owner password and
  `hydra-signing` for a private Nix cache signing key. Verify the corresponding
  public key independently. Never put secret values in Nix expressions.
- Set `engineering.hydra.enable = true` only after approval. Back up
  PostgreSQL and check the persistent mount first. On initial setup, after
  hydra-init, provision the dedicated owner using
  `hydra-create-user engineering --role create-projects --password-prompt`.
  Create the root-owned marker `/persist/private/engineering/owner-ready` and restart hydra-projects. It manages only the named main jobsets.
- Optional `engineering.hydra.githubStatus` needs a status-only token in
  `hydra-github`. Hydra publishes separate contexts. Leave this off during
  initial shadow testing.
- On a reviewed, dedicated Mac builder account with appropriate daemon
  permissions, install the token at `/var/lib/hydra-builder/token` (owner `_hydrabuilder`, mode 0600) and use `nix run .#hydra-builder`.
  The command opens a temporary SSH forward to the existing Linux host.
  Verify the builder identity in Hydra before submitting work. The pilot
  has no persistent Mac agent. The hidden builder account is Nix-trusted, which is root-equivalent. Only connect to the reviewed coordinator and main jobsets. Restart the installer daemon once after trust changes, when no builds are in progress.
- Verify the local cache before adding any trusted keys or substituters.
  Use `nix store verify --store http://127.0.0.1:3005 --trusted-public-keys "$PUBLIC_KEY" --sigs-needed 1 "$OUTPUT"`.
  Keep it private. A signer on a personal machine must never be trusted by
  unrelated machines.

## Cutover and recovery

Inspect /machines on port 3005 and the last evaluation for each main
jobset. Compare the exact revision, every job, derivation and output with
the JSON from both native hosts. Record queue latency and failures.
A matching job definition alone cannot demonstrate live queue parity.
Keep the five most recent evaluations. Use the stock Hydra GC-root timer
and the [existing cleanup policy](../MAINTENANCE.md).

Before switching status writers, test a failing build, retry and signed
restore. Preserve the native Linux delivery check. Retire only the
corresponding polls after approval. Keep private project polling independent.

On failure stop the pilot's scheduling and retain the native workers.
Inspect journal entries for hydra-projects, hydra-evaluator,
hydra-queue-runner and hydra-builder. Preserve /var/lib/hydra, the hydra
database and the signing identity separately. Restore an encrypted dump
into an isolated PostgreSQL instance and compare jobsets and latest build
paths before recovery. Do not overwrite the live cluster. Reconcile managed
projects after restore. Rebuild missing artifacts from the verified pins.
