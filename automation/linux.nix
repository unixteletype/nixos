{ pkgs, ... }:
let jobs = import ./jobs.nix { inherit pkgs; };
in {
  systemd.user.services.nixos-sync = {
    unitConfig.ConditionUser = "unix";
    serviceConfig = { Type = "oneshot"; ExecStart = "${jobs.maintain} sync"; };
  };
  systemd.user.timers.nixos-sync = {
    wantedBy = [ "timers.target" ];
    timerConfig = { OnStartupSec = "1min"; OnUnitInactiveSec = "5min"; };
  };
  systemd.services.nixos-clean.serviceConfig = {
    Type = "oneshot";
    ExecStart = toString jobs.cleanup;
  };
  systemd.timers.nixos-clean = {
    wantedBy = [ "timers.target" ];
    timerConfig = { OnCalendar = "Wed *-*-* 11:32:00"; Persistent = true; };
  };
}
