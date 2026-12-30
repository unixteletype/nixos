"""Pull trusted main only. No GitHub runner, shell hooks, activation or secrets in logs."""
import fcntl
import json
import os
import platform
import re
import subprocess as sp
import sys
from pathlib import Path

os.umask(0o077)
os.environ.update(GIT_TERMINAL_PROMPT="0", GH_PROMPT_DISABLED="1")
root = Path(os.environ.get("NATIVE_CI_STATE", Path.home()/".local/state/native-ci"))
root.mkdir(parents=True, exist_ok=True)
lock = (root/"lock").open("a")
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except BlockingIOError:
    sys.exit(0)
if (platform.system(), platform.machine()) != ("Linux", "x86_64"):
    sys.exit("CI runs on the Victus only")
system, host = "x86_64-linux", "nixosConfigurations.nixos.config.system.build.toplevel"
projects = {"disk-explorer": "private", "nixos": "public"}
sites = Path(os.environ.get("WEBSITE_REGISTRY", Path(__file__).resolve().parents[1]/"platform/sites.json"))
projects.update(dict.fromkeys(json.loads(sites.read_text()), "public"))

registry = root/"projects"
if registry.exists():
    for line in registry.read_text().splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        name, visibility = line.split()
        if (not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9._-]*", name)
                or visibility not in ("private", "public")
                or (name in projects and projects[name] != visibility)):
            sys.exit("Invalid native CI project")
        projects[name] = visibility

def run(*args, **kw):
    return sp.run(args, check=True, **kw)

def read(*args):
    return run(*args, stdout=sp.PIPE, text=True).stdout.strip()

def publish(name, rev, target, state):
    if state not in ("pending", "success", "failure"):
        return
    stamp = root/name/("reported-" + target)
    value = rev + " " + state
    if stamp.exists() and stamp.read_text() == value:
        return
    run("gh", "api", "--silent", "repos/unixteletype/"+name+"/statuses/"+rev,
        "-f", "context=native/"+target, "-f", "state="+state,
        "-f", "description=Local Nix checks and build")
    stamp.write_text(value)

def process(name, visibility):
    base = root/name
    base.mkdir(exist_ok=True)
    repo = base/"source.git"
    private = visibility == "private"
    run("git", "init", "-q", "--bare", repo)
    auth = ["-c", "credential.helper=", "-c", "credential.helper=!gh auth git-credential"] if private else []
    run("git", *auth, "-C", repo, "fetch", "-q", "--no-tags",
        "https://github.com/unixteletype/"+name+".git", "refs/heads/main:refs/heads/main")
    rev = read("git", "-C", repo, "rev-parse", "--verify", "refs/heads/main^{commit}")
    status = base/"status"
    old = status.read_text().split() if status.exists() else []
    if old in ([rev, "success"], [rev, "failure"]) and (old[1]=="failure" or (base/"result").exists()):
        publish(name, rev, system, old[1])
        return
    def record(state):
        tmp = base/"status.new"
        tmp.write_text(rev+" "+state+"\n")
        tmp.replace(status)
        try:
            publish(name, rev, system, state)
        except sp.CalledProcessError:
            print("Status publication deferred", flush=True)
    record("pending")
    ref = "git+"+repo.as_uri()+"?ref=main&rev="+rev
    target = host if name=="nixos" else "packages."+system+".default"
    try:
        with (base/"build.log").open("w") as log:
            for command in (["check", ref], ["build", ref+"#"+target, "--out-link", base/"result"]):
                run("nix", *(["flake"] if command[0]=="check" else []), *command,
                    "--no-update-lock-file", "--option", "accept-flake-config", "false",
                    stdout=log, stderr=sp.STDOUT)
    except sp.CalledProcessError:
        record("failure")
        raise
    record("success")

failed = False
if not (root/"paused").exists():
    for project, access in projects.items():
        try:
            process(project, access)
        except (OSError, sp.CalledProcessError) as error:
            print(project, error, file=sys.stderr)
            failed = True
sys.exit(int(failed))
