{ pkgs, ... }: {
  imports = [ ./packages.nix ];
  home.username = "unix";
  home.packages = [
    (pkgs.writeShellScriptBin "rebuild" ''
      exec "$HOME/nixos/scripts/host" "$@"
    '')
  ];
}
