{ pkgs, inputs, lib, ... }:
let
  listen = [{ addr = "127.0.0.1"; port = 8080; }];
  sites = {
    unixteletype = { port = 3100; domain = "unixteletype.xyz"; };
    drummemory = { port = 3101; domain = "drummemory.com"; };
  };
  website = name: inputs.${name}.packages.${pkgs.stdenv.hostPlatform.system}.default;
  service = name: site: {
    description = "Next.js website: ${site.domain}";
    wantedBy = [ "multi-user.target" ];
    before = [ "nginx.service" ];
    environment = {
      PORT = toString site.port;
      HOSTNAME = "127.0.0.1";
      NEXT_TELEMETRY_DISABLED = "1";
    };
    serviceConfig = {
      Type = "simple";
      DynamicUser = true;
      RuntimeDirectory = "website-${name}";
      RuntimeDirectoryMode = "0700";
      UMask = "0077";
      ExecStart = toString (pkgs.writeShellScript "run-${name}" ''
        set -eu
        export SITE_RUNTIME_DIR="$(${pkgs.coreutils}/bin/mktemp -d "$RUNTIME_DIRECTORY/site.XXXXXXXX")"
        ${pkgs.coreutils}/bin/cp -R ${website name}/lib/site/. "$SITE_RUNTIME_DIR/"
        ${pkgs.coreutils}/bin/chmod -R u+w "$SITE_RUNTIME_DIR"
        exec ${website name}/bin/site
      '');
      Restart = "on-failure";
      RestartSec = "3s";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      PrivateDevices = true;
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" ];
    };
  };
in
{
  # Web traffic enters through the outbound tunnel only.
  services.nginx = {
    enable = true;
    recommendedOptimisation = true;
    recommendedGzipSettings = true;
    virtualHosts = {
      "localhost" = {
        default = true;
        inherit listen;
        locations."/".return = "404";
      };
      "drummemory.com" = {
        inherit listen;
        locations."/".return = "301 https://www.drummemory.com$request_uri";
      };
      "www.drummemory.com" = {
        inherit listen;
        locations."/" = {
          proxyPass = "http://127.0.0.1:3101";
          recommendedProxySettings = true;
        };
      };
      "unixteletype.xyz" = {
        inherit listen;
        locations."/".return = "301 https://www.unixteletype.xyz$request_uri";
      };
      "www.unixteletype.xyz" = {
        inherit listen;
        locations."/" = {
          proxyPass = "http://127.0.0.1:3100";
          recommendedProxySettings = true;
        };
      };
    };
  };
  environment.persistence."/persist".directories = [
    { directory = "/srv/www"; user = "unix"; group = "users"; mode = "0755"; }
    { directory = "/var/lib/cloudflared"; mode = "0700"; }
  ];
  systemd.services = (lib.mapAttrs' (name: site:
    lib.nameValuePair "website-${name}" (service name site)) sites) // {
    cloudflared-web = {
    description = "Cloudflare Tunnel for NixOS websites";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" "nginx.service" ];
    serviceConfig = {
      ExecStart = "${pkgs.cloudflared}/bin/cloudflared tunnel --no-autoupdate run --token-file %d/tunnel-token";
      LoadCredential = "tunnel-token:/var/lib/cloudflared/tunnel-token";
      Restart = "always";
      RestartSec = "5s";
      DynamicUser = true;
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" ];
    };
    };
  };
}
