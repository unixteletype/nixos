{ pkgs, ... }:
let
  # Expose client tools without adding a database server or extra Python to PATH.
  clients = pkgs.runCommand "mac-cli-compat" {} ''
    mkdir -p "$out/bin"
    link() {
      local bin="$1"
      shift
      for name in "$@"; do
        test -x "$bin/$name"
        ln -s "$bin/$name" "$out/bin/$name"
      done
    }
    link ${pkgs.lib.getBin pkgs.postgresql_18}/bin pg_dump pg_dumpall pg_isready pg_restore psql
    link ${pkgs.lib.getBin pkgs.poppler-utils}/bin pdfinfo pdftotext
    link ${pkgs.lib.getBin pkgs.qemu}/bin qemu-img qemu-system-aarch64
    link ${pkgs.lib.getBin pkgs.gnutls}/bin gnutls-cli
    link ${pkgs.python314Packages.sphinx}/bin sphinx-build
    for name in cut date df du head ls readlink realpath sha256sum sort tail timeout; do
      ln -s "${pkgs.coreutils}/bin/$name" "$out/bin/g$name"
    done
  '';
in {
  home.packages = with pkgs; [
    clients autoconf dict discount guile jp mpv natscli par
    tesseract wakeonlan python314Packages.weasyprint yt-dlp
  ];
}
