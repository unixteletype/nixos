{ lib, ... }:
let
  account = "_hydrabuilder";
  home = "/var/lib/hydra-builder";
in
{
  flake.modules.darwin.hydraBuilder = { config, ... }: {
    users.knownGroups = [ account ];
    users.groups.${account}.gid = 410;
    users.knownUsers = [ account ];
    users.users.${account} = {
      inherit home;
      uid = 410;
      gid = 410;
      isHidden = true;
      description = "On-demand Hydra builder";
    };

    # Keep the installer daemon until the separate nix-darwin adoption.
    nix.settings.trusted-users = lib.mkIf config.nix.enable [ "root" account ];
    environment.etc."nix/nix.conf" = lib.mkIf (!config.nix.enable) {
      knownSha256Hashes = [ "549c6deb3684806cc4975a57d7a09330fe50e74ac710de8711f83ab799422360" ];
      text = ''
        experimental-features = nix-command flakes
        build-users-group = nixbld
        trusted-users = root ${account}
      '';
    };
  };

  perSystem =
    { system, pkgs, ... }:
    lib.optionalAttrs (system == "aarch64-darwin") {
      packages.hydra-builder = pkgs.writeShellApplication {
        name = "hydra-mac-builder";
        runtimeInputs = [
          pkgs.openssh
          pkgs.coreutils
        ];
        text = ''
          /usr/bin/sudo -n -u ${account} /bin/test -r ${home}/token
          tmp=$(mktemp -d)
          trap 'ssh -S "$tmp/socket" -O exit nixos 2>/dev/null || true; rm -rf "$tmp"' EXIT
          ssh -fNM -S "$tmp/socket" -oBatchMode=yes -oStrictHostKeyChecking=yes -oExitOnForwardFailure=yes \
            -oServerAliveInterval=30 -L '127.0.0.1:50052:[::1]:50051' nixos
          /usr/bin/sudo -n -H -u ${account} /usr/bin/env HYDRA_PROGRAM_NIX=/nix/var/nix/profiles/default/bin/nix \
            ${lib.getExe pkgs.hydra-builder} --gateway-endpoint http://127.0.0.1:50052 \
            --config-path ${
              (pkgs.formats.toml { }).generate "builder.toml" {
                maxJobs = 1;
                buildCores = 2;
                systems = [ system ];
              }
            } --authorization-file ${home}/token
        '';
      };
    };
}
