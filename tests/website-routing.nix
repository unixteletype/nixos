{
  pkgs,
  vhosts,
  website,
  site,
}:
let
  inherit (site) domain healthPath;
  apex = vhosts.${domain};
  www = vhosts."www.${domain}";
  port = toString site.port;
  matrix = apex.locations ? "= /.well-known/matrix/server";
  discovery = path: apex.locations."= ${path}".extraConfig;
  config = pkgs.writeText "website-routing-nginx.conf" ''
    daemon off;
    master_process off;
    error_log stderr;
    pid nginx.pid;
    events {}
    http {
      access_log off;
      client_body_temp_path client-body;
      proxy_temp_path proxy;
      fastcgi_temp_path fastcgi;
      uwsgi_temp_path uwsgi;
      scgi_temp_path scgi;
      server {
        listen unix:@socket@;
        server_name ${domain};
        location / { return ${apex.locations."/".return}; }
        ${pkgs.lib.optionalString matrix ''
          location = /.well-known/matrix/server {
            ${discovery "/.well-known/matrix/server"}
          }
          location = /.well-known/matrix/client {
            ${discovery "/.well-known/matrix/client"}
          }
        ''}
      }
      server {
        listen unix:@socket@;
        server_name www.${domain};
        location / {
          proxy_pass ${www.locations."/".proxyPass};
          proxy_set_header Host $host;
        }
      }
    }
  '';
in
assert apex.serverAliases == [ ];
assert www.locations."/".proxyPass == "http://127.0.0.1:${port}";
assert apex.locations."/".return == "301 https://www.${domain}$request_uri";
pkgs.runCommand "${domain}-website-routing"
  {
    nativeBuildInputs = [
      pkgs.nginx
      pkgs.curl
      pkgs.jq
    ];
  }
  ''
    mkdir site
    cp -R ${website}/lib/site/. site/
    chmod -R u+w site
    HOSTNAME=127.0.0.1 PORT=${port} SITE_RUNTIME_DIR="$PWD/site" ${website}/bin/site >next.log 2>&1 &
    app=$!
    trap 'kill "$app" 2>/dev/null || true' EXIT
    for i in $(seq 1 80); do
      curl -fsS "http://127.0.0.1:${port}${healthPath}" >/dev/null 2>&1 && break
      kill -0 "$app" || { cat next.log; exit 1; }
      sleep 0.25
    done
    substitute ${config} nginx.conf --replace-fail @socket@ "$PWD/web.sock"
    nginx -e stderr -p "$PWD" -c "$PWD/nginx.conf" -t
    nginx -e stderr -p "$PWD" -c "$PWD/nginx.conf" &
    pid=$!
    trap 'kill "$pid" "$app" 2>/dev/null || true' EXIT
    for i in $(seq 1 50); do
      test -S web.sock && break
      sleep 0.1
    done
    test -S web.sock
    request() { curl -fsS --unix-socket "$PWD/web.sock" "$@"; }
    test "$(request -o /dev/null -w '%{http_code} %{redirect_url}' 'http://${domain}/a%20b?x=1')" = '301 https://www.${domain}/a%20b?x=1'
    ${pkgs.lib.optionalString matrix ''
      request http://${domain}/.well-known/matrix/server | jq -e '."m.server" == "matrix.${domain}:443"'
      request http://${domain}/.well-known/matrix/client | jq -e '."m.homeserver".base_url == "https://matrix.${domain}"'
    ''}
    request http://www.${domain}${healthPath} | jq -e '.status == "ok" and .site == "${domain}"'
    request http://www.${domain}/ >index.html
    grep -Eq 'rel="canonical" href="https://www\.${domain}/?"' index.html
    request http://www.${domain}/sitemap.xml | cmp - ${website}/lib/site/public/sitemap.xml
    request http://www.${domain}/robots.txt | cmp - ${website}/lib/site/public/robots.txt
    touch "$out"
  ''
