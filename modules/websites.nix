{ sites, packages }:
{ lib, pkgs, ... }:
let
  listen = [
    {
      addr = "127.0.0.1";
      port = 8080;
    }
  ];
  service =
    name: site:
    let
      package = packages.${name};
      runner = pkgs.writeShellScript "run-${name}" ''
        set -eu
        SITE_RUNTIME_DIR=$(${pkgs.coreutils}/bin/mktemp -d "$RUNTIME_DIRECTORY/site.XXXXXXXX")
        export SITE_RUNTIME_DIR
        ${pkgs.coreutils}/bin/cp -R ${package}/lib/site/. "$SITE_RUNTIME_DIR/"
        ${pkgs.coreutils}/bin/chmod -R u+w "$SITE_RUNTIME_DIR"
        exec ${package}/bin/site
      '';
    in
    lib.nameValuePair "website-${name}" {
      description = "Next.js website for ${site.domain}";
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
        ExecStart = runner;
        Restart = "on-failure";
        RestartSec = "3s";
        MemoryMax = "${toString site.memoryMiB}M";
        CPUQuota = "${toString site.cpuPercent}%";
        CPUWeight = if site.profile == "production" then 100 else 25;
        TasksMax = 128;
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        LockPersonality = true;
        RestrictSUIDSGID = true;
        CapabilityBoundingSet = "";
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        IPAddressAllow = "localhost";
        IPAddressDeny = "any";
      };
    };
  hosts =
    name: site:
    let
      inherit (site) domain;
      log = "access_log syslog:server=unix:/dev/log,tag=web_${
        lib.replaceStrings [ "-" ] [ "_" ] name
      } website;";
    in
    {
      ${domain} = {
        inherit listen;
        locations."/" = {
          return = "301 https://www.${domain}$request_uri";
          extraConfig = log;
        };
      };
      "www.${domain}" = {
        inherit listen;
        locations."/" = {
          proxyPass = "http://127.0.0.1:${toString site.port}";
          # TLS ends at the tunnel edge. Stream React responses without buffering.
          extraConfig = ''
            ${log}
            proxy_http_version 1.1;
            proxy_set_header Connection "";
            proxy_set_header Host $host;
            proxy_set_header X-Forwarded-Host $host;
            proxy_set_header X-Forwarded-Proto https;
            proxy_set_header X-Forwarded-Port 443;
            proxy_set_header X-Forwarded-For $http_cf_connecting_ip;
            proxy_set_header Forwarded "";
            proxy_buffering off;
          '';
        };
      };
    };
in
{
  environment.etc."website-releases.json".text = builtins.toJSON (
    lib.mapAttrs (name: site: {
      inherit (site) profile;
      package = packages.${name}.outPath;
    }) sites
  );
  system.build.websiteHealth = import ./website-health.nix { inherit pkgs sites; };
  systemd.services = lib.mapAttrs' service sites;
  services.nginx = {
    enable = true;
    recommendedOptimisation = true;
    recommendedGzipSettings = true;
    # Do not log IPs, query strings, headers or URL paths.
    commonHttpConfig = ''
      log_format website '$status $request_time $body_bytes_sent';
    '';
    virtualHosts = lib.foldl' (acc: item: acc // item) {
      localhost = {
        default = true;
        inherit listen;
        locations."/".return = "404";
      };
    } (lib.mapAttrsToList hosts sites);
  };
}
