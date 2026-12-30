"""Inspect local state and GitHub without activating a system."""
import json
import platform
import subprocess as sp
import sys
from pathlib import Path
from urllib.request import urlopen

ROOT = Path.home() / ".local/state/native-ci"
MAC = platform.system() == "Darwin"
TARGETS = ("x86_64-linux",)
URL = "https://github.com/unixteletype/nixos.git"


def read(*args):
    return sp.check_output(args, text=True).strip()


def api(project, endpoint):
    path = f"repos/unixteletype/{project}/commits/{endpoint}"
    if MAC or project == "disk-explorer":
        return json.loads(read("gh", "api", path))
    with urlopen("https://api.github.com/" + path, timeout=15) as response:
        return json.load(response)


def report(project, verify=False):
    rev = api(project, "main")["sha"]
    result = api(project, rev + "/status")
    states = {s["context"]: s["state"] for s in result["statuses"]}
    print(f"{project} GitHub main {rev}", flush=True)
    ok = result["sha"] == rev
    for target in TARGETS:
        state = states.get("native/" + target, "missing")
        print(f"  {target} {state}")
        ok &= state == "success"
    base = ROOT / project
    status = (base / "status").read_text().strip() if (base / "status").exists() else "missing"
    print("  local CI", status)
    print("  local output", (base / "result").resolve() if (base / "result").is_dir() else "missing")
    if verify:
        ok &= status == rev + " success" and (base / "result").is_dir()
        if project == "disk-explorer":
            ok &= (base / "result/revision").read_text().strip() == rev
        ok &= api(project, "main")["sha"] == rev
    return rev, ok


def clean_main():
    return read("git", "branch", "--show-current") == "main" and not read("git", "status", "--porcelain")


def main(command):
    if command == "status":
        print("Checkout", Path.cwd(), read("git", "rev-parse", "HEAD"))
        print(read("git", "status", "-sb"), "(tracking ref may be cached)")
        if not clean_main():
            print("Sync blocked by edits or non-main branch")
        active = Path("/run/current-system")
        print("Active system", active.resolve() if active.exists() else "unknown")
        print("Matches local CI output:", active.exists() and active.resolve() == (ROOT / "nixos/result").resolve())
        report("nixos")
    elif command == "ci":
        if (ROOT / "paused").exists():
            sys.exit("Local worker paused")
        read("systemctl", "--user", "is-active", "native-ci.timer")
        print("Victus worker and Linux GitHub status")
        if not all(report(p, True)[1] for p in ("nixos", "disk-explorer")):
            sys.exit("CI incomplete or stale")
    elif command in ("fetch", "sync"):
        if command == "sync" and not clean_main():
            sys.exit("Sync requires clean main")
        read("git", "fetch", "--no-tags", URL, "refs/heads/main:refs/remotes/origin/main")
        tip = read("git", "rev-parse", "origin/main")
        if command == "sync":
            rev, passed = report("nixos", not MAC)
            if not passed or tip != rev or not clean_main():
                sys.exit("Sync stopped: check CI, revision and working tree")
            read("git", "merge-base", "--is-ancestor", "HEAD", tip)
            print(read("git", "merge", "--ff-only", tip))
        print(read("git", "status", "-sb"))


if __name__ == "__main__":
    try:
        main(sys.argv[1])
    except (OSError, ValueError, KeyError, sp.CalledProcessError) as exc:
        sys.exit(str(exc))
