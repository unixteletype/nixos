"""Refresh stable GitHub release assets described in modules/*-linux.json."""
import argparse
import hashlib
import json
import re
from pathlib import Path
from urllib.request import urlopen


def latest(pin, check):
    repo, prefix, name = (pin[k] for k in ("repo", "prefix", "asset"))
    with urlopen(f"https://api.github.com/repos/{repo}/releases/latest", timeout=30) as response:
        release = json.load(response)
    tag = release["tag_name"]
    if release["prerelease"] or release["draft"] or not re.fullmatch(
        re.escape(prefix) + r"\d+\.\d+\.\d+", tag
    ):
        raise SystemExit(f"{repo}: unexpected stable release {tag}")
    version = tag.removeprefix(prefix)
    old = pin["version"]
    if tuple(map(int, version.split("."))) < tuple(map(int, old.split("."))):
        raise SystemExit(f"{repo}: refusing downgrade")
    asset, = [a for a in release["assets"] if a["name"] == name]
    url = f"https://github.com/{repo}/releases/download/{tag}/{name}"
    digest = asset.get("digest") or ""
    if asset["browser_download_url"] != url or not re.fullmatch("sha256:[0-9a-f]{64}", digest):
        raise SystemExit(f"{repo}: invalid release metadata")
    if old == version:
        if digest != "sha256:" + pin["sha256"]:
            raise SystemExit(f"{repo}: existing release digest changed")
        print(f"{repo} {old} is current")
        return pin
    print(f"{repo} {old} -> {version}")
    if check:
        return pin
    with urlopen(url, timeout=120) as response:
        actual = hashlib.file_digest(response, "sha256").hexdigest()
    if digest != "sha256:" + actual:
        raise SystemExit(f"{repo}: checksum mismatch")
    return dict(pin, version=version, sha256=actual)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    pending = {}
    for path in sorted(Path("modules").glob("*-linux.json")):
        pin = json.loads(path.read_text())
        if "repo" not in pin:
            continue
        new = latest(pin, args.check)
        if new != pin:
            pending[path] = new
    for path, new in pending.items():
        tmp = path.with_suffix(".json.tmp")
        with tmp.open("x") as out:
            json.dump(new, out, indent=2)
            out.write("\n")
        tmp.replace(path)
