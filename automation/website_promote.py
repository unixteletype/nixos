"""Promote only tested, merged website revisions through a narrow infrastructure PR."""
import fcntl
import json
import os
from pathlib import Path
import re
import subprocess as sp
import sys
import tempfile

OWNER = "unixteletype"
INFRA = OWNER + "/nixos"
REGISTRY = Path(os.environ.get("WEBSITE_REGISTRY", Path(__file__).resolve().parents[1]/"platform/sites.json"))
SITES = json.loads(REGISTRY.read_text())
TARGETS = ("aarch64-darwin", "x86_64-linux")
SHA = re.compile(r"[0-9a-f]{40}")
URL = "https://github.com/" + INFRA + ".git"
STATE = Path.home() / ".local/state/website-promotion"


def approved(result, revision):
    if result.get("sha") != revision:
        return False
    states = {}
    for item in result.get("statuses", []):
        states.setdefault(item["context"], item)
    return all(states.get("native/"+t, {}).get("state") == "success"
               and (states["native/"+t].get("creator") or {}).get("login") == OWNER
               for t in TARGETS)


def automatic(name, current):
    # A pending policy update must never grant broader rights to an old agent.
    return all(registry.get(name, {}).get("profile") == "experimental"
               and not registry[name].get("hold", False)
               for registry in (SITES, current))


def verify_artifacts(ref, changes):
    for name, revision in changes.items():
        for system in TARGETS:
            def output(flake, package):
                return read("nix", "eval", "--no-update-lock-file", "--raw",
                            f"{flake}#packages.{system}.{package}.outPath")
            standalone = output(f"github:{OWNER}/{name}/{revision}", "default")
            if standalone != output(ref, name + "-website"):
                raise ValueError(f"artifact mismatch for {name} on {system}")
            print(name, revision, system, standalone, flush=True)


def pattern(name):
    if name not in SITES:
        raise ValueError("unknown website")
    return re.compile(r'(github:unixteletype/' + name + r'/)([0-9a-f]{40})(?=")')


def revisions(source):
    result = {}
    for name in SITES:
        found = pattern(name).findall(source)
        if len(found) != 1:
            raise ValueError("expected exactly one explicit pin for "+name)
        result[name] = found[0][1]
    return result


def rewrite_pins(source, changes):
    for name, revision in changes.items():
        if not SHA.fullmatch(revision):
            raise ValueError("invalid revision")
        source, count = pattern(name).subn(lambda m: m.group(1)+revision, source)
        if count != 1:
            raise ValueError("ambiguous website pin")
    return source


def validate_lock(before, after, changes):
    # No additions, removals, dependency edges or unrelated lock changes.
    old, new = json.loads(json.dumps(before)), json.loads(json.dumps(after))
    for name, revision in changes.items():
        if name not in SITES or not SHA.fullmatch(revision):
            raise ValueError("invalid lock transition")
        key = old["nodes"][old["root"]]["inputs"][name]
        a, b = old["nodes"].pop(key), new["nodes"].pop(key)
        for field in ("original", "locked"):
            for entry in (a[field], b[field]):
                if (entry.get("type"), entry.get("owner"), entry.get("repo")) != ("github", OWNER, name):
                    raise ValueError("unexpected source")
            if b[field]["rev"] != revision:
                raise ValueError("lock mismatch")
            for entry in (a[field], b[field]):
                entry.pop("rev", None)
                if field == "locked":
                    entry.pop("narHash", None)
                    entry.pop("lastModified", None)
        if a != b:
            raise ValueError("website dependency graph changed; review manually")
    if old != new:
        raise ValueError("unrelated lock change; review manually")


def run(*args, **kw):
    return sp.run(args, check=True, **kw)


def read(*args, **kw):
    return run(*args, stdout=sp.PIPE, text=True, **kw).stdout.strip()


def api(path):
    return json.loads(read("gh", "api", path))


def main_rev(repo):
    rev = api(f"repos/{repo}/commits/main")["sha"]
    if not SHA.fullmatch(rev):
        raise ValueError("invalid main revision")
    return rev


def commit_status(repo, revision):
    return {"sha": revision, "statuses": api(
        f"repos/{repo}/commits/{revision}/statuses?per_page=100")}


def ready(name, revision):
    repo = OWNER+"/"+name
    return (main_rev(repo) == revision and
            approved(commit_status(repo, revision), revision))


def publish(revision, target, state):
    run("gh", "api", "--silent", f"repos/{INFRA}/statuses/{revision}",
        "-f", "context=native/"+target, "-f", "state="+state,
        "-f", "description=Website promotion: native integration check")


