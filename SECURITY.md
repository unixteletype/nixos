# Security notes

The public repository is also the running host's configuration source. Review credentials, Git history and all saved edits with that audience in mind. Automatic publication is explicitly enabled, subject to scans and a successful snapshot build.

## Secret boundaries

- `secrets/hotspot.env.enc` contains SOPS ciphertext. Age private keys and decrypted environment files remain outside the repository.
- Cloudflare Tunnel reads a root-owned runtime credential through systemd LoadCredential. Never commit the token.
- The GitHub deploy key remains in the user's `.ssh` directory. It is restricted to this repository, but anyone who obtains the private key can modify that repository. Revoke the deploy key if the machine or key is compromised.
- Public SSH keys, UUIDs, domains and commit name/email are published identifiers, not private authentication credentials.
- `.gitignore` does not protect an already-tracked file. Scans examine the proposed snapshot and reachable history; they are not a complete data-loss-prevention system.

## Host controls

SSH requires keys and disallows root, password and keyboard-interactive login. The firewall drops unsolicited traffic except SSH and the configured hotspot DNS/DHCP interface exceptions. nginx listens on loopback; published website requests arrive through the outbound Cloudflare Tunnel. Credentials and selected system identity state persist outside the ephemeral root with restricted permissions.

Console autologin is an intentional workstation convenience. Full-disk encryption protects powered-off storage; it does not protect an unlocked desktop from someone at the console. Automatic publication never automatically activates or reboots the host.

A successful Nix build or source audit does not establish that dependencies, firmware, the router, browser extensions or the machine are free of vulnerabilities or compromise. Review pinned input updates and verify graphics/audio after kernel changes.
