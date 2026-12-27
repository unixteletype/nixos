{ pkgs, config, ... }:
let
  activate = pkgs.writeShellScript "trial-system" (builtins.readFile ./activate);
  probe = pkgs.writeShellScript "host-health" ''
    set -euo pipefail
    for service in sshd nginx postgresql matrix-synapse firefox-syncserver crab-hole cloudflared-web; do
      systemctl is-active --quiet "$service" || { echo "Unhealthy $service"; exit 1; }
    done
    curl --max-time 4 -fsS http://127.0.0.1:8008/health | grep -qx OK
    curl --max-time 4 -fsS http://127.0.0.1:15000/__heartbeat__ |
      jq -e '.status == "Ok" and .database == "Ok"' >/dev/null
    for pair in unixteletype:unixteletype.xyz drummemory:drummemory.com; do
      name="''${pair%%:*}"; domain="''${pair#*:}"
      systemctl is-active --quiet "website-$name"
      curl --max-time 4 -fsS -H "Host: www.$domain" http://127.0.0.1:8080/api/health |
        jq -e --arg domain "$domain" '.status == "ok" and .site == $domain' >/dev/null
      curl --max-time 4 -fsS -H "Host: www.$domain" http://127.0.0.1:8080/ >/dev/null
    done
  '';
  tools = with pkgs; [ bash coreutils systemd gnugrep util-linux git curl jq config.nix.package ];
  runner = pkgs.writeShellScriptBin "deliver-nixos" ''
    export PATH=${pkgs.lib.makeBinPath tools}:/run/current-system/sw/bin
    exec ${pkgs.python3}/bin/python3 ${./deliver.py} ${activate} ${probe}
  '';
in {
  system.build.delivery = runner;
  systemd.services.nixos-delivery = {
    description = "Trial the verified NixOS main build";
    after = [ "network-online.target" ];
    restartIfChanged = false;
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${runner}/bin/deliver-nixos";
      TimeoutStartSec = "25min";
      UMask = "0077";
    };
  };
  systemd.timers.nixos-delivery = {
    wantedBy = [ "timers.target" ];
    timerConfig = { OnBootSec = "5min"; OnUnitInactiveSec = "5min"; };
  };
}
