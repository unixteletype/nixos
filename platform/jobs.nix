# A job name is stable across the CLI, Hydra and the parity report.
{
  config,
  withSystem,
  lib,
  ...
}:
{
  flake.hydraJobs = lib.genAttrs config.systems (
    system:
    withSystem system (
      { config, ... }:
      {
        inherit (config) checks;
      }
      // lib.optionalAttrs (config.packages ? default) {
        package = config.packages.default;
      }
    )
  );
}
