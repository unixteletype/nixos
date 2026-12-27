# Website delivery
Both Next.js App Router projects run as standalone services on NixOS. Nginx accepts only tunnel traffic on localhost:8080 and routes the www hosts to 127.0.0.1:3100 and :3101. Apex redirects, Matrix discovery, sitemap and robots remain in place. Runtime directories are writable by a distinct dynamic service user; each restart re-creates the runtime from its pinned Nix package. The runtime is ephemeral: don't use it for permanent user uploads or databases. Provision state and secrets separately if needed.

Develop on your Mac in ~/Projects/unixteletype or ~/Projects/drummemory:
```sh
nix develop
npm ci
npm run dev
```
Local ports 3100 and 3101. Commit and push feature branches; merge website PRs when ready. Native CI tracks main on both physical hosts. The Mac promotion job checks every five minutes, requires both exact-commit native statuses from the owner, and opens a narrowly scoped infrastructure PR updating only the two explicit website pins and their lock nodes. A new dependency graph needs manual review. The job builds the exact candidate on both hosts before merging; existing NixOS native CI and delivery independently rebuild merged main, check the services, and activate with rollback. No paid runners or new credentials. If the Mac is offline or the SSH/CLI session is unavailable, deployment waits. Main history must remain fast-forward. A failed candidate is held for review until changes or a manually approved retry.
 
Check ~/.local/state/website-promotion/promotion.log, GitHub native statuses and infrastructure PRs. Pause promotion by creating ~/.local/state/website-promotion/paused; resume by removing that flag. The existing NixOS delivery pause and rollback controls still apply. Revert a bad website via a new revert commit on its main; CI promotes the revert. Restore earlier NixOS generation if urgently required, and pause delivery to prevent reactivation. No existing data or old website directories are removed.
