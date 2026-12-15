{ config, pkgs, ... }:
let
  home = config.users.users.unix.home;
  mlx = pkgs.python3.withPackages (ps: [
    (ps.mlx-lm.override { mlx = ps.mlx-bin; })
  ]);

  gatewayConfig = pkgs.writeText "litellm-local.yaml" ''
    model_list:
      - model_name: qwen
        litellm_params:
          model: custom_openai/mlx-community/Qwen3.5-4B-4bit
          api_base: http://127.0.0.1:18081/v1
          api_key: local

    litellm_settings:
      telemetry: false
  '';

  startMlx = pkgs.writeShellScript "local-mlx" ''
    set -e
    export HOME="${home}"
    export HF_HUB_OFFLINE=1
    "${mlx}/bin/python3" -c 'import mlx.core as mx; assert mx.metal.is_available(), "Metal unavailable"; assert mx.default_device() == mx.gpu, "GPU is not the default device"'
    exec "${mlx}/bin/mlx_lm.server" \
      --model mlx-community/Qwen3.5-4B-4bit \
      --host 127.0.0.1 \
      --port 18081 \
      --chat-template-args '{"enable_thinking":false}'
  '';

  startGateway = pkgs.writeShellScript "local-litellm" ''
    set -e
    umask 077
    export HOME="${home}"
    keyfile="$HOME/.config/litellm/master.key"
    if [ ! -s "$keyfile" ]; then
      echo "Missing local LiteLLM master key: $keyfile" >&2
      exit 1
    fi
    export LITELLM_MASTER_KEY="$(${pkgs.coreutils}/bin/cat "$keyfile")"
    exec "${pkgs.litellm}/bin/litellm" \
      --config "${gatewayConfig}" \
      --host 127.0.0.1 \
      --port 14000
  '';

  agent = name: program: {
    serviceConfig = {
      ProgramArguments = [ (toString program) ];
      WorkingDirectory = home;
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 15;
      StandardOutPath = "${home}/Library/Logs/${name}.log";
      StandardErrorPath = "${home}/Library/Logs/${name}.error.log";
    };
  };
in
{
  # Both services run as the logged-in user, on loopback only.
  # Model weights and the existing API key remain outside the Nix store.
  launchd.user.agents = {
    local-mlx = agent "local-mlx" startMlx;
    local-litellm = agent "local-litellm" startGateway;
  };
}
