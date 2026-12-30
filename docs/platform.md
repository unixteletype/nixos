# Architecture decision — independent website builds

```mermaid
flowchart TD
    Source[Locked source-only Nix feature] --> U[unixteletype]
    Source --> D[drummemory]
    U --> Tests[Packages and checks]
    D --> Tests
    Tests --> Native[Native Linux CI]
    Tests --> Pilot[Hydra pilot]
    Pilot --> Mac[Optional Darwin builder]
    Forgejo[Private Forgejo monitor] --> Pilot
    Native --> Review[One verified pin per release]
    Review --> VM[NixOS staging VM]
    VM --> Host[Health-gated NixOS trial]
    Host --> Sites[Isolated services]
    Edge[Cloudflare edge] --> Tunnel[Outbound tunnel]
    Tunnel --> Nginx[Loopback Nginx]
    Nginx --> Sites
```

Keep three repositories. A non-flake checkpoint supplies shared code without
evaluating hosts or following application inputs. Preserve that commit in
history. Updating it is a consumer decision. The host loads both application
flakes with their own locks. Matching store paths show derivation identity.
Use forced rebuilds and NAR hashes for content comparisons.

[Website composition](../parts/websites.nix) exports a class-checked NixOS
module, per-system packages and checks. [Hydra](../parts/hydra.nix) reuses
those checks. Explicit imports keep the small feature list visible.
Existing host, Home Manager and hardware modules migrate independently.
See the [dendritic pattern](https://github.com/mightyiam/dendritic),
[flake-parts modules](https://flake.parts/options/flake-parts-modules),
[NixOS manual](https://nixos.org/manual/nixos/stable/),
[Nixpkgs manual](https://nixos.org/manual/nixpkgs/stable/) and
[VM tests](https://nix.dev/tutorials/nixos/integration-testing-using-virtual-machines.html).

Next.js embeds temporary paths and random material during assembly.
The [standalone adapter](../platform/next/standalone.mts) replaces them
during packaging and initializes private runtime copies. A restart
invalidates preview sessions. Recheck the manifest format on each upgrade.
Server Actions require a separate key-management design before enabling them.

Nginx retains apex redirects and Matrix discovery. Preserve Next's immutable
asset headers and no-store health responses. Stream through the existing
proxy. Each service uses a dynamic account, bounded CPU, memory and tasks,
and loopback-only networking. Review outbound access before adding an API.
The shared physical machine remains a common failure domain.
