{ pkgs, ... }: {
  imports = [ ./packages.nix ./zsh.nix ];
  home.username = "unix";
  home.packages = [
    (pkgs.writeShellScriptBin "rebuild" ''
      exec "$HOME/nixos/scripts/host" "$@"
    '')
  ];
}
