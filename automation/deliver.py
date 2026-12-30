"""Deploy only the independently reproduced native CI result for trusted main."""
import json
import os
from pathlib import Path
import re
import subprocess as sp
import sys
from urllib.request import urlopen

STATE = Path("/var/lib/nixos/delivery")
CI = "/home/unix/.local/state/native-ci"
REPO = "unixteletype/nixos"


def read(*args):
    return sp.check_output(args, text=True, timeout=30).strip()


def user(*args):
    return read("runuser", "-u", "unix", "--", *args)


def github(path):
    with urlopen(f"https://api.github.com/repos/{REPO}/commits/{path}", timeout=15) as response:
        return json.load(response)


def approved(rev):
    if github("main")["sha"] != rev:
        return False
    states = {}
    for item in github(rev + "/statuses?per_page=100"):
        states.setdefault(item["context"], item)
    for name in ("native/aarch64-darwin", "native/x86_64-linux"):
        entry = states.get(name, {})
        if entry.get("state") != "success" or entry["creator"]["login"] != "unixteletype":
            return False
    return True


def ready(rev, candidate):
    git = ("git", "-C", "/home/unix/nixos")
    return (
        not (STATE / "paused").exists()
        and not (STATE / "pending").exists()
        and not sp.call(["runuser", "-u", "unix", "--", "test", "!", "-e", CI + "/paused"], timeout=10)
        and user(*git, "branch", "--show-current") == "main"
        and user(*git, "rev-parse", "HEAD") == rev
        and not user(*git, "status", "--porcelain")
        and user("cat", CI + "/nixos/status") == rev + " success"
        and user("readlink", "-e", CI + "/nixos/result") == candidate
    )


def production_ready(active, candidate, revision, state):
    """A rollback or profile downgrade also needs approval of the exact revision."""
    old, new = [json.loads((Path(root) / "etc/website-releases.json").read_text())
                for root in (active, candidate)]
    for name in old.keys() | new.keys():
        before, after = old.get(name, {}), new.get(name, {})
        if before == after or "production" not in (before.get("profile"), after.get("profile")):
            continue
        record = state / ("approved-" + name)
        if not record.is_file():
            return False
        approval = json.loads(record.read_text())
        if approval.get("revision") != revision or approval.get("staged") is not True:
            return False
        if approval.get("database") not in ("stateless", "compatible-restore-tested"):
            return False
    return True


def main():
    activate, probe = sys.argv[1:]
    if (STATE / "pending").exists():
        sp.run([activate, "recover"], check=True)
        return
    rev = user("git", "-C", "/home/unix/nixos", "rev-parse", "HEAD")
    if not re.fullmatch("[0-9a-f]{40}", rev):
        sys.exit("Invalid revision")
    candidate = user("readlink", "-e", CI + "/nixos/result")
    if candidate == os.path.realpath("/run/current-system"):
        print("Already active", rev)
        return
    if (STATE / "failed").exists() and (STATE / "failed").read_text().strip() == rev:
        sys.exit("Previous trial failed, holding revision " + rev)
    if not ready(rev, candidate) or not approved(rev):
        sys.exit("Waiting for clean main and both native results")
    ref = f"github:{REPO}/{rev}#nixosConfigurations.nixos.config.system.build.toplevel"
    output = sp.check_output(["nix", "build", "--no-update-lock-file", "--no-link",
                              "--print-out-paths", "--option", "accept-flake-config", "false", ref],
                             timeout=900, text=True).strip()
    if output != candidate or not approved(rev) or not ready(rev, candidate):
        sys.exit("Output or approval changed")
    if not production_ready("/run/current-system", output, rev, STATE):
        sys.exit("Production change awaits staging and database approval for " + rev)
    print("Trial", rev, output, flush=True)
    os.execv(activate, [activate, output, rev, probe])


if __name__ == "__main__":
    main()
