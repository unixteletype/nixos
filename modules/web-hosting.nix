{ pkgs, inputs, ... }:
let
  listen = [{ addr = "127.0.0.1"; port = 8080; }];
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
        root = inputs.drummemory.packages.${pkgs.stdenv.hostPlatform.system}.default;
      };
      "unixteletype.xyz" = {
        inherit listen;
        locations."/".return = "301 https://www.unixteletype.xyz$request_uri";
      };
      "www.unixteletype.xyz" = {
        inherit listen;
        root = inputs.unixteletype.packages.${pkgs.stdenv.hostPlatform.system}.default;
      };
    };
  };
  environment.persistence."/persist".directories = [
    { directory = "/srv/www"; user = "unix"; group = "users"; mode = "0755"; }
    { directory = "/var/lib/cloudflared"; mode = "0700"; }
  ];
  systemd.services.cloudflared-web = {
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
}
