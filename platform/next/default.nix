# Import this feature from a locked, non-flake source. Never evaluate the host flake.
{
  npmDepsHash,
  node ? (pkgs: pkgs.nodejs_24),
  npmBuildScript ? "build",
  runtimeInputs ? (_: [ ]),
}:
{ inputs, lib, ... }:
let
  root = inputs.self.outPath;
  manifest = builtins.fromJSON (builtins.readFile (root + "/package.json"));
  inherit (manifest) name version;
  site = (import ../registry.nix { inherit lib; }).${name};
  src = lib.cleanSourceWith {
    src = root;
    filter =
      path: type:
      let
        base = baseNameOf path;
      in
      lib.cleanSourceFilter path type
      && !(lib.hasPrefix ".env" base)
      && !(builtins.elem base [
        ".next"
        "node_modules"
        "result"
        "next-env.d.ts"
      ])
      && !(lib.hasSuffix ".tsbuildinfo" base);
  };
in
{
  imports = [ ../jobs.nix ];
  systems = [
    "aarch64-darwin"
    "x86_64-linux"
  ];
  perSystem =
    { pkgs, config, ... }:
    let
      nodejs = node pkgs;
      port = toString site.port;
      deps = pkgs.fetchNpmDeps {
        name = "${name}-npm-deps";
        inherit src;
        hash = npmDepsHash;
      };
      tools = [
        nodejs
        pkgs.bash
        pkgs.coreutils
        pkgs.findutils
      ];
      environment = {
        NEXT_TELEMETRY_DISABLED = "1";
        PORT = port;
      };
      package = pkgs.buildNpmPackage {
        pname = name;
        inherit
          src
          version
          nodejs
          npmBuildScript
          ;
        npmDeps = deps;
        outputs = [
          "out"
          "testAssets"
        ];
        nativeBuildInputs = [
          pkgs.makeWrapper
          pkgs.jq
        ];
        NEXT_TELEMETRY_DISABLED = "1";
        SITE_BUILD_ID = builtins.head (lib.splitString "-" (baseNameOf (toString src)));
        preBuild = ''
          bash ${./check-source.sh} .
          npm run lint
          npm run format:check
          npm run typecheck
          npm test
        '';
        installPhase = ''
          runHook preInstall
          mkdir -p "$out/lib/site" "$out/bin" "$testAssets"
          cp -R .next/standalone/. "$out/lib/site/"
          cp -R .next/static "$out/lib/site/.next/"
          cp -R public "$out/lib/site/"
          cp node_modules/axe-core/axe.min.js "$testAssets/"
          test -z "$(find "$out" -name '.env*' -print -quit)"
          makeWrapper ${lib.getExe nodejs} "$out/bin/site" \
            --run 'cd "''${SITE_RUNTIME_DIR:-'"$out"'/lib/site}"' \
            --set NEXT_TELEMETRY_DISABLED 1 --set HOSTNAME 127.0.0.1 \
            --set-default PORT ${port} \
            ${
              lib.optionalString (
                runtimeInputs pkgs != [ ]
              ) "--prefix PATH : ${lib.makeBinPath (runtimeInputs pkgs)}"
            } \
            --add-flags server.js
          runHook postInstall
        '';
        meta.mainProgram = "site";
      };
      script =
        command:
        pkgs.writeShellApplication {
          name = "${name}-${command}";
          runtimeInputs = tools;
          runtimeEnv = environment;
          text = ''
            test "$(node -p 'require("./package.json").name')" = ${lib.escapeShellArg name}
            if [[ ! -d node_modules ]]; then
              npm ci --offline --cache ${deps} --no-audit --no-fund
            fi
            exec npm run ${command} -- "$@"
          '';
        };
      runtime = python: mode: ''
        ${python}/bin/python ${./runtime.py} ${package} ${site.domain} ${site.healthPath} ${mode}
      '';
      check =
        key: command:
        pkgs.runCommand "${name}-${key}" { } ''
          ${command}
          touch "$out"
        '';
      preview = pkgs.writeShellApplication {
        name = "${name}-preview";
        runtimeInputs = [ pkgs.coreutils ];
        text = ''
          export SITE_RUNTIME_DIR
          SITE_RUNTIME_DIR=$(mktemp -d)
          trap 'rm -rf "$SITE_RUNTIME_DIR"' EXIT
          cp -R ${package}/lib/site/. "$SITE_RUNTIME_DIR/"
          chmod -R u+w "$SITE_RUNTIME_DIR"
          PORT="''${PORT:-${port}}" ${lib.getExe package}
        '';
      };
      app = drv: {
        type = "app";
        program = lib.getExe drv;
      };
    in
    {
      packages = {
        default = package;
        sbom =
          pkgs.runCommand "${name}-${version}-sbom"
            {
              nativeBuildInputs = [
                nodejs
                pkgs.jq
              ];
            }
            ''
              export HOME=$TMPDIR
              cd ${src}
              npm sbom --offline --package-lock-only --sbom-format=cyclonedx |
                jq -e 'del(.serialNumber,.metadata.timestamp) | select(.components | length > 0)' > "$out"
            '';
      };
      devShells.default = pkgs.mkShellNoCC (environment // { packages = tools ++ [ pkgs.nixfmt ]; });
      apps = lib.genAttrs [ "dev" "lint" "typecheck" ] (cmd: app (script cmd)) // {
        default = app preview;
        preview = app preview;
        test = app (
          pkgs.writeShellApplication {
            name = "${name}-test";
            text = ''echo "Passed: ${lib.concatStringsSep " " (map toString (builtins.attrValues config.checks))}"'';
          }
        );
        benchmark = app (
          pkgs.writeShellApplication {
            name = "${name}-benchmark";
            text = runtime pkgs.python3 "benchmark";
          }
        );
      };
      formatter = pkgs.writeShellApplication {
        name = "format-${name}";
        text = ''
          ${lib.getExe pkgs.nixfmt} flake.nix
          exec ${lib.getExe (script "format")}
        '';
      };
      checks = {
        inherit (config.packages) sbom;
        runtime = check "runtime" (runtime pkgs.python3 "test");
        nix = check "nix" ''
          cd ${src}
          ${lib.getExe pkgs.nixfmt} --check flake.nix
          ${lib.getExe pkgs.deadnix} --fail flake.nix
          ${lib.getExe pkgs.statix} check flake.nix
        '';
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        browser = check "browser" ''
          export HOME="$TMPDIR" PLAYWRIGHT_BROWSERS_PATH=${pkgs.playwright-driver.browsers}
          ${runtime (pkgs.python3.withPackages (p: [
            p.playwright
          ])) "browser ${package.testAssets}/axe.min.js"}
        '';
      };
    };
}
