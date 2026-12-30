# Check a build

```sh
cd ~/.local/state/native-ci
cat */status
tail -40 nixos/build.log
readlink nixos/result
```

Compare the merge SHA with both local status files and GitHub’s `native/aarch64-darwin` and `native/x86_64-linux` results. Check the output links too. **A failed build leaves the last successful link in place.**

## If a result is missing

Workers poll about every five minutes. Jobs run serially and can skip intermediate commits. After two missed polls, check for a running build, a `paused` marker or an unavailable SSH session.

| Host | Inspect | Poll now |
| --- | --- | --- |
| Victus | `systemctl --user status native-ci.timer` | `systemctl --user start native-ci.service` |
| Mac | `launchctl print gui/$(id -u)/org.nixos.native-ci` | `launchctl kickstart gui/$(id -u)/org.nixos.native-ci` |

The Mac relays private history to Linux and posts both results. Poll the Mac again after Linux finishes. Keep SSH presence checks intact.

- **Retry:** while idle, move the failed project’s `status` to a fresh backup name. Pending builds retry automatically.
- **Pause:** create `~/.local/state/native-ci/paused`. Rename it to resume.
- **Recover:** revert through a PR. [Host activation](../MAINTENANCE.md) is separate.

## Register an app

```sh
nix flake new -t github:unixteletype/nixos#app my-app
cd my-app
nix flake lock
git init -b main
git add flake.nix flake.lock
nix flake check --no-update-lock-file
nix build --no-link
nix run
```

Replace the sample package and test. Review maintainers and trusted main before registration. Add `my-app private` or `my-app public` to `~/.local/state/native-ci/projects` on both hosts. Public projects require anonymous HTTPS access. Removing an entry stops polling and retains data.

Keep mirrors, logs and results private. The Mac needs authenticated Git, `gh` and SSH access to `nixos`. Built-in projects need no registration.

## Why two workers?

[The baseline](https://github.com/unixteletype/nixos/pull/9) found relay delays. Hydra would still need builder access and add database recovery work. Revisit if queues or missed revisions become routine. Monitor mirror growth with `du -sk` and closure sizes with `nix path-info -S`. Shared paths overlap.

[Disk Explorer](https://github.com/unixteletype/disk-explorer/blob/main/docs/user-services.md) runs separately. The Mac configuration enables the viewer. Linux and automatic delivery remain opt-in.

## Check both workers from the Mac

Run `./scripts/verify-native-ci` from the infrastructure checkout with GitHub CLI authenticated.
It checks scheduler registration, pause markers, relay access, both built-in projects' current main statuses on GitHub and each host, result directories and packaged viewer revisions.
A nonzero exit can mean a build is still pending. Inspect the logs above before retrying.
This snapshot cannot prove a fresh poll after restart, the system output's provenance or activation.

## Compare checkout, CI and active system

Use `rebuild status` or `./scripts/host status`. Compare the live GitHub SHA with HEAD.
Matching store paths show identical system outputs, not necessarily identical commits.
`rebuild ci` on Linux inspects the Linux worker directly and both published GitHub results.
On Darwin it also inspects the remote worker over SSH. Linux uses the public GitHub API.
`rebuild fetch` refreshes origin/main. `rebuild sync` only fast-forwards clean main
after both GitHub statuses and the local infrastructure result pass for the fetched SHA.
This manual gate does not change the existing scheduled sync job. No command above activates a host.

## Website migration

Both website projects are built in from [the registry](../platform/sites.json).
The two original infrastructure and viewer projects retain their status checks.
Use [the pilot runbook](hydra.md) for the shadow queue and
[website releases](websites.md) for promotion.
