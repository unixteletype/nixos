{ pkgs, ... }: {
  environment.persistence."/persist".directories = [
    {
      directory = "/srv/www";
      user = "unix";
      group = "users";
      mode = "0755";
    }
    {
      directory = "/var/lib/cloudflared";
      mode = "0700";
    }
  ];
  systemd.services.cloudflared-web = {
    description = "Cloudflare Tunnel for NixOS websites";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [
      "network-online.target"
      "nginx.service"
    ];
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
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_INET6"
        "AF_UNIX"
      ];
    };
  };
}
