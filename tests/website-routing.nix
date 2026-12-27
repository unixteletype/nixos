{ pkgs, vhosts, website, domain ? "unixteletype.xyz" }:
let
  apex = vhosts.${domain};
  www = vhosts."www.${domain}";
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
        ${pkgs.lib.optionalString (domain == "unixteletype.xyz") ''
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
        root ${www.root};
        location / { index index.html; }
      }
    }
  '';
in
assert apex.serverAliases == [];
assert toString www.root == toString website;
assert apex.locations."/".return == "301 https://www.${domain}$request_uri";
pkgs.runCommand "${domain}-website-routing" { nativeBuildInputs = [ pkgs.nginx pkgs.curl pkgs.jq ]; } ''
  substitute ${config} nginx.conf --replace-fail @socket@ "$PWD/web.sock"
  nginx -e stderr -p "$PWD" -c "$PWD/nginx.conf" -t
  nginx -e stderr -p "$PWD" -c "$PWD/nginx.conf" &
  pid=$!
  trap 'kill "$pid" 2>/dev/null || true' EXIT
  for i in $(seq 1 50); do
    test -S web.sock && break
    sleep 0.1
  done
  test -S web.sock
  request() { curl -fsS --unix-socket "$PWD/web.sock" "$@"; }
  test "$(request -o /dev/null -w '%{http_code} %{redirect_url}' 'http://${domain}/a%20b?x=1')" = '301 https://www.${domain}/a%20b?x=1'
  ${pkgs.lib.optionalString (domain == "unixteletype.xyz") ''
  request http://unixteletype.xyz/.well-known/matrix/server | jq -e '."m.server" == "matrix.unixteletype.xyz:443"'
  request http://unixteletype.xyz/.well-known/matrix/client | jq -e '."m.homeserver".base_url == "https://matrix.unixteletype.xyz"'
  ''}
  request http://www.${domain}/ | cmp - ${website}/index.html
  request http://www.${domain}/sitemap.xml | cmp - ${website}/sitemap.xml
  request http://www.${domain}/robots.txt | cmp - ${website}/robots.txt
  touch "$out"
''
