{ p }:
let
    py = p.python312;
    read = file: builtins.fromJSON (builtins.readFile file);
    env = name: dir: let
      wheels = p.linkFarm "${name}-wheels" (p.lib.mapAttrsToList
        (name: spec: { inherit name; path = p.fetchurl (spec // { inherit name; }); })
        (read (dir + "/wheels.json")));
    in p.runCommand name {} ''
      export SSL_CERT_FILE=${p.cacert}/etc/ssl/certs/ca-bundle.crt LOCAL_AGENT_KEY=test HOME=$TMPDIR UV_NO_CACHE=1 UV_OFFLINE=1 UV_LINK_MODE=copy
      ${p.uv}/bin/uv venv --python ${py}/bin/python3 $out
      ${p.uv}/bin/uv pip install --python $out/bin/python --no-index --find-links ${wheels} --require-hashes -r ${dir + "/requirements.txt"}
      ${p.uv}/bin/uv pip check --python $out/bin/python
    '';
    core = env "agent" ./.;
    model = read ./model.json;
    qwen = p.linkFarm "qwen35-4b" (p.lib.mapAttrsToList (name: sha256: {
      inherit name; path = p.fetchurl { inherit name sha256; url = model.url + name; };
    }) model.files);
    oc = p.fetchurl {
      url = "https://github.com/anomalyco/opencode/releases/download/v2.6.7/opencode-darwin-arm64.zip";
      sha256 = "d9e33dc8611784f98bfdf290a43fa3cd08c6c3da81e241bea583fe09c728ce51";
    };
    opencode = p.runCommand "opencode-2.6.7" {} ''
      ${py}/bin/python -m zipfile -e ${oc} .
      install -Dm755 opencode $out/bin/opencode
    '';
    script = p.writeShellScriptBin;
    ui = (env "webui-env" ./webui).overrideAttrs (old: {
      buildCommand = old.buildCommand + ''
        # Existing profiles persist empty connection options. Keep the database
        # intact and apply defaults exclusively to the loopback gateway.
        substituteInPlace "$out/lib/python3.12/site-packages/open_webui/routers/openai.py" \
          --replace-fail '    return url, key, api_config' '    if url.rstrip("/") == "http://127.0.0.1:14000/v1":
                api_config = {**api_config, "api_type": "responses"}
            return url, key, api_config'
      '';
    });
    code = script "opencode" ''
      test -s "$HOME/.config/litellm/master.key" || { echo "Missing LiteLLM key" >&2; exit 1; }
      export OPENCODE_CONFIG=${./opencode.json}
      export OPENCODE_DISABLE_MODELS_FETCH=1 OPENCODE_DISABLE_DEFAULT_PLUGINS=1
      export XDG_DATA_HOME="$HOME/.local/share/local-ai" XDG_STATE_HOME="$HOME/.local/state/local-ai"
      export XDG_CONFIG_HOME="$HOME/.config/local-ai" XDG_CACHE_HOME="$HOME/.cache/local-ai"
      exec ${opencode}/bin/opencode "$@"
    '';
    ask = script "ask" ''exec ${py}/bin/python -I -u ${./ask.py} "$@"'';
    benchmark = script "benchmark" ''exec ${py}/bin/python ${./benchmark.py}'';
    webui = script "webui" ''
      umask 077
      export DATA_DIR="$HOME/Library/Application Support/local-agent/webui"
      mkdir -p "$DATA_DIR"
      cd "$DATA_DIR"
      export CHAT_RESPONSE_STREAM_DELTA_CHUNK_SIZE=1
      export OPENAI_API_BASE_URL=http://127.0.0.1:14000/v1
      OPENAI_API_KEY=$(cat "$HOME/.config/litellm/master.key")
      export OPENAI_API_KEY ENABLE_OLLAMA_API=false OFFLINE_MODE=true HF_HUB_OFFLINE=1
      exec ${ui}/bin/open-webui serve --host 127.0.0.1 --port 3000
    '';
in { inherit core qwen ask benchmark webui; opencode = code; }
