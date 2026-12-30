{ pkgs, sites }:
let
  inherit (pkgs) lib;
  example = {
    domain = "example.org";
    port = 4001;
    profile = "experimental";
  };
  valid =
    definitions:
    (builtins.tryEval (
      import ../platform/registry.nix {
        inherit lib;
        sites = definitions;
      }
    )).success;
  rejects =
    override:
    !(valid {
      one = example;
      two = {
        inherit (example) profile;
        domain = "example.net";
        port = 4002;
      }
      // override;
    });
in
assert valid sites;
assert valid { one = example; };
assert rejects { inherit (example) port; };
assert rejects { inherit (example) domain; };
assert rejects { domain = "www.example.org"; };
assert rejects { domain = "example;bad"; };
assert rejects { port = 8080; };
assert rejects { port = 0; };
assert rejects { profile = "unknown"; };
assert rejects { healthPath = "/../../private"; };
assert rejects { memoryMiB = -1; };
assert !(valid { "bad name" = example; });
pkgs.writeText "website-registry.json" (builtins.toJSON sites)
