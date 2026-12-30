{ sites }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.engineering.hydra;
  hydra = config.services.hydra;
  base = "http://127.0.0.1:${toString hydra.port}";
  secret = name: "${cfg.credentialDirectory}/hydra-${name}";
  credential = service: name: "/run/credentials/${service}.service/${name}";
  jobsets = lib.mapAttrs (name: flake: {
    inherit flake;
    type = 1;
    enabled = 1;
    visible = 1;
    checkinterval = 300;
    keepnr = 5;
    schedulingshares = if (sites.${name}.profile or "") == "production" then 2 else 1;
  }) cfg.sources;
  spec = pkgs.writeText "hydra-projects.json" (builtins.toJSON jobsets);
in
{
  options.engineering.hydra = {
    enable = lib.mkEnableOption "the loopback Hydra pilot";
    credentialDirectory = lib.mkOption {
      type = lib.types.str;
      default = "/run/secrets";
      description = "Root-only runtime credentials loaded by systemd.";
    };
    sources = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = lib.genAttrs ([ "nixos" ] ++ builtins.attrNames sites) (
        name: "github:unixteletype/${name}/main"
      );
      description = "Owner-reviewed main branches. Never add pull request refs.";
    };
    githubStatus = lib.mkEnableOption "separate Hydra commit statuses";
  };
  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.all (
          name:
          cfg.sources.${name} == "github:unixteletype/${name}/main"
          || lib.hasPrefix "path:/nix/store/" cfg.sources.${name}
        ) (builtins.attrNames cfg.sources);
        message = "Only trusted main or immutable local fixtures are allowed";
      }
    ];
    services.hydra = {
      enable = true;
      listenHost = "127.0.0.1";
      port = 3005;
      hydraURL = base;
      notificationSender = "hydra@localhost";
      useSubstitutes = true;
      queueRunner = {
        rest.port = 3006;
        settings = {
          machineFreeFn = "DynamicWithMaxJobLimit";
          tokenPaths = [ (credential "hydra-queue-runner" "builder") ];
        };
      };
      extraConfig = ''
        binary_cache_secret_key_file = ${credential "hydra-server" "signing"}
      '';
    };
    services.hydra-builder = {
      enable = true;
      queueRunnerAddr = "http://[::1]:${toString hydra.queueRunner.grpc.port}";
      authorizationFile = credential "hydra-builder" "builder";
      settings = {
        maxJobs = 1;
        buildCores = 2;
      };
    };
    services.postgresql.settings.listen_addresses = lib.mkDefault "";
    systemd.slices.system-hydra.sliceConfig = {
      CPUWeight = 25;
      MemoryHigh = "3G";
      TasksMax = 1024;
    };
    systemd.services = {
      hydra-server.serviceConfig.LoadCredential = [ "signing:${secret "signing"}" ];
      hydra-queue-runner.serviceConfig.LoadCredential = [ "builder:${secret "builder"}" ];
      hydra-builder = {
        after = [ "hydra-queue-runner.service" ];
        serviceConfig.LoadCredential = [ "builder:${secret "builder"}" ];
      };
      # Only the notifier can read the status-only GitHub credential.
      hydra-notify = lib.mkIf cfg.githubStatus {
        serviceConfig.LoadCredential = [ "authorization:${secret "github"}" ];
        environment.HYDRA_CONFIG = lib.mkForce "/run/hydra-status/hydra.conf";
        serviceConfig.RuntimeDirectory = "hydra-status";
        preStart = ''
          umask 077
          token=$(<"$CREDENTIALS_DIRECTORY/authorization")
          [[ "$token" =~ ^[a-zA-Z0-9_]+$ ]] || exit 1
          {
            ${pkgs.coreutils}/bin/cat /var/lib/hydra/hydra.conf
            echo '<githubstatus>'
            echo 'jobs = .*'
            echo 'excludeBuildFromContext = 1'
            printf 'authorization = Bearer %s\n' "$token"
            echo '</githubstatus>'
          } > "$HYDRA_CONFIG"
        '';
      };
      hydra-projects = {
        description = "Configure trusted Hydra main jobsets";
        wantedBy = [ "multi-user.target" ];
        after = [ "hydra-server.service" ];
        requires = [ "hydra-server.service" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          DynamicUser = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          PrivateTmp = true;
          IPAddressAllow = "localhost";
          IPAddressDeny = "any";
          LoadCredential = [ "password:${secret "password"}" ];
          Restart = "on-failure";
          RestartSec = "20s";
        };
        script = ''
          ${lib.getExe pkgs.curl} -fsS --retry 20 --retry-connrefused --retry-delay 2 ${base}/nix-cache-info >/dev/null
          exec ${lib.getExe pkgs.python3} ${../automation/hydra-projects.py} ${base} ${spec}
        '';
      };
    };
  };
}
