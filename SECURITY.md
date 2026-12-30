# Before publishing

```sh
nix shell --inputs-from . nixpkgs#python3 --command python3 scripts/check-public.py
nix shell --inputs-from . nixpkgs#python3 --command python3 tests/test_auto_sync.py
```

Review staged changes and history. Scanners can miss secrets. Only publish through a [PR](CONTRIBUTING.md). Scheduled sync pulls changes.

- Keep private keys, decrypted files, tunnel credentials and recovery bundles outside Git and the readable Nix store. Track only SOPS ciphertext for hotspot credentials.
- Public keys, domains, identifiers and author details are visible. Ignoring a tracked file leaves its history intact.
- Revoke compromised keys and rotate exposed credentials. Removing a file leaves past commits accessible.

## Host boundaries

SSH requires keys and excludes root login. The firewall permits SSH and selected hotspot traffic. The tunnel forwards to loopback nginx. Keep runtime credentials restricted and persistent across ephemeral root resets.

Console autologin leaves a running session accessible to anyone at the machine. Verify graphics and audio after kernel updates.

## Website releases

Never put runtime credentials in registry values or build-time environment
files. Treat Hydra builder access and cache signing as privileged. Keep
[the pilot](docs/hydra.md) disabled until credentials and trust are approved.
