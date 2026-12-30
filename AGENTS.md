# Engineering workflow

Follow [CONTRIBUTING.md](CONTRIBUTING.md) for every change, including post-merge cleanup. Keep one implementation issue active across the Engineering board. Use the existing GitHub CLI and native workers. Read [worker operations](docs/native-ci.md) and [maintenance](MAINTENANCE.md) before host changes. Never activate, alter credentials, expose data or remove unrelated work without explicit approval.

Read [website operations](docs/websites.md) before changing pins.
Keep Hydra in shadow mode until both native hosts demonstrate parity.
Use the cf CLI for Cloudflare unless the project has a Wrangler configuration.
