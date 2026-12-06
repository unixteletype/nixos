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

## Automatic publication of saved changes

Home Manager configures the `nixos-config-sync` user timer. While the user session is running, it checks about every 30 seconds. A changed tree must remain stable for at least 20 seconds before validation begins.

The worker creates a temporary Git index and an immutable snapshot, checks for sensitive filenames and credential patterns, scans the snapshot and Git history with Gitleaks, and builds the snapshot with Nix. It commits and pushes only after validation succeeds and after checking that neither the working files nor the user's Git index changed during validation. It never runs `nh os switch`.

- Saved tracked files and new files not excluded by `.gitignore` are candidates for publication, including deletions.
- Manual staging pauses automatic commits, so interactive Git work is not overwritten. After an explicit commit, the next timer run validates and pushes it.
- Failed scans or builds leave edits local. A failed push leaves the validated local commit available for retry.
- A different branch, unexpected remote, divergent remote history, symlink/submodule, or file larger than 4 MiB stops automatic publication for manual review. The worker never force-pushes or resets working files.
- The SSH deploy key is outside the repository and has write access only to this GitHub repository. GitHub host keys were obtained from the GitHub metadata API.
- The worker uses the scanner and script installed by Home Manager. Changes to these implementation files or the timer configuration take effect after the next reviewed `nh os switch`.

```sh
systemctl --user status nixos-config-sync.timer
journalctl --user -u nixos-config-sync.service -n 40
systemctl --user stop nixos-config-sync.timer
systemctl --user start nixos-config-sync.timer
```

Stop the timer before making private experiments in this repository. For a persistent change, disable or modify its Home Manager declaration; the next Home Manager activation restores the declared timer state. Closing the user session or shutting down the machine stops this session-based automation.

## Credentials and publication checks

Private keys, plaintext environment files, Cloudflare tunnel tokens and deployment/recovery bundles stay outside Git. The tracked hotspot file is SOPS-encrypted; its encrypted contents and public recipient metadata are intentionally published. Git author details, public keys, disk identifiers and public domain names are also intentionally visible. Never put plaintext credentials into Nix expressions: Nix source and derivations can enter the readable Nix store.

```sh
nix shell --inputs-from . nixpkgs#python3 --command python3 scripts/check-public.py
nix shell --inputs-from . nixpkgs#python3 --command python3 tests/test_auto_sync.py
```

The publication guard is a focused check, not proof that every secret format is detected. Gitleaks adds broader credential detection. If a real credential is committed or pushed, rotate it; deleting the current file does not remove historical exposure.

To request a sync check immediately, run `systemctl --user start nixos-config-sync.service`. A newly observed edit still waits for the debounce period.
