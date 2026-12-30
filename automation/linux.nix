{ pkgs, ... }:
let
  jobs = import ./jobs.nix { inherit pkgs; };
  fiveMinuteTimer = {
    wantedBy = [ "timers.target" ];
    timerConfig = { OnStartupSec = "1min"; OnUnitInactiveSec = "5min"; };
  };
in {
  systemd.user.services.native-ci = {
    unitConfig.ConditionUser = "unix";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = toString jobs.nativeCI;
      TimeoutStartSec = "infinity";
      Nice = 10;
    };
  };
  systemd.user.timers.native-ci = fiveMinuteTimer;
  systemd.user.services.website-promote = {
    unitConfig = {
      ConditionUser = "unix";
      ConditionPathExists = "%h/.local/state/website-promotion/enabled";
    };
    serviceConfig = {
      Type = "oneshot";
      ExecStart = toString jobs.websitePromote;
      TimeoutStartSec = "2h";
      Nice = 10;
    };
  };
  systemd.user.timers.website-promote = fiveMinuteTimer;
  systemd.user.services.nixos-sync = {
    unitConfig.ConditionUser = "unix";
    serviceConfig = { Type = "oneshot"; ExecStart = "${jobs.maintain} sync"; };
  };
  systemd.user.timers.nixos-sync = fiveMinuteTimer;
  # Check stable releases without modifying the checkout or activating a build.
  systemd.user.services.nixos-upstream = {
    unitConfig.ConditionUser = "unix";
    serviceConfig = {
      Type = "oneshot";
      WorkingDirectory = "/home/unix/nixos";
      ExecStart = "${pkgs.python3}/bin/python3 ${../scripts/upstream.py} --check";
    };
  };
  systemd.user.timers.nixos-upstream = {
    wantedBy = [ "timers.target" ];
    timerConfig = { OnCalendar = "daily"; Persistent = true; RandomizedDelaySec = "15min"; };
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
