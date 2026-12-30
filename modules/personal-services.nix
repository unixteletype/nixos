{
  config,
  lib,
  pkgs,
  ...
}:
let
  domain = (import ../platform/registry.nix { inherit lib; }).unixteletype.domain;
  matrixHost = "matrix.${domain}";
  syncHost = "sync.${domain}";
  matrixUrl = "https://${matrixHost}";
  listen = [
    {
      addr = "127.0.0.1";
      port = 8080;
    }
  ];
  syncSecrets = "/var/lib/firefox-syncserver/secrets.env";
  syncPort = 15000;

  # cloudflared terminates the tunnel on the existing nginx loopback listener.
  # Keep credentials, room IDs and query strings out of nginx access logs.
  proxy = host: port: extra: {
    proxyPass = "http://127.0.0.1:${toString port}";
    recommendedProxySettings = false;
    extraConfig = ''
      if ($http_x_forwarded_proto != "https") { return 403; }
      if ($host != "${host}") { return 404; }
      access_log off;
      client_max_body_size 50m;
      proxy_read_timeout 90s;
      proxy_set_header Host ${host};
      proxy_set_header X-Forwarded-For $http_cf_connecting_ip;
      proxy_set_header X-Forwarded-Proto https;
      proxy_set_header X-Forwarded-Host ${host};
      proxy_set_header X-Forwarded-Port 443;
      proxy_set_header Forwarded "";
      proxy_hide_header Cache-Control;
      add_header Cache-Control "private, no-store" always;
      ${extra}
    '';
  };
in
{
  services.postgresql = {
    enable = true;
    # Both applications use peer authentication over Unix sockets.
    settings.listen_addresses = lib.mkForce "";
    initdbArgs = [
      "--locale=C"
      "--encoding=UTF8"
    ];
    ensureDatabases = [ "matrix-synapse" ];
    ensureUsers = [
      {
        name = "matrix-synapse";
        ensureDBOwnership = true;
      }
    ];
  };

  services.matrix-synapse = {
    enable = true;
    settings = {
      server_name = domain;
      public_baseurl = "${matrixUrl}/";
      report_stats = false;
      enable_registration = false;
      allow_guest_access = false;
      url_preview_enabled = false;
      trusted_key_servers = [ { server_name = "matrix.org"; } ];
      registration_shared_secret_path = "${config.services.matrix-synapse.dataDir}/registration.secret";
      database.name = "psycopg2";
      listeners = [
        {
          port = 8008;
          type = "http";
          bind_addresses = [ "127.0.0.1" ];
          tls = false;
          x_forwarded = true;
          resources = [
            {
              names = [ "client" "federation" ];
              compress = false;
            }
          ];
        }
      ];
    };
  };
  systemd.services.matrix-synapse.serviceConfig.UMask = "0077";

  services.firefox-syncserver = {
    enable = true;
    database.type = "postgresql";
    secrets = syncSecrets;
    singleNode = {
      enable = true;
      hostname = syncHost;
      url = "https://${syncHost}";
      capacity = 1;
    };
    settings = {
      host = "127.0.0.1";
      port = syncPort;
    };
  };

  # systemd reads the environment before starting the dynamic service user.
  # Keep both keys out of the store, repository and command arguments.
  systemd.services.firefox-sync-secrets = {
    description = "Initialize persistent Firefox Sync keys";
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      StateDirectory = "firefox-syncserver";
      StateDirectoryMode = "0700";
      RuntimeDirectory = "firefox-sync-entry";
      RuntimeDirectoryMode = "0711";
      UMask = "0077";
    };
    path = [ pkgs.openssl ];
    script = ''
      set -euo pipefail
      file=${syncSecrets}
      if [[ ! -e "$file" ]]; then
        tmp=$(mktemp "$STATE_DIRECTORY/.keys.XXXXXXXX")
        trap 'rm -f "$tmp"' EXIT
        {
          printf 'SYNC_MASTER_SECRET='
          openssl rand -hex 32
          printf 'SYNC_TOKENSERVER__FXA_METRICS_HASH_SECRET='
          openssl rand -hex 32
        } > "$tmp"
        chmod 0400 "$tmp"
        mv -T "$tmp" "$file"
      fi
      grep -Eq '^SYNC_MASTER_SECRET=[[:xdigit:]]{64}$' "$file"
      grep -Eq '^SYNC_TOKENSERVER__FXA_METRICS_HASH_SECRET=[[:xdigit:]]{64}$' "$file"

      # Keep the one account slot private. nginx can check the marker without
      # reading either the service secrets or the directory listing.
      uri="$STATE_DIRECTORY/token-uri"
      if [[ ! -e "$uri" ]]; then
        tmp=$(mktemp "$STATE_DIRECTORY/.uri.XXXXXXXX")
        trap 'rm -f "$tmp"' EXIT
        key=$(openssl rand -hex 24)
        printf 'https://${syncHost}/%s/1.0/sync/1.5' "$key" > "$tmp"
        chmod 0400 "$tmp"
        mv -T "$tmp" "$uri"
      fi
      key=$(cut -d/ -f4 "$uri")
      [[ "$key" =~ ^[0-9a-f]{48}$ && "$(cat "$uri")" == "https://${syncHost}/$key/1.0/sync/1.5" ]]
      : > "$RUNTIME_DIRECTORY/$key"
    '';
  };
  systemd.services.firefox-syncserver = {
    requires = [ "firefox-sync-secrets.service" ];
    after = [ "firefox-sync-secrets.service" ];
  };

  services.nginx.virtualHosts = {
    ${domain}.locations = {
      "= /.well-known/matrix/server".extraConfig = ''
        default_type application/json;
        return 200 '${builtins.toJSON { "m.server" = "${matrixHost}:443"; }}';
      '';
      "= /.well-known/matrix/client".extraConfig = ''
        default_type application/json;
        add_header Access-Control-Allow-Origin *;
        return 200 '${builtins.toJSON { "m.homeserver".base_url = matrixUrl; }}';
      '';
    };
    ${matrixHost} = {
      inherit listen;
      locations = {
        "/".return = "404";
        "~ ^/_matrix/(client|media|federation|key)/" = proxy matrixHost 8008 "";
        "/_synapse/client/" = proxy matrixHost 8008 "";
      };
    };
    ${syncHost} = {
      inherit listen;
      extraConfig = "access_log off;";
      locations = {
        "/".return = "404";
        "~ ^/(?<sync_key>[0-9a-f]+)/1[.]0/sync/1[.]5$" = proxy syncHost syncPort ''
          if (!-f /run/firefox-sync-entry/$sync_key) { return 404; }
          rewrite ^ /1.0/sync/1.5 break;
        '';
        "/1.5/" = proxy syncHost syncPort "";
      };
    };
  };
}
