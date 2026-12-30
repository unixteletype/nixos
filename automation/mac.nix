{ pkgs, ... }:
let
  jobs = import ./jobs.nix { inherit pkgs; };
in {
  launchd.daemons.nixos-clean.serviceConfig = {
    ProgramArguments = [ (toString jobs.cleanup) ];
    StartCalendarInterval = { Weekday = 3; Hour = 11; Minute = 32; };
    StandardOutPath = "/var/log/nixos-clean.log";
    StandardErrorPath = "/var/log/nixos-clean.log";
  };
}
