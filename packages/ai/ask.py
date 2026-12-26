"""Query local Qwen through the LiteLLM gateway."""

import sys
from pathlib import Path

from pydantic_ai import Agent
from pydantic_ai.models.openai import OpenAIChatModel
from pydantic_ai.providers.openai import OpenAIProvider

provider = OpenAIProvider(
    base_url="http://127.0.0.1:14000/v1",
    api_key=(Path.home() / ".config/litellm/master.key").read_text().strip(),
)
agent = Agent(OpenAIChatModel("qwen", provider=provider))
if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit("Usage: nix run .#ask -- 'Your question'")
    print(agent.run_sync(" ".join(sys.argv[1:])).output)
