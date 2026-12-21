# NixOS configuration

This is the configuration used by my NixOS machine. `/home/unix/nixos` is the single working repository and the source used by `nh`. The public repository is https://github.com/unixteletype/nixos.

## Components

The flake pins nixpkgs and uses flake-parts to assemble the `nixos` system through `parts/nixos.nix`. System modules live under `modules/`; Home Manager configuration lives under `home/`.

The setup includes Home Manager, musnix, PipeWire and an Ardour JACK wrapper, impermanence with an ephemeral Btrfs root, sops-nix with age, Userborn, Xorg with customized dwm, AMD/NVIDIA PRIME offload, and nginx behind an outbound Cloudflare Tunnel.

This is a real host configuration, not a portable installer. Disk identifiers, GPU bus IDs, usernames, interface names and public SSH keys belong to this machine. Generate your own hardware configuration and review every module before adapting it.

## Build and activate

```sh
cd /home/unix/nixos
nh os build . --hostname nixos
nh os switch . --hostname nixos
```

## Continuous integration and delivery

GitHub Actions checks the locked flake, native toolchain, development shells and host derivation on Linux and Apple Silicon for pull requests and main. Use Actions → Infrastructure → Run workflow with full enabled for complete builds. Large systems may exceed hosted disk limits. No job activates a machine. Scheduled sync pulls clean main checkouts every five minutes. See [maintenance](MAINTENANCE.md) for activation and rollback.

### Start an application

```sh
nix flake new -t github:unixteletype/nixos#app my-app
cd my-app
nix flake lock
git init -b main
git add flake.nix flake.lock .github
nix flake check --no-update-lock-file
nix build --no-link
nix run
```

Replace hello with your package and smoke test. Commit the lock and workflow. Linux runs by default. Enable darwin in the caller for Apple Silicon. Existing apps can copy templates/app/.github/workflows/ci.yml if they expose packages.<system>.default and checks.<system>. Review the pinned reusable workflow revision when updating.

Main pushes upload each successful platform’s Nix binary cache and output.txt for three days. Only use artifacts from a successful overall run at the intended commit. These unsigned caches are for trusted builds, never secrets or local data. To reproduce locally, check out the same commit and run nix build --no-update-lock-file. Revert a release through a reviewed Git revert. No automatic installation.

## Credentials and publication checks

Private keys, plaintext environment files, Cloudflare tunnel tokens and deployment/recovery bundles stay outside Git. The tracked hotspot file is SOPS-encrypted; its encrypted contents and public recipient metadata are intentionally published. Git author details, public keys, disk identifiers and public domain names are also intentionally visible. Never put plaintext credentials into Nix expressions: Nix source and derivations can enter the readable Nix store.

```sh
nix shell --inputs-from . nixpkgs#python3 --command python3 scripts/check-public.py
nix shell --inputs-from . nixpkgs#python3 --command python3 tests/test_auto_sync.py
```

The publication guard is a focused check, not proof that every secret format is detected. Gitleaks adds broader credential detection. If a real credential is committed or pushed, rotate it; deleting the current file does not remove historical exposure.
