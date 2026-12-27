{ pkgs, ... }:
let
  jobs = import ./jobs.nix { inherit pkgs; };
  agent = action: schedule: {
    serviceConfig = schedule // {
      ProgramArguments = [ (toString jobs.maintain) action ];
    };
  };
in {
  launchd.user.agents = {
    native-ci.serviceConfig = {
      ProgramArguments = [ (toString jobs.nativeCI) ];
      StartInterval = 300;
      RunAtLoad = true;
      ProcessType = "Background";
    };
    website-promote.serviceConfig = {
      ProgramArguments = [ (toString jobs.websitePromote) ];
      StartInterval = 300;
      RunAtLoad = true;
      ProcessType = "Background";
    };
    nixos-sync = agent "sync" { StartInterval = 300; };
    nixos-check = agent "daily" { StartCalendarInterval = { Hour = 12; Minute = 12; }; };
    nixos-update = agent "weekly" { StartCalendarInterval = { Weekday = 6; Hour = 11; Minute = 22; }; };
  };
  launchd.daemons.nixos-clean.serviceConfig = {
    ProgramArguments = [ (toString jobs.cleanup) ];
    StartCalendarInterval = { Weekday = 3; Hour = 11; Minute = 32; };
    StandardOutPath = "/var/log/nixos-clean.log";
    StandardErrorPath = "/var/log/nixos-clean.log";
  };
}
