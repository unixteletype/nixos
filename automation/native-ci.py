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
system, host = {
    ("Darwin", "arm64"): ("aarch64-darwin", "darwinConfigurations.unix-677.system"),
    ("Linux", "x86_64"): ("x86_64-linux", "nixosConfigurations.nixos.config.system.build.toplevel"),
}[platform.system(), platform.machine()]
mac = system == "aarch64-darwin"
ssh = ["ssh", "-oBatchMode=yes", "-oConnectTimeout=8", "-oStrictHostKeyChecking=yes",
       "-i", str(Path.home()/".ssh/nixos"), "nixos"]
# Only owner-reviewed main branches belong here. Private repos arrive over SSH.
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

def relay(name, repo, rev, private):
    remote = ".local/state/native-ci/" + name
    if private and (not (root/name/"sent").exists() or (root/name/"sent").read_text()!=rev):
        run(*ssh, "umask 077; mkdir -p "+remote+" && git init -q --bare "+remote+"/source.git")
        run("git", "-C", repo, "push", "-q", "nixos:"+remote+"/source.git",
            rev+":refs/heads/main", env=dict(os.environ, GIT_SSH_COMMAND=
            "ssh -oBatchMode=yes -oConnectTimeout=8 -oStrictHostKeyChecking=yes -i ~/.ssh/nixos"))
        (root/name/"sent").write_text(rev)
    result = read(*ssh, "cat "+remote+"/status 2>/dev/null || true").split()
    publish(name, rev, "x86_64-linux", result[1] if len(result)==2 and result[0]==rev else "pending")

def process(name, visibility):
    base = root/name
    base.mkdir(exist_ok=True)
    repo = base/"source.git"
    private = visibility == "private"
    if mac or not private:
        run("git", "init", "-q", "--bare", repo)
        run("git", "-C", repo, "fetch", "-q", "--no-tags",
            "https://github.com/unixteletype/"+name+".git", "refs/heads/main:refs/heads/main")
    elif not (repo/"HEAD").exists():
        return
    rev = read("git", "-C", repo, "rev-parse", "--verify", "refs/heads/main^{commit}")
    if mac:
        try:
            relay(name, repo, rev, private)
        except sp.CalledProcessError:
            print(name, "Linux relay unavailable", flush=True)
    status = base/"status"
    old = status.read_text().split() if status.exists() else []
    if old in ([rev, "success"], [rev, "failure"]) and (old[1]=="failure" or (base/"result").exists()):
        if mac:
            publish(name, rev, system, old[1])
        return
    def record(state):
        tmp = base/"status.new"
        tmp.write_text(rev+" "+state+"\n")
        tmp.replace(status)
        if mac:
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
