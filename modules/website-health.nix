{ pkgs, sites }:
pkgs.writeShellApplication {
  name = "website-health";
  runtimeInputs = [
    pkgs.systemd
    pkgs.curl
    pkgs.jq
  ];
  text = ''
    probe() {
      local name=$1 host=$2 endpoint=$3
      systemctl is-active --quiet "website-$name"
      curl -fsS --max-time 4 -H "Host: www.$host" "http://127.0.0.1:8080$endpoint" |
        jq -e --arg domain "$host" '.status == "ok" and .site == $domain' >/dev/null
      curl -fsS --max-time 4 -H "Host: www.$host" http://127.0.0.1:8080/ >/dev/null
    }
    ${pkgs.lib.concatStringsSep "\n" (
      pkgs.lib.mapAttrsToList (name: site: "probe ${name} ${site.domain} ${site.healthPath}") sites
    )}
  '';
}
