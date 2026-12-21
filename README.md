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

The Victus runs the Linux worker with a systemd user timer. The Mac runs the Apple Silicon worker with launchd. Each polls every five minutes while its user session is active. Only reviewed main branches on the local allowlist are trusted. Keep write and merge access limited to trusted maintainers. No public PR jobs, hosted runners, system switches or credential forwarding.

The Victus fetches public repositories independently. The Mac passes private main history over SSH and publishes both commit statuses using its existing GitHub login. Private updates and Linux status reporting wait for the Mac and SSH connectivity. Both workers check locked flakes and build the native system or default application. Nix keeps the last successful output linked locally. See [worker operations](docs/native-ci.md).

### Start an application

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

Replace hello with your package and smoke test. Push main and register the repository on both machines following the worker guide. Review code before merging. Each application must support both architectures.

## Credentials and publication checks

Private keys, plaintext environment files, Cloudflare tunnel tokens and deployment/recovery bundles stay outside Git. The tracked hotspot file is SOPS-encrypted; its encrypted contents and public recipient metadata are intentionally published. Git author details, public keys, disk identifiers and public domain names are also intentionally visible. Never put plaintext credentials into Nix expressions: Nix source and derivations can enter the readable Nix store.

```sh
nix shell --inputs-from . nixpkgs#python3 --command python3 scripts/check-public.py
nix shell --inputs-from . nixpkgs#python3 --command python3 tests/test_auto_sync.py
```

The publication guard is a focused check, not proof that every secret format is detected. Gitleaks adds broader credential detection. If a real credential is committed or pushed, rotate it; deleting the current file does not remove historical exposure.
