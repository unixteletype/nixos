# Apple Silicon local AI

Run from the root flake. The Mac launch agents keep serving the existing Qwen3.5 model
on loopback port 18081 and expose the authenticated qwen alias on port 14000.
The gateway needs the existing ~/.config/litellm/master.key at runtime.
Only use these clients with trusted projects. They run as your account and
can access the gateway credential. The raw MLX endpoint has no authentication.

| Command | Inputs and result |
|---|---|
| nix develop .#ai | Python 3.12, locked wheels, OpenCode, ask and benchmark |
| nix run .#opencode | Dedicated local profile, separate history, local/qwen |
| nix run .#ask -- "Hello" | Stream Responses API text through LiteLLM |
| nix run .#webui | Open WebUI on localhost port 3000 with separate data |
| nix run .#benchmark | Three short streaming probes per route, including optional Ollama |
| nix build .#qwen | Files pinned to a Hugging Face revision and SHA-256 |
| nix build .#checks.aarch64-darwin.ai-imports | SDK import check |

The benchmark prints trial, model, seconds to first visible content, elapsed
seconds and whether LOCAL_OK appeared. Reasoning may consume the token limit.
It is a smoke test, not a controlled throughput comparison.

Python wheels come from upstream package registries. OpenCode uses the pinned
upstream Darwin ARM64 GitHub release. Nixpkgs provides build tooling, Python,
uv and certificates. The SDKs do not start Temporal, Langfuse or MCP services.
Linux keeps its current OpenCode package. Roll back by switching to the prior
Darwin generation. Existing OpenCode data and Ollama are left in place.

MLX serves the pinned Qwen model with a 2048-token default generation limit.
LiteLLM bridges the Responses API to MLX Chat Completions. WebUI uses a
build-time override for the local gateway, leaving saved preferences untouched.
OpenCode uses the OpenAI SDK with the loopback URL and a local-only provider.
Run ask without arguments for an in-memory chat with four previous turns.
Use /clear or /exit. Pass --stats to show timing on stderr or --max-tokens
to change the output budget. PydanticAI remains in the AI shell for agent code.
