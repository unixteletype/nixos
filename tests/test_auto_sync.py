import importlib.util
import subprocess
import tempfile
import unittest
from pathlib import Path

script = Path(__file__).with_name('auto-sync.py')
if not script.exists():
    script = Path(__file__).resolve().parents[1] / 'scripts' / 'auto-sync.py'
spec = importlib.util.spec_from_file_location('auto_sync', script)
sync = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sync)


class SyncTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.repo = self.root / 'repo'
        self.remote = self.root / 'remote.git'
        self.git('init', '--bare', str(self.remote), cwd=self.root)
        self.git('init', '-b', 'main', str(self.repo), cwd=self.root)
        self.git('config', 'user.name', 'Test User')
        self.git('config', 'user.email', 'test@example.invalid')
        (self.repo / 'flake.nix').write_text('initial configuration\n')
        self.git('add', '.')
        self.git('commit', '-qm', 'initial')
        self.git('remote', 'add', 'origin', str(self.remote))
        self.state = self.root / 'state'
        self.calls = []

    def tearDown(self):
        self.tmp.cleanup()

    def git(self, *args, cwd=None):
        return subprocess.check_output(['git', *args], cwd=cwd or self.repo, stderr=subprocess.DEVNULL).decode().strip()

    def validate(self, snapshot):
        self.calls.append((snapshot / 'flake.nix').read_text())

    def run_sync(self, validator=None):
        return sync.synchronize(self.repo, self.state, str(self.remote), validator or self.validate, debounce=0)

    def test_saved_file_validated_and_pushed(self):
        (self.repo / 'flake.nix').write_text('saved configuration\n')
        self.assertEqual(self.run_sync(), 'pushed')
        self.assertEqual(self.calls, ['saved configuration\n'])
        self.assertEqual(self.git('rev-parse', 'HEAD'), self.git('--git-dir', str(self.remote), 'rev-parse', 'main'))
        self.assertEqual(self.git('status', '--porcelain'), '')

    def test_failed_validation_never_commits_or_pushes(self):
        head = self.git('rev-parse', 'HEAD')
        index = (self.repo / '.git/index').read_bytes()
        (self.repo / 'flake.nix').write_text('rejected configuration\n')
        def reject(_snapshot):
            raise RuntimeError('validation failed')
        with self.assertRaises(RuntimeError):
            self.run_sync(reject)
        self.assertEqual(self.git('rev-parse', 'HEAD'), head)
        self.assertEqual((self.repo / '.git/index').read_bytes(), index)
        self.assertFalse((self.remote / 'refs/heads/main').exists())

    def test_save_during_validation_is_left_local(self):
        head = self.git('rev-parse', 'HEAD')
        (self.repo / 'flake.nix').write_text('first save\n')
        def save_again(snapshot):
            self.assertEqual((snapshot / 'flake.nix').read_text(), 'first save\n')
            (self.repo / 'flake.nix').write_text('second save\n')
        self.assertEqual(self.run_sync(save_again), 'changed-during-validation')
        self.assertEqual(self.git('rev-parse', 'HEAD'), head)
        self.assertEqual((self.repo / 'flake.nix').read_text(), 'second save\n')

    def test_manual_staging_is_preserved(self):
        (self.repo / 'flake.nix').write_text('manually staged\n')
        self.git('add', 'flake.nix')
        before = (self.repo / '.git/index').read_bytes()
        self.assertEqual(self.run_sync(), 'manual-staging')
        self.assertEqual((self.repo / '.git/index').read_bytes(), before)
        self.assertEqual(self.calls, [])

    def test_manual_commit_is_validated_and_pushed(self):
        self.run_sync()
        (self.repo / 'flake.nix').write_text('manual commit\n')
        self.git('add', '.')
        self.git('commit', '-qm', 'manual')
        head = self.git('rev-parse', 'HEAD')
        self.assertEqual(self.run_sync(), 'pushed')
        self.assertEqual(self.git('--git-dir', str(self.remote), 'rev-parse', 'main'), head)

    def test_unchanged_synced_tree_does_nothing(self):
        self.run_sync()
        self.calls.clear()
        self.assertEqual(self.run_sync(), 'unchanged')
        self.assertEqual(self.calls, [])

    def test_wrong_remote_never_validates_or_pushes(self):
        self.git('remote', 'set-url', 'origin', 'https://example.invalid/unexpected.git')
        with self.assertRaises(ValueError):
            self.run_sync()
        self.assertEqual(self.calls, [])

    def test_diverged_remote_is_not_overwritten(self):
        self.run_sync()
        other = self.root / 'other'
        self.git('clone', '-b', 'main', str(self.remote), str(other), cwd=self.root)
        self.git('config', 'user.name', 'Other', cwd=other)
        self.git('config', 'user.email', 'other@example.invalid', cwd=other)
        (other / 'remote-file').write_text('remote change\n')
        self.git('add', '.', cwd=other)
        self.git('commit', '-qm', 'remote change', cwd=other)
        self.git('push', 'origin', 'main', cwd=other)
        remote_head = self.git('rev-parse', 'HEAD', cwd=other)
        (self.repo / 'flake.nix').write_text('local save\n')
        with self.assertRaises(RuntimeError):
            self.run_sync()
        self.assertEqual(self.git('--git-dir', str(self.remote), 'rev-parse', 'main'), remote_head)

    def test_failed_push_retries_without_duplicate_commit(self):
        (self.repo / 'flake.nix').write_text('saved before network failure\n')
        hook = self.remote / 'hooks/pre-receive'
        hook.write_text('#!/bin/sh\nexit 1\n')
        hook.chmod(0o755)
        with self.assertRaises(RuntimeError):
            self.run_sync()
        head = self.git('rev-parse', 'HEAD')
        hook.unlink()
        self.assertEqual(self.run_sync(), 'pushed')
        self.assertEqual(self.git('rev-parse', 'HEAD'), head)

    def test_manual_index_change_during_build_is_preserved(self):
        head = self.git('rev-parse', 'HEAD')
        (self.repo / 'flake.nix').write_text('save before staging\n')
        def stage(_snapshot):
            self.git('add', 'flake.nix')
        self.assertEqual(self.run_sync(stage), 'changed-during-validation')
        self.assertEqual(self.git('rev-parse', 'HEAD'), head)
        self.assertNotEqual(self.git('diff', '--cached', '--name-only'), '')

    def test_ignored_private_file_never_enters_snapshot(self):
        (self.repo / '.gitignore').write_text('private/\n')
        self.git('add', '.')
        self.git('commit', '-qm', 'ignore private state')
        (self.repo / 'private').mkdir()
        (self.repo / 'private/local-secret').write_text('synthetic private content\n')
        def validate(snapshot):
            self.assertFalse((snapshot / 'private').exists())
        self.assertEqual(self.run_sync(validate), 'pushed')

    def test_symlink_requires_manual_review(self):
        (self.repo / 'external-link').symlink_to('/etc/passwd')
        with self.assertRaisesRegex(RuntimeError, 'regular files'):
            self.run_sync()
        self.assertEqual(self.calls, [])

    def test_large_file_requires_manual_review(self):
        (self.repo / 'large-file').write_bytes(b'x' * (4 * 1024 * 1024 + 1))
        with self.assertRaisesRegex(RuntimeError, '4 MiB'):
            self.run_sync()
        self.assertEqual(self.calls, [])


if __name__ == '__main__':
    unittest.main()
