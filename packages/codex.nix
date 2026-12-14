{ pkgs }:
let
          release = builtins.fromJSON (builtins.readFile ./release.json);
          codex = pkgs.stdenvNoCC.mkDerivation {
            pname = "codex-upstream";
            inherit (release) version;
            src = pkgs.fetchurl {
              inherit (release) url sha256;
            };
            # Install the complete upstream layout, including its helper binaries,
            # metadata and signed resources. Never strip or rewrite Mach-O files.
            dontUnpack = true;
            dontFixup = true;
            installPhase = ''
              runHook preInstall
              mkdir -p "$out"
              tar -xzf "$src" -C "$out"
              test -x "$out/bin/codex"
              test -x "$out/bin/codex-code-mode-host"
              test -x "$out/bin/codex-exec-server"
              test -f "$out/codex-package.json"
              test -d "$out/codex-resources"
              test -x "$out/codex-path/rg"
              runHook postInstall
            '';
            doInstallCheck = true;
            installCheckPhase = ''
              runHook preInstallCheck
              actual=$("$out/bin/codex" --version)
              test "$actual" = "codex-cli ${release.version}"
              "$out/bin/codex" --help >/dev/null
              runHook postInstallCheck
            '';
            meta = {
              description = "OpenAI Codex CLI from official upstream release binaries";
              homepage = "https://github.com/openai/codex";
              license = pkgs.lib.licenses.asl20;
              platforms = [ "aarch64-darwin" ];
              mainProgram = "codex";
              sourceProvenance = [ pkgs.lib.sourceTypes.binaryNativeCode ];
            };
          };
in codex
