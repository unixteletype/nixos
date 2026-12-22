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
| Daily | Linux checks upstream releases. Mac writes `proposed.lock` at 12:12 |
| Saturday 11:22 | Mac prepares a local `updates/` branch after a successful build |
| Wednesday 11:32 | Both hosts preview Nix cleanup |

The weekly job waits for existing proposals to close once the guard is activated. Test the proposal on both hosts and follow the [PR workflow](CONTRIBUTING.md). Preserve unmerged changes.

## Pause and inspect

- User jobs: inspect `~/.local/state/nixos-maintenance/maintenance.log`. Create `paused` beside it to pause sync and proposals. Confirm no job is running before clearing a stale `busy` directory.
- Cleanup: inspect `/var/log/nixos-clean.log` on Mac or `journalctl -u nixos-clean` on Linux. The system pause marker is `/etc/nixos-maintenance-paused`.
- Cleanup preserves five recent generations and the last 30 days. It skips GC root cleanup. Deletion and optimization require separate approval and the root-owned `/etc/nixos-maintenance-gc-enabled` marker.

Use [native CI controls](docs/native-ci.md) to pause builds independently.
