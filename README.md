# NixOS and macOS

Check and build the current host from this checkout. Neither command activates it.

```sh
./scripts/host check
./scripts/host build
```

| I want to… | Open |
| --- | --- |
| Develop or recover a site | [Websites](docs/websites.md) |
| Understand the shared build | [Architecture](docs/platform.md) |
| Run the Hydra pilot | [Hydra](docs/hydra.md) |
| Update or roll back a host | [Maintenance](MAINTENANCE.md) |
| Use Matrix, Firefox Sync or DNS filtering | [Services](SERVICES.md) |
| Check a build or register an app | [Native CI](docs/native-ci.md) |
| Change the configuration | [Git workflow](CONTRIBUTING.md) |
| Check what can go public | [Security](SECURITY.md) |

The Victus uses [NixOS](parts/nixos.nix). The Mac uses [nix-darwin](parts/darwin.nix). Both use [Home Manager](home/).

Hardware IDs, users and networks are machine-specific. Review them before adapting this flake.
