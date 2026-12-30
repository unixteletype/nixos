# Host maintenance

```sh
cd ~/nixos
git status -sb
./scripts/host check
./scripts/host build
```

## Activate or roll back

Use a clean checkout at the verified commit. Review the full host diff, including privileges. **Get approval before running `./scripts/host switch`.**

Keep the previous generation. For recovery, select the previous NixOS boot entry or rebuild the last known good configuration. Check for the legacy publishing timer after rollback. [Back up service data separately](SERVICES.md#ingress-data-and-recovery).

## Scheduled jobs

| When | What runs |
| --- | --- |
| Every five minutes | Fast-forward clean `main` checkouts only |
| Daily | Linux checks upstream releases. Mac checks are manual |
| Wednesday 11:32 | Both hosts preview Nix cleanup |


## Pause and inspect

- User jobs: inspect `~/.local/state/nixos-maintenance/maintenance.log`. Create `paused` beside it to pause sync and proposals. Confirm no job is running before clearing a stale `busy` directory.
- Cleanup: inspect `/var/log/nixos-clean.log` on Mac or `journalctl -u nixos-clean` on Linux. The system pause marker is `/etc/nixos-maintenance-paused`.
- Cleanup preserves five recent generations and the last 30 days. It skips GC root cleanup. Deletion and optimization require separate approval and the root-owned `/etc/nixos-maintenance-gc-enabled` marker.

Use [native CI controls](docs/native-ci.md) to pause builds independently.

## Unattended NixOS delivery

Scheduled checkout updates require clean main, the published Linux check and the local CI output.
On Victus, nixos-delivery.timer checks every five minutes. It independently rebuilds the
GitHub revision, compares the store path, then tries it before changing the boot profile.
Only the owner's native Linux success on current main qualifies. Treat merge access and the
owner's GitHub credentials as equivalent to root access. The Mac remains manually activated.

Inspect with `journalctl -u nixos-delivery -n 40`. Pause new trials with
`sudo touch /var/lib/nixos/delivery/paused`. Rename that marker to resume.
A failed trial restores the previous system and holds the revision in `failed`.
Inspect logs and fix forward or revert. A pending trial is retried for recovery by
a six-minute watchdog and on the next delivery run. Select the previous boot entry
for manual recovery. This cannot undo data migrations, detect every connectivity
failure or repair a kernel that fails on the next boot. No automatic reboots.
The Linux flake check exercises recovery in a VM. Native NixOS trial switching and
systemd provide the single-host rollout without adding a deploy-rs controller.

Production website changes also require the [revision-specific release record](docs/websites.md#release).
Follow [Hydra recovery](docs/hydra.md#cutover-and-recovery) if the pilot is enabled.

## Victus boot

Normal boot installs sign the store's systemd-boot and a unified kernel image
using db.key and db.crt under /persist/private/secureboot-victus. Provision
/persist/private/initrd-ssh/host separately. Its copy in the ESP is readable
with physical access, so never reuse that SSH key for normal logins.
Use wired Ethernet and the paired Mac's victus-unlock command at the disk prompt.
Local passphrase entry remains available. Keep the tested victus-unlock.conf
rescue entry and its GC root. To boot it once use
`sudo bootctl set-oneshot victus-unlock.conf` before restarting.
Signing does not enroll keys or change firmware enforcement.
