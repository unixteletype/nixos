{ pkgs, vhosts, website }:
let
  apex = vhosts."unixteletype.xyz";
  www = vhosts."www.unixteletype.xyz";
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
        server_name unixteletype.xyz;
        location / { return ${apex.locations."/".return}; }
        location = /.well-known/matrix/server {
          ${discovery "/.well-known/matrix/server"}
        }
        location = /.well-known/matrix/client {
          ${discovery "/.well-known/matrix/client"}
        }
      }
      server {
        listen unix:@socket@;
        server_name www.unixteletype.xyz;
        root ${www.root};
        location / { index index.html; }
      }
    }
  '';
in
assert apex.serverAliases == [];
assert toString www.root == toString website;
assert apex.locations."/".return == "301 https://www.unixteletype.xyz$request_uri";
pkgs.runCommand "unixteletype-website-routing" { nativeBuildInputs = [ pkgs.nginx pkgs.curl pkgs.jq ]; } ''
  substitute ${config} nginx.conf --replace-fail @socket@ "$PWD/web.sock"
  nginx -p "$PWD" -c "$PWD/nginx.conf" -t
  nginx -p "$PWD" -c "$PWD/nginx.conf" &
  pid=$!
  trap 'kill "$pid" 2>/dev/null || true' EXIT
  for i in $(seq 1 50); do
    test -S web.sock && break
    sleep 0.1
  done
  test -S web.sock
  request() { curl -fsS --unix-socket "$PWD/web.sock" "$@"; }
  test "$(request -o /dev/null -w '%{http_code} %{redirect_url}' 'http://unixteletype.xyz/a%20b?x=1')" = '301 https://www.unixteletype.xyz/a%20b?x=1'
  request http://unixteletype.xyz/.well-known/matrix/server | jq -e '."m.server" == "matrix.unixteletype.xyz:443"'
  request http://unixteletype.xyz/.well-known/matrix/client | jq -e '."m.homeserver".base_url == "https://matrix.unixteletype.xyz"'
  request http://www.unixteletype.xyz/ | cmp - ${website}/index.html
  request http://www.unixteletype.xyz/sitemap.xml | cmp - ${website}/sitemap.xml
  request http://www.unixteletype.xyz/robots.txt | cmp - ${website}/robots.txt
  touch "$out"
''
