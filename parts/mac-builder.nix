{ lib, ... }:
{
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
          if [[ "$#" != 1 || ! -r "$1" ]]; then
            echo "Usage: hydra-mac-builder /private/path/to/token" >&2
            exit 2
          fi
          export HYDRA_PROGRAM_NIX
          HYDRA_PROGRAM_NIX=$(command -v nix)
          tmp=$(mktemp -d)
          trap 'ssh -S "$tmp/socket" -O exit nixos 2>/dev/null || true; rm -rf "$tmp"' EXIT
          ssh -fNM -S "$tmp/socket" -oBatchMode=yes -oStrictHostKeyChecking=yes -oExitOnForwardFailure=yes \
            -oServerAliveInterval=30 -L '127.0.0.1:50052:[::1]:50051' nixos
          ${lib.getExe pkgs.hydra-builder} --gateway-endpoint http://127.0.0.1:50052 \
            --config-path ${
              (pkgs.formats.toml { }).generate "builder.toml" {
                maxJobs = 1;
                buildCores = 2;
                systems = [ system ];
              }
            } --authorization-file "$1"
        '';
      };
    };
}
