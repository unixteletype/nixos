# Shared shell

Home Manager supplies zsh on both systems. NixOS keeps its existing Bash login
shell and SSH behavior. Interactive Bash on NixOS prioritizes system wrappers and
the user profile. On macOS, local applications and Homebrew remain fallbacks.
No package manager or application is uninstalled. Use a project shell or virtual
environment for dependencies. The default pip belongs to the profile interpreter.

Run `./tests/shared-shell` on both hosts to check a candidate without activation.
The test substitutes a temporary profile location and uses synthetic commands.

## First Mac activation

Keep a terminal open for recovery. Review existing .zshrc, .zprofile and .zshenv
before activating. Home Manager will refuse conflicting regular files. Back up
those files outside the repository with user-only permissions. Move private
exports into ~/.config/zsh/private.env with mode 600. Never copy their values
into a Nix expression. Move the original startup files aside only when ready
to activate the verified generation. Follow MAINTENANCE.md for approval.

In a fresh terminal check `whence -a python3 pip3 uv opencode codex ffmpeg`,
`python3 -m pip --version` and `nix develop .#python -c python --version`
from ~/nixos. The system Codex pin takes precedence over local wrappers.

For rollback, restore the previous system generation first. After Home Manager
has relinquished the startup paths, restore the backed-up files to their
original locations. Keep the private backup until a fresh login is verified.
