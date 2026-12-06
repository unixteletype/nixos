#!/usr/bin/env python3
"""Validate an immutable snapshot, then commit and push saved configuration.

Never activates NixOS, force-pushes, resets working files, or overrides manual
staging. Runtime state and the deploy key stay outside the repository.
"""
import datetime
import fcntl
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile
import time


def run(args, cwd, env=None, timeout=180):
    result = subprocess.run(args, cwd=cwd, env=env, capture_output=True, timeout=timeout)
    if result.returncode:
        raise RuntimeError(f'{Path(args[0]).name} failed (exit {result.returncode}); run the corresponding validation manually for details')
    return result.stdout


def git(repo, *args, env=None):
    return run(['git', *args], repo, env=env).decode().strip()


def fingerprint(path):
    return hashlib.sha256(path.read_bytes()).hexdigest() if path.exists() else None


def capture_tree(repo, head, index):
    index.unlink(missing_ok=True)
    env = dict(os.environ, GIT_INDEX_FILE=str(index))
    git(repo, 'read-tree', head, env=env)
    git(repo, 'add', '-A', '--', '.', env=env)
    return git(repo, 'write-tree', env=env)


def synchronize(repo, state, expected_remote, validate, debounce=20):
    repo, state = Path(repo).resolve(), Path(state).resolve()
    state.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (state / 'lock').open('a') as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return 'busy'
        if git(repo, 'symbolic-ref', '-q', 'HEAD') != 'refs/heads/main':
            return 'other-branch'
        if git(repo, 'remote', 'get-url', 'origin') != expected_remote:
            raise ValueError('Origin differs from the configured publication destination; refusing to push')
        staged = subprocess.run(['git', 'diff', '--cached', '--quiet'], cwd=repo)
        if staged.returncode == 1:
            return 'manual-staging'
        if staged.returncode:
            raise RuntimeError('Cannot inspect Git index')
        head = git(repo, 'rev-parse', 'HEAD')
        index = Path(git(repo, 'rev-parse', '--git-path', 'index'))
        if not index.is_absolute():
            index = repo / index
        index_before = fingerprint(index)
        with tempfile.TemporaryDirectory(prefix='candidate-', dir=state) as temporary:
            temporary = Path(temporary)
            candidate_index = temporary / 'candidate.index'
            tree = capture_tree(repo, head, candidate_index)
            dirty = tree != git(repo, 'rev-parse', head + '^{tree}')
            pending = state / 'pending.json'
            if dirty and debounce:
                old = json.loads(pending.read_text()) if pending.exists() else {}
                if old.get('tree') != tree:
                    pending.write_text(json.dumps({'tree': tree, 'since': time.time()}))
                    return 'debouncing'
                if time.time() - old['since'] < debounce:
                    return 'debouncing'
            remote_output = git(repo, 'ls-remote', '--heads', 'origin', 'refs/heads/main')
            remote_head = remote_output.split()[0] if remote_output else None
            if remote_head == head and not dirty:
                pending.unlink(missing_ok=True)
                return 'unchanged'
            if remote_head:
                git(repo, 'fetch', '--quiet', 'origin', 'refs/heads/main:refs/remotes/origin/main')
                ancestor = subprocess.run(['git', 'merge-base', '--is-ancestor', remote_head, head], cwd=repo)
                if ancestor.returncode:
                    raise RuntimeError('Remote contains changes absent locally; resolve them manually. No force-push performed')
            entries = run(['git', 'ls-tree', '-r', '-l', '-z', tree], repo).split(b'\0')
            for entry in filter(None, entries):
                metadata = entry.split(b'\t', 1)[0].split()
                if metadata[0] not in (b'100644', b'100755'):
                    raise RuntimeError('Automatic publication requires regular files; review symlinks/submodules manually')
                if int(metadata[3]) > 4 * 1024 * 1024:
                    raise RuntimeError('A file exceeds the 4 MiB configuration-publication limit; review it manually')
            snapshot = temporary / 'snapshot'
            snapshot.mkdir(mode=0o700)
            archive = run(['git', 'archive', '--format=tar', tree], repo)
            with tarfile.open(fileobj=io.BytesIO(archive)) as tar:
                tar.extractall(snapshot, filter='data')
            validate(snapshot)
            index_lock = Path(str(index) + '.lock')
            try:
                descriptor = os.open(index_lock, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
            except FileExistsError:
                return 'git-busy'
            try:
                with os.fdopen(descriptor, 'wb') as locked_index:
                    if git(repo, 'rev-parse', 'HEAD') != head or fingerprint(index) != index_before:
                        return 'changed-during-validation'
                    current_tree = capture_tree(repo, head, temporary / 'recheck.index')
                    if current_tree != tree:
                        return 'changed-during-validation'
                    if dirty:
                        stamp = datetime.datetime.now(datetime.timezone.utc).isoformat(timespec='seconds')
                        new_head = git(repo, 'commit-tree', tree, '-p', head, '-m', f'auto: save validated NixOS configuration ({stamp})')
                        locked_index.write(candidate_index.read_bytes())
                        locked_index.flush()
                        os.fsync(locked_index.fileno())
                        git(repo, 'update-ref', '-m', 'validated configuration auto-save', 'refs/heads/main', new_head, head)
                        os.replace(index_lock, index)
                        head = new_head
            finally:
                index_lock.unlink(missing_ok=True)
            # Push only the immutable validated commit; a concurrent manual commit
            # remains local until a later validation. Never use --force.
            git(repo, '-c', 'push.followTags=false', 'push', '--porcelain', 'origin', f'{head}:refs/heads/main')
            pending.unlink(missing_ok=True)
            print(f'Published validated configuration {head[:12]}', flush=True)
            return 'pushed'


def validator(repo):
    guard_path = Path(os.environ['NIXOS_SYNC_GUARD'])
    spec = importlib.util.spec_from_file_location('publication_guard', guard_path)
    guard = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(guard)
    gitleaks = os.environ['NIXOS_SYNC_GITLEAKS']
    scanner_config = os.environ['NIXOS_SYNC_GITLEAKS_CONFIG']
    common = ['--config', scanner_config, '--redact', '--no-banner', '--log-level', 'error',
              '--gitleaks-ignore-path', '/dev/null', '--ignore-gitleaks-allow']

    def validate(snapshot):
        for path in snapshot.rglob('*'):
            if not path.is_file():
                continue
            relative = path.relative_to(snapshot).as_posix()
            if guard.PRIVATE_PATH.search(relative) and not relative.endswith('.env.example'):
                raise RuntimeError(f'Sensitive filename blocked: {relative}')
            matches = guard.scan(path.read_bytes())
            if matches:
                raise RuntimeError(f'Credential pattern blocked: {relative} ({matches[0][0]}); value not printed')
        run([gitleaks, 'dir', str(snapshot), *common], repo)
        run([gitleaks, 'git', str(repo), '--log-opts=--all', *common], repo)
        run([os.environ.get('NIXOS_SYNC_PYTHON', 'python3'), str(guard_path), '--history-only'], repo)
        run(['nix', 'build', f'path:{snapshot}#nixosConfigurations.nixos.config.system.build.toplevel', '--no-link'], repo, timeout=7200)
    return validate


def main():
    repo = Path(os.environ.get('NIXOS_CONFIG_REPO', '/home/unix/nixos'))
    runtime = Path(os.environ['XDG_RUNTIME_DIR']) / 'nixos-config-sync'
    result = synchronize(repo, runtime, os.environ['NIXOS_CONFIG_REMOTE'], validator(repo))
    if result not in ('unchanged', 'debouncing', 'pushed'):
        print(f'Configuration sync paused: {result}', flush=True)


if __name__ == '__main__':
    main()
