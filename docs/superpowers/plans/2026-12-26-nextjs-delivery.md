# Next.js Delivery Implementation Plan
Goal: build two independent Next.js apps and deploy tested main updates without manual SSH.
Architecture: immutable standalone Next package, unprivileged NixOS systemd, Nginx loopback proxy; native CI and pinned infrastructure promotion.
1. Add HTTP tests for homepage, canonical, assets, dynamic health, sitemap and robots; prove old static package cannot run. Implement App Router, dependency lock, package, local dev shell; check on Mac and Linux.
2. Adapt routing and recovery tests to proxy real server, add services; validate Linux and Mac system builds, merge and verify live.
3. Implement narrow automatic main pin update, reject untested/stale revisions and unrelated changes, test negative cases. Use existing native CI, sync and rollback workflow. Verify end-to-end promotion with an innocuous update. Document development and rollback.
