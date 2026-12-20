"""Run python3 scripts/update-codex.py, then rebuild check && rebuild switch."""
import hashlib
import json
import re
from pathlib import Path
from urllib.request import urlopen

pin = Path(__file__).resolve().parents[1] / "modules/codex-linux.json"
with urlopen("https://api.github.com/repos/openai/codex/releases/latest", timeout=30) as response:
    release = json.load(response)
tag = release["tag_name"]
if release["prerelease"] or release["draft"] or not re.fullmatch(r"rust-v\d+\.\d+\.\d+", tag):
    raise SystemExit("Unexpected stable release tag")
version = tag.removeprefix("rust-v")
old = json.loads(pin.read_text())
if tuple(map(int, version.split("."))) < tuple(map(int, old["version"].split("."))):
    raise SystemExit("Refusing downgrade")
name = "codex-x86_64-unknown-linux-musl.tar.gz"
asset, = [a for a in release["assets"] if a["name"] == name]
url = f"https://github.com/openai/codex/releases/download/{tag}/{name}"
if asset["browser_download_url"] != url:
    raise SystemExit("Unexpected download URL")
with urlopen(url, timeout=120) as response:
    digest = hashlib.file_digest(response, "sha256").hexdigest()
if asset["digest"] != "sha256:" + digest:
    raise SystemExit("Release checksum mismatch")
new = {"version": version, "sha256": digest}
if old == new:
    print("Already pinned to", version)
elif old["version"] == version:
    raise SystemExit("Existing release digest changed")
else:
    temp = pin.with_suffix(".json.tmp")
    temp.write_text(json.dumps(new, indent=2) + "\n")
    temp.replace(pin)
    print("Pinned Codex", version, "Run rebuild check && rebuild switch")
