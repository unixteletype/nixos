#!/usr/bin/env python3
"""Pin the latest official Codex release; never install or change a profile."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import urllib.error
import urllib.request

ASSET = "codex-package-aarch64-apple-darwin.tar.gz"
API = "https://api.github.com/repos/openai/codex/releases/latest"
ROOT = Path(__file__).resolve().parents[1]


def select_release(release, channel="stable"):
    tag = release.get("tag_name", "")
    testing = channel == "testing"
    pattern = r"rust-v\d+\.\d+\.\d+-alpha\.\d+" if testing else r"rust-v\d+\.\d+\.\d+"
    if release.get("draft") or bool(release.get("prerelease")) != testing or not re.fullmatch(pattern, tag):
        raise ValueError(f"Expected an official Codex {channel} release")
    assets = [a for a in release.get("assets", []) if a.get("name") == ASSET]
    if len(assets) != 1:
        raise ValueError(f"Expected exactly one {ASSET} asset")
    asset = assets[0]
    digest = asset.get("digest") or ""
    if not re.fullmatch(r"sha256:[0-9a-f]{64}", digest):
        raise ValueError("Release asset has no valid GitHub SHA-256 digest; refusing to update")
    url = f"https://github.com/openai/codex/releases/download/{tag}/{ASSET}"
    if asset.get("browser_download_url") != url:
        raise ValueError("Unexpected release asset URL")
    return {"version": tag.removeprefix("rust-v"), "url": url, "sha256": digest[7:]}


def download_chunks(url):
    # Do not send the API token to the asset host or its redirects.
    request = urllib.request.Request(url, headers={"User-Agent": "codex-upstream-nix"})
    with urllib.request.urlopen(request, timeout=60) as response:
        while chunk := response.read(1024 * 1024):
            yield chunk


def apply_release(path, release, download=download_chunks, check=False, channel="stable"):
    pin = select_release(release, channel)
    current = json.loads(path.read_text()) if path.exists() else None
    if current == pin:
        return False
    if check:
        return True
    digest = hashlib.sha256()
    for chunk in download(pin["url"]):
        digest.update(chunk)
    if digest.hexdigest() != pin["sha256"]:
        raise ValueError("Downloaded archive SHA-256 does not match GitHub's digest; pin unchanged")
    # Replace only after the entire archive has been verified.
    temp_name = None
    try:
        with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as temp:
            temp_name = temp.name
            json.dump(pin, temp, indent=2)
            temp.write("\n")
        os.chmod(temp_name, 0o644)
        os.replace(temp_name, path)
    finally:
        if temp_name and os.path.exists(temp_name):
            os.unlink(temp_name)
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Exit 1 if an update is available; do not download or write")
    parser.add_argument("--channel", choices=("stable", "testing"), default="testing")
    parser.add_argument("--pin", type=Path, help="Override the release pin for the selected channel")
    args = parser.parse_args()
    headers = {"Accept": "application/vnd.github+json", "User-Agent": "codex-upstream-nix", "X-GitHub-Api-Version": "2022-11-28"}
    token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    if token:
        headers["Authorization"] = "Bearer " + token
    try:
        endpoint = API if args.channel == "stable" else API.removesuffix("/latest") + "?per_page=100"
        request = urllib.request.Request(endpoint, headers=headers)
        with urllib.request.urlopen(request, timeout=30) as response:
            release = json.load(response)
        if args.channel == "testing":
            candidates = [entry for entry in release if entry.get("prerelease") and not entry.get("draft")
                          and re.fullmatch(r"rust-v\d+\.\d+\.\d+-alpha\.\d+", entry.get("tag_name", ""))]
            if not candidates:
                raise ValueError("No official Codex alpha release found")
            release = max(candidates, key=lambda entry: tuple(map(int, re.findall(r"\d+", entry["tag_name"]))))
        pin = args.pin or ROOT / "packages" / "release.json"
        changed = apply_release(pin, release, check=args.check, channel=args.channel)
        version = select_release(release, args.channel)["version"]
        print(f"{'Update available' if args.check and changed else 'Pinned' if changed else 'Already pinned'}: Codex {version}")
        return 1 if args.check and changed else 0
    except (ValueError, KeyError, TypeError, OSError, urllib.error.URLError) as error:
        print(f"Update failed: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
