#!/usr/bin/env python3
"""Check tracked Git history for common credentials without printing values.

Run from the repository: python3 scripts/check-public.py
This is a focused publication guard, not a complete secret detector.
"""
import re
import subprocess
import sys


def git(*args):
    return subprocess.check_output(['git', *args])


RULES = {
    'private-key': rb'-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----',
    'age-private-key': rb'AGE-SECRET-KEY-[A-Z0-9]{20,}',
    'github-token': rb'(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,})',
    'openai-token': rb'\bsk-(?:proj-)?[A-Za-z0-9_-]{24,}',
    'aws-access-id': rb'\b(?:AKIA|ASIA)[A-Z0-9]{16}\b',
    'jwt-credential': rb'\beyJ[A-Za-z0-9_-]{12,}\.[A-Za-z0-9_-]{12,}\.[A-Za-z0-9_-]{12,}\b',
    'cloudflare-tunnel-token': rb'\beyJhIjo[A-Za-z0-9+/=]{80,}',
    'credential-in-url': rb'(?i)\b(?:https?|postgres(?:ql)?|mysql|mongodb(?:\+srv)?)://[^\s:/]+:[^\s/@]+@[^\s/"\x27;]+',
    'literal-wifi-password': rb'(?im)^\s*psk\s*=\s*"(?!\$)[^"\n]{8,}"',
}
PRIVATE_PATH = re.compile(r'(^|/)(?:\.env(?:\..+)?|id_(?:rsa|ed25519)|tunnel-token|.*\.(?:agekey|pem|p12|pfx|bundle))$')


def scan(data):
    found = []
    for name, pattern in RULES.items():
        for match in re.finditer(pattern, data):
            # Exact dummy proxy example from nixos-generate-config.
            if name == 'credential-in-url' and match.group() == b'http://user:password@proxy:port':
                continue
            found.append((name, data[:match.start()].count(b'\n') + 1))
    return found


def main():
    objects = git('rev-list', '--objects', '--all').decode().splitlines()
    failures = []
    count = 0
    for item in objects:
        oid, _, path = item.partition(' ')
        if git('cat-file', '-t', oid).strip() != b'blob':
            continue
        count += 1
        if PRIVATE_PATH.search(path) and not path.endswith('.env.example'):
            failures.append(f'{path}: sensitive filename in history')
        for rule, line in scan(git('cat-file', '-p', oid)):
            failures.append(f'{path}:{line}: {rule} ({oid[:12]})')
    if '--history-only' not in sys.argv and git('status', '--porcelain').strip():
        failures.append('Working tree is not clean; commit reviewed changes before checking publication.')
    for failure in failures:
        print(failure, file=sys.stderr)
    print(f'Checked {count} reachable Git blobs; {len(failures)} publication guard issue(s).')
    return bool(failures)


if __name__ == '__main__':
    sys.exit(main())
