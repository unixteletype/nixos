{ pkgs, ... }:
let
  bins = pkgs.lib.makeBinPath [ pkgs.git pkgs.coreutils pkgs.bash pkgs.openssh ];
in {
  nativeCI = pkgs.writeShellScript "native-ci" ''
    export PATH="${bins}:${pkgs.gh}/bin:/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin:/usr/bin:/bin"
    [ "$(id -un)" = unix ] || exit 0
    export WEBSITE_REGISTRY=${../platform/sites.json}
    exec ${pkgs.python3}/bin/python3 ${./native-ci.py}
  '';
  websitePromote = pkgs.writeShellScript "website-promote" ''
    export PATH="${bins}:${pkgs.gh}/bin:/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin:/usr/bin:/bin"
    [ "$(id -un)" = unix ] || exit 0
    export WEBSITE_REGISTRY=${../platform/sites.json}
    exec ${pkgs.python3}/bin/python3 ${./website_promote.py}
  '';
  maintain = pkgs.writeShellScript "maintain" ''
    export PATH="${bins}:/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin:/usr/bin:/bin"
    export VERIFY_SYNC=${../scripts/ci.py}
    export PATH="${pkgs.python3}/bin:${pkgs.gh}/bin:$PATH"
    exec ${pkgs.bash}/bin/bash ${./maintain} "$@"
  '';
  cleanup = pkgs.writeShellScript "cleanup" ''
    set -eu
    export PATH="/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin:${bins}:/usr/bin:/bin:/usr/sbin:/sbin"
    test ! -e /etc/nixos-maintenance-paused || exit 0
    args=(--keep 5 --keep-since 30d --no-gcroots)
    if [ -f /etc/nixos-maintenance-gc-enabled ]; then
      exec ${pkgs.nh}/bin/nh clean all "''${args[@]}" --optimise
    else
      exec ${pkgs.nh}/bin/nh clean all "''${args[@]}" --dry
    fi
  '';
}
