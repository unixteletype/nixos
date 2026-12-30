# Victus CI transition

GitHub remains authoritative. Only trusted main branches enter the native Linux worker.
On the Victus, verify gh access to the private disk-explorer repository and commit
statuses as unixteletype. Keep credentials outside the Nix store. Check user service
linger, native-ci.timer, and journalctl --user -u native-ci before retiring the old relay.
Compare the SHA in ~/.local/state/native-ci/PROJECT/status with GitHub and the result link.
An old link can survive a failed build. Run rebuild ci to inspect the Linux worker.
On Mac this command uses SSH. Local rebuild check and rebuild build remain available.
Update any protected branch rules requiring Darwin only after Linux verification.
The Mac no longer runs scheduled sync, lock proposals, CI or promotion. Cleanup remains.

## Private Forgejo

After the [Hydra pilot](hydra.md) is provisioned, set engineering.forgejo.enable = true
on the Victus. On first activation, prepare the empty Forgejo directory tree on persistent storage before mounting it over the tmpfiles directories. Confirm /persist/var/lib/forgejo is mounted at /var/lib/forgejo.
Use port forwarding from a workstation with ssh -N -L 3010:127.0.0.1:3010 nixos.
Open http://127.0.0.1:3010. Create the first administrator using the local Forgejo
admin CLI. Registration and Git over SSH are disabled. Back up the state before upgrades.

Mirror only the reviewed infrastructure main branch to a private repository.
Enable Actions and provision a repository-scoped runner. Set engineering.forgejo.runnerUUID
to its UUID and use sops-nix to provide its raw runner token at /run/secrets/forgejo-runner.
Keep this host runner restricted to owner-controlled workflows. Never run PR code on it.
Verify forgejo-runner-victus.service and dispatch the Hydra monitor from main.
It checks evaluator freshness, not build results. Hydra polls GitHub independently.
No runner has deployment credentials. Do not share the native worker's gh configuration.

## Promotion and rollback

On Linux the promotion timer requires ~/.local/state/website-promotion/enabled.
Leave it absent until the trusted account has reviewed PR and status permissions,
Linux checks pass, and promotion is approved. The paused marker overrides enabled.
Drummemory still requires production approval. Disable promotion first on rollback,
restore the previous NixOS generation, and retain the database, signing keys and repositories.
Use the optional [Mac builder](hydra.md) for Darwin jobs only. Do not restore an older Mac worker without review.
