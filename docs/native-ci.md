# Native worker operations

The Nix configurations install native-ci.timer and org.nixos.native-ci at the next approved activation. A session-only bootstrap ends when the user manager exits. The worker is pinned at installation. Updating main builds a candidate without installing it.

Each worker stores its bare Git copies, build logs, status and result links under ~/.local/state/native-ci. Restrict access to that directory. Private repositories include the history reachable from main. Only the context and outcome are posted to GitHub. The Mac requires authenticated Git HTTPS access, gh and SSH alias nixos with the existing ~/.ssh/nixos identity. Public repositories are fetched via HTTPS.

## Add a trusted project

After reviewing the main branch and its maintainers, add a line such as `my-app private` or `my-app public` once to ~/.local/state/native-ci/projects on each host. Use a repository name under unixteletype. The two built-in projects are nixos and disk-explorer. Public projects must be readable anonymously. Keep paths, secrets and mutable data outside Git. Never register an untrusted repository. Removing an entry stops future polling but retains its data.

## Inspect or retry

```sh
cd ~/.local/state/native-ci
cat */status
tail -40 nixos/build.log
readlink nixos/result
```

A status identifies the exact revision. Check for success before using result because a failed build leaves the previous link in place. To retry a failed revision, move its status file to status.previous while idle. The next poll retries. Touch ~/.local/state/native-ci/paused to pause future polls on that host. Rename it to resume. An offline Mac delays GitHub updates.

On Linux inspect `systemctl --user status native-ci.timer` and run `systemctl --user start native-ci.service`. On macOS inspect `launchctl print gui/$(id -u)/org.nixos.native-ci` and run `launchctl kickstart gui/$(id -u)/org.nixos.native-ci`.

## Deployment and rollback

Review the exact successful commit and local changes before activating through the existing host wrapper. Never switch a dirty checkout as if it were the tested commit. Keep prior generations. Revert unwanted commits through Git and allow fresh builds. For host recovery see MAINTENANCE.md. Stopping the timer or unloading the agent leaves prior generations intact.

## CI decision, December 2026

Keep the two trusted-main workers. Defer Hydra, PostgreSQL and a monitoring service. The main failure observed was a delayed SSH relay. A scheduler still needs authenticated access to both builders. Revisit if builds regularly queue behind other projects, required revisions are skipped, or multiple maintainers need history and scoped access.

### Evidence and limits

- GitHub merge to final green on both systems took 50 seconds for the configuration PR #4, 317 seconds for Disk Explorer #17 and 35 seconds for #18. These samples include manual polls. Pending to success on Darwin was 25, 12 and 12 seconds respectively. Linux statuses can arrive one Mac polling interval late. These are end-to-end observations, not pure build times or a queue SLA.
- launchd runs at load and every five minutes. The enabled Linux user timer starts after one minute and waits five minutes after completion. Jobs run serially and coalesce intermediate commits. A lock prevents concurrent runs. A long build can delay the next poll indefinitely.
- Each project retains one latest successful result link, the latest log, status and a growing Git mirror. Measured combined host and application closure sizes were below 18 GiB per worker, before discounting overlap with installed generations. This is an upper bound on referenced NAR bytes for this sample, not extra physical disk usage. Check closure size with `nix path-info -S` on resolved result links and mirror growth with `du -sk`. No automatic pruning.
- Isolated worker simulations with mocked commands verified stale remote success becomes pending, successful duplicates skip, interrupted pending work retries and a failed revision waits for explicit retry. User job registration and fresh invocations are separate from a reboot test. Verify after the next approved restart before claiming persistence.

### Recovery

Compare the exact main SHA with both status records, both result links and the two GitHub contexts. A green older commit or a successful timer exit alone is insufficient. If stale after two expected polls, check running builds, paused markers, timer registration and SSH availability before retrying. A private revision must reach Linux first. After Linux finishes, run the Mac poll again. If user presence is required, restore an authorized session. Never weaken SSH policy to clear a pending status. Repeat the comparison after login or reboot. Retain the prior working output on failure.

### Cost of switching

[Hydra](https://github.com/NixOS/hydra) offers jobsets, scheduling and history. A pilot would need an isolated service account, trusted inputs, restricted builder access, private UI, log and output retention limits, and a separate database role. Budget for schema upgrades, [PostgreSQL backups](https://www.postgresql.org/docs/current/backup.html), restore drills and rebuildable store outputs. Database recovery alone cannot restore missing outputs. Compare against the same native revisions in parallel, test offline recovery and keep current workers authoritative until parity is demonstrated. No deployment or configuration changes in this decision.

## Disk Explorer user service

Both hosts import the pinned Home Manager module. It is disabled by default. Keep its own application dependencies locked to the reviewed upstream revision. When updating the pin, check both native results and review the lockfile before merging. A host build does not activate a service.

To opt in on one machine, add `services.disk-explorer.enable = true;` inside its Home Manager user configuration, leaving the other host unchanged. First verify a readable persistent inventory and check the port. Follow the [viewer setup and rollback guide](https://github.com/unixteletype/disk-explorer/blob/cda7038125cee1b2bc680b35884842e219276a46/docs/user-services.md). Obtain approval before switching.