def promote():
    base = main_rev(INFRA)
    with tempfile.TemporaryDirectory(prefix="candidate-", dir=STATE) as temp:
        path = Path(temp)/"repo"
        run("git","clone","-q","--depth","1","--branch","main",URL,str(path))
        def git(*args):
            return read("git","-C",str(path),*args)
        if git("rev-parse","HEAD") != base:
            return
        flake = path/"flake.nix"
        source = flake.read_text()
        pins = revisions(source)
        changes = {}
        current = json.loads((path / "platform/sites.json").read_text())
        for name, old in pins.items():
            if not automatic(name, current):
                continue
            repo = OWNER+"/"+name
            tip = main_rev(repo)
            if tip == old or not ready(name,tip):
                continue
            comparison = api(f"repos/{repo}/compare/{old}...{tip}")
            if comparison.get("status") != "ahead" or comparison.get("behind_by") != 0:
                raise ValueError("non-fast-forward website history")
            changes[name] = tip
            break
        if not changes:
            print("No new tested website revisions", flush=True)
            return
        lock = path/"flake.lock"
        before = json.loads(lock.read_text())
        flake.write_text(rewrite_pins(source,changes))
        run("nix","flake","update",*changes,cwd=path)
        validate_lock(before,json.loads(lock.read_text()),changes)
        verify_artifacts(str(path), changes)
        git("add","flake.nix","flake.lock")
        if git("diff","--cached","--name-only").splitlines() != ["flake.lock","flake.nix"]:
            raise ValueError("unexpected staged paths")
        tree = git("write-tree")
        # Deterministic branch name ties the proposed update to the exact base and tree.
        branch = "automation/websites-"+base[:12]+"-"+tree[:12]
        # Refuse to reopen a candidate that has been closed, or change an existing branch.
        prs = json.loads(read("gh","pr","list","--repo",INFRA,"--head",branch,
                              "--state","all","--json","number,state,headRefOid,baseRefName"))
        if prs and (len(prs)!=1 or prs[0]["state"]!="OPEN"):
            print("Previous proposal was closed; hold until next revision",flush=True)
            return
        remote = git("ls-remote","--heads","origin","refs/heads/"+branch)
        if remote:
            git("fetch","--depth=2","origin","refs/heads/"+branch)
            rev = git("rev-parse","FETCH_HEAD")
            if git("rev-parse",rev+"^{tree}") != tree or git("rev-parse",rev+"^") != base:
                raise ValueError("remote proposal changed")
        else:
            git("-c","user.name=Website promotion","-c","user.email=website-promotion@localhost",
                "-c","commit.gpgSign=false","commit","-m","chore: promote tested website revisions")
            rev = git("rev-parse","HEAD")
            git("-c","credential.helper=","-c","credential.helper=!gh auth git-credential",
                "push","origin",rev+":refs/heads/"+branch)
        if not SHA.fullmatch(rev):
            raise ValueError("invalid candidate")
        if prs and (prs[0]["headRefOid"] != rev or prs[0]["baseRefName"] != "main"):
            raise ValueError("proposal changed")
        if not prs:
            title = "Promote tested website revisions"
            body = "\n".join(name+": "+sha for name,sha in changes.items())
            run("gh","pr","create","--repo",INFRA,"--base","main","--head",branch,
                "--title",title,"--body",body)
        ref = "github:"+INFRA+"/"+rev
        verify_artifacts(ref, changes)
        status = commit_status(INFRA, rev)
        for target in TARGETS:
            current = next((s for s in status.get("statuses",[]) if s["context"]=="native/"+target),{})
            if (current.get("creator") or {}).get("login") == OWNER:
                if current.get("state")=="success":
                    continue
                if current.get("state")=="failure":
                    print("Candidate failed; review PR before retrying",flush=True)
                    return
            publish(rev,target,"pending")
            if target == TARGETS[0]:
                result = sp.run(["nix","flake","check","--no-update-lock-file",ref],timeout=1800)
                if result.returncode == 0:
                    result = sp.run(["nix","build","--no-update-lock-file","--no-link",
                                     ref+"#darwinConfigurations.unix-677.system"],timeout=1800)
            else:
                # Exact public commit only; no secrets or remote working-tree changes.
                result = sp.run(["ssh","-oBatchMode=yes","-oConnectTimeout=8",
                    "-oStrictHostKeyChecking=yes","nixos",
                    "nix flake check --no-update-lock-file "+ref+
                    " && nix build --no-update-lock-file --no-link "+ref+
                    "#nixosConfigurations.nixos.config.system.build.toplevel"],timeout=3600)
                if result.returncode==255:
                    print("Linux temporarily unavailable; retry later",flush=True)
                    return
            publish(rev,target,"success" if result.returncode==0 else "failure")
            if result.returncode:
                return
        if (main_rev(INFRA)!=base or not all(ready(n,r) for n,r in changes.items())
                or not approved(commit_status(INFRA, rev),rev)):
            print("Main or checks changed; holding candidate",flush=True)
            return
        run("gh","pr","merge","--repo",INFRA,branch,"--merge","--match-head-commit",rev)
        print("Merged tested website pins; native CI and delivery handle activation",flush=True)


if __name__ == "__main__":
    os.umask(0o077)
    os.environ.update(GIT_TERMINAL_PROMPT="0",GH_PROMPT_DISABLED="1")
    STATE.mkdir(parents=True,exist_ok=True)
    if (STATE/"paused").exists() or (Path.home()/".local/state/native-ci/paused").exists():
        sys.exit(0)
    with (STATE/"lock").open("a") as lock:
        try:
            fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
        except BlockingIOError:
            sys.exit(0)
        with (STATE/"promotion.log").open("a", buffering=1) as log:
            os.dup2(log.fileno(),1)
            os.dup2(log.fileno(),2)
            promote()
