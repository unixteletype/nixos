# Fortnite boot specialisation

The opt-in `nixos-fortnite` host extends the regular Victus configuration.
Its default entry keeps the normal kernel. Only the `fortnite` entry selects
the CachyOS EAC kernel and Epic integration. Both entries share systemd-boot,
storage, accounts, network services and application data.

Build without installing or restarting anything on Victus.

```sh
out=$(nix build --no-link --print-out-paths --no-update-lock-file .#nixosConfigurations.nixos-fortnite.config.system.build.toplevel)
ls -l "$out/kernel" "$out/specialisation/fortnite/kernel"
```

A successful build verifies packaging only. Review the
[pinned module requirements](https://github.com/xddxdd/nix-cachyos-kernel/blob/70b9fba33d2b6446b918d7ab49fc9c748b35fe82/docs/eac.md)
before planning a boot. Check Secure Boot, TPM 2.0, IOMMU, driver compatibility
and firmware trust locally. The module does not enroll keys or install the game.

Changing the shared loader requires an EFI backup and a local recovery method.
Keep the previous generation available. Rebooting interrupts hosted services.
Use the normal entry for recovery and check the running kernel and services.
A previous generation alone cannot undo changes to EFI files or firmware keys.
