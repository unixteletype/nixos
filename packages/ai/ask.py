"""Stream local Qwen responses without loading an agent framework on startup."""

import argparse
import json
from pathlib import Path
import sys
import time
import urllib.error
import urllib.request

URL = "http://127.0.0.1:14000/v1/responses"


def stream(messages, limit, stats):
    """Print text deltas immediately and keep only completed exchanges."""
    key = (Path.home() / ".config/litellm/master.key").read_text().strip()
    payload = dict(model="qwen", input=messages, stream=True,
                   max_output_tokens=limit, store=False)
    request = urllib.request.Request(
        URL, json.dumps(payload).encode(),
        {"Authorization": "Bearer " + key, "Content-Type": "application/json"})
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    start = time.monotonic()
    first = None
    chunks = []
    with opener.open(request, timeout=120) as response:
        for line in response:
            if not line.startswith(b"data:"):
                continue
            data = line[5:].strip()
            if data == b"[DONE]":
                break
            event = json.loads(data)
            kind = event.get("type")
            if kind == "response.output_text.delta" and event.get("delta"):
                first = first or time.monotonic()
                chunks.append(event["delta"])
                print(chunks[-1], end="", flush=True)
            elif kind in ("error", "response.failed"):
                raise RuntimeError("Gateway reported a failed response")
            elif kind in ("response.completed", "response.incomplete"):
                print()
                if first is None:
                    raise RuntimeError("No text received")
                result = event["response"]
                count = (result.get("usage") or {}).get("output_tokens")
                total = time.monotonic() - start
                if stats:
                    rate = f"{count / total:.1f} output tokens/s" if count else "usage unavailable"
                    print(f"First text {first-start:.3f}s | total {total:.3f}s | {rate}",
                          file=sys.stderr)
                if kind == "response.incomplete" or result.get("status") == "incomplete":
                    print("Incomplete response. Try --max-tokens with a higher limit.",
                          file=sys.stderr)
                return "".join(chunks)
    raise RuntimeError("Stream ended before a completion event")


def main():
    """Run a single prompt or an in-memory terminal chat."""
    parser = argparse.ArgumentParser()
    parser.add_argument("--stats", action="store_true")
    parser.add_argument("--max-tokens", type=int, default=2048)
    parser.add_argument("prompt", nargs="*")
    args = parser.parse_args()
    if args.max_tokens < 1:
        parser.error("Token limit must be positive")
    if args.prompt:
        stream([{"role": "user", "content": " ".join(args.prompt)}],
               args.max_tokens, args.stats)
        return
    history = []
    while True:
        question = input("You > ").strip()
        if question in ("/exit", "/quit"):
            return
        if question == "/clear":
            history.clear()
        elif question:
            history.append({"role": "user", "content": question})
            answer = stream(history, args.max_tokens, args.stats)
            history.append({"role": "assistant", "content": answer})
            history = history[-8:]


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, EOFError):
        print()
    except (OSError, RuntimeError, ValueError) as exc:
        sys.exit(f"ask: {exc}")
