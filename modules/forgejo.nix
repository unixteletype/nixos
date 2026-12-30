{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.engineering.forgejo;
  url = "http://127.0.0.1:3010/";
in
{
  options.engineering.forgejo = {
    enable = lib.mkEnableOption "private Forgejo on the Victus";
    runnerUUID = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.strMatching "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}"
      );
      default = null;
      description = "UUID of a runner scoped to the trusted infrastructure repository.";
    };
  };
  config = lib.mkIf cfg.enable {
    services.forgejo = {
      enable = true;
      settings = {
        server = {
          HTTP_ADDR = "127.0.0.1";
          HTTP_PORT = 3010;
          ROOT_URL = url;
          DISABLE_SSH = true;
        };
        service = {
          DISABLE_REGISTRATION = true;
          REQUIRE_SIGNIN_VIEW = true;
        };
        actions.ENABLED = true;
      };
    };
    services.forgejo-runner.instances.victus = lib.mkIf (cfg.runnerUUID != null) {
      enable = true;
      settings = {
        runner = {
          capacity = 1;
          labels = [ "victus-trusted:host" ];
        };
        server.connections.local = {
          inherit url;
          uuid = cfg.runnerUUID;
        };
      };
      secrets.server.connections.local.token_url = "/persist/private/engineering/forgejo-runner";
      hostPackages = with pkgs; [
        bash
        coreutils
        curl
        jq
      ];
    };
    systemd.services.forgejo-runner-victus = lib.mkIf (cfg.runnerUUID != null) {
      after = [
        "forgejo.service"
        "network-online.target"
      ];
      serviceConfig = {
        MemoryMax = "1G";
        CPUQuota = "100%";
        TasksMax = 128;
        NoNewPrivileges = true;
        ProtectHome = true;
        ProtectSystem = "strict";
        IPAddressDeny = "any";
        IPAddressAllow = "localhost";
      };
    };
  };
}
