{ pkgs, ... }:

{
  home.packages = with pkgs; [
    btop fastfetch fd gh jq lynx neovim ripgrep shellcheck tmux tokei tree w3m wget
    automake cmake go graphviz imagemagick meson pandoc sbcl zig
    fzf opentofu sops age zsh uv opencode ffmpeg-full
    # Core utilities
    git
    coreutils
    groff
    texinfo

    # JavaScript
    nodejs
    pnpm
    yarn
    bun

    # Rust
    rustc
    cargo
    rustfmt
    clippy

    # Development
    gcc
    llvmPackages.clang-tools
    pkg-config
    mkcert

    # Network utilities
    awscli2
    cloudflared
    nmap
    wireguard-tools

    # Applications
    duckdb
    poppler
    tectonic
    stockfish
  ];
}
