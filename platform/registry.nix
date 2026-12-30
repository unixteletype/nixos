{
  lib,
  sites ? builtins.fromJSON (builtins.readFile ./sites.json),
}:
let
  inherit (lib) mkOption types;
  label = "[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?";
  site = types.submodule (
    { config, ... }: {
      options = {
        domain = mkOption { type = types.strMatching "${label}([.]${label})+"; };
        port = mkOption { type = types.ints.between 1024 65535; };
        profile = mkOption {
          type = types.enum [
            "experimental"
            "production"
          ];
        };
        hold = mkOption {
          type = types.bool;
          default = false;
        };
        healthPath = mkOption {
          type = types.strMatching "/[a-zA-Z0-9_-]+(/[a-zA-Z0-9_-]+)*";
          default = "/api/health";
        };
        memoryMiB = mkOption {
          type = types.ints.positive;
          default = if config.profile == "production" then 1024 else 512;
        };
        cpuPercent = mkOption {
          type = types.ints.positive;
          default = if config.profile == "production" then 200 else 100;
        };
      };
    }
  );
  registry =
    (lib.evalModules {
      modules = [
        { options.websites = mkOption { type = types.attrsOf site; }; }
        { websites = sites; }
      ];
    }).config.websites;
  names = builtins.attrNames registry;
  values = builtins.attrValues registry;
  domains = lib.concatMap (s: [
    s.domain
    "www.${s.domain}"
  ]) values;
  ports = map (s: s.port) values;
  require = ok: message: lib.assertMsg ok "website registry: ${message}";
in
assert require (
  names != [ ] && lib.all (n: builtins.match "[a-z][a-z0-9-]{0,22}" n != null) names
) "invalid service name";
assert require (lib.allUnique ports && !(builtins.elem 8080 ports)) "duplicate or reserved port";
assert require (
  lib.allUnique domains && lib.all (d: builtins.stringLength d <= 253) domains
) "invalid or conflicting hostname";
builtins.deepSeq registry registry
