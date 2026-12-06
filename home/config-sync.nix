{ pkgs, lib, ... }:
let
  scannerConfig = pkgs.writeText "nixos-config-gitleaks.toml" ''
    [extend]
    useDefault = true
  '';
in {
  # Publication and activation remain separate: this timer never runs nh switch.
  systemd.user.services.nixos-config-sync = {
    Unit.Description = "Validate and publish saved NixOS configuration";
    Service = {
      Type = "oneshot";
      ExecStart = "${pkgs.python3}/bin/python3 ${../scripts/auto-sync.py}";
      Environment = [
        "PATH=${lib.makeBinPath [ pkgs.git pkgs.nix pkgs.openssh pkgs.coreutils ]}"
        "NIXOS_CONFIG_REPO=/home/unix/nixos"
        "NIXOS_CONFIG_REMOTE=git@github.com:unixteletype/nixos.git"
        "NIXOS_SYNC_PYTHON=${pkgs.python3}/bin/python3"
        "NIXOS_SYNC_GUARD=${../scripts/check-public.py}"
        "NIXOS_SYNC_GITLEAKS=${pkgs.gitleaks}/bin/gitleaks"
        "NIXOS_SYNC_GITLEAKS_CONFIG=${scannerConfig}"
      ];
      UMask = "0077";
      Nice = 10;
      IOSchedulingClass = "idle";
      NoNewPrivileges = true;
      TimeoutStartSec = "infinity";
    };
  };
  systemd.user.timers.nixos-config-sync = {
    Unit.Description = "Check NixOS configuration for saved edits";
    Timer = {
      OnBootSec = "30s";
      OnUnitInactiveSec = "30s";
      AccuracySec = "5s";
      Unit = "nixos-config-sync.service";
    };
    Install.WantedBy = [ "timers.target" ];
  };
}
