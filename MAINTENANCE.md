# Maintaining ~/nixos

This branch keeps the existing GitHub main history and replaces the old publishing timer with pull-only sync. The existing SSH push credentials stay local. Nothing here activates a system on a schedule.

## Review and cutover

Run scripts/host check and scripts/host build from the staged Mac clone. Run scripts/test-victus there to test the same commit over SSH in a new, separate directory. Its printed result link keeps that Linux build available. Review the Git diff including the public release metadata before publishing. Never copy credentials or private files into this public repository.

After both builds pass and publication is approved, stop the old nixos-config-sync.timer on the Victus and wait for any running sync to finish before changing ~/nixos. Confirm no unsaved or unpublished changes. Merge through GitHub, keep a backup of the old Mac checkout pointing at git.unixteletype.xyz, and put a clean checkout of the GitHub main branch at ~/nixos on each host. Check both HEADs match the tested revision, or retest the merge result. Review then run ./scripts/host switch separately. Keep ~/Projects/nix-config and its generations available for rollback. It still points at the original unified configuration.

## Regular work

- Both machines fetch public main every five minutes while the user scheduler is active. Only clean main checkouts can advance. Commit and push edits intentionally. macOS runs the agent for logged-in users, with an explicit unix check. Review ~/.local/state/nixos-maintenance/maintenance.log. Create a file called paused there to pause user jobs. If a crash leaves busy behind, verify no job is active before removing the empty directory.
- The Mac checks for new inputs daily at 12:12 and writes proposed.lock outside the checkout. On Saturday at 11:22 it creates a local updates/YYYY-Www branch after the Darwin checks and build pass. Use ./scripts/test-victus updates/YYYY-Www to verify that branch manually. If main has advanced, rebase and retest both hosts. Review before pushing. No automatic publication, merge, activation or reboot.
- On Wednesday at 11:32 the system job previews nh cleanup of all profiles. Inspect /var/log/nixos-clean.log on macOS or journalctl -u nixos-clean on Linux. The job preserves the current generation, five recent generations and all generations from the last 30 days, and skips GC root cleanup. Only after reviewing and approving the preview should an administrator enable deletion and optimisation with a root-owned /etc/nixos-maintenance-gc-enabled marker. The /etc/nixos-maintenance-paused marker blocks cleanup. Pause before rollback or maintenance. The staged Linux clones and linked build outputs must be reviewed separately for disk use.
- After activation use rebuild check, rebuild, and rebuild switch. To recover, reapply the known-good configuration from ~/Projects/nix-config or use the prior NixOS boot entry. Check for the old publication timer after any rollback.
