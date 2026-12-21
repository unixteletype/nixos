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
