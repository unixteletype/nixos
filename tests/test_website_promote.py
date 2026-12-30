import copy
import json
import unittest
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "automation"))
from website_promote import automatic, SITES, verify_artifacts, approved, rewrite_pins, validate_lock

OLD = "a" * 40
NEW = "b" * 40
source = f'url = "github:unixteletype/unixteletype/{OLD}";'
def lock(rev):
    return {"version": 7, "root": "root", "nodes": {
        "root": {"inputs": {"unixteletype": "unixteletype", "nixpkgs": "nixpkgs"}},
        "unixteletype": {"inputs": {"nixpkgs": ["nixpkgs"]},
            "locked": {"owner": "unixteletype", "repo": "unixteletype", "type": "github", "rev": rev, "narHash": "sha256-abc"},
            "original": {"owner": "unixteletype", "repo": "unixteletype", "type": "github", "rev": rev}},
        "nixpkgs": {"locked": {"rev": OLD}}
    }}
def status(state="success", login="unixteletype", rev=NEW):
    return {"sha": rev, "statuses": [{"context": "native/"+target, "state": state, "creator": {"login": login}}
            for target in ("aarch64-darwin", "x86_64-linux")]}

class Promotion(unittest.TestCase):
    def test_policy_changes_fail_closed(self):
        for name, site in SITES.items():
            self.assertEqual(automatic(name, SITES), site["profile"] == "experimental")
            self.assertFalse(automatic(name, {}))
            self.assertFalse(automatic(name, {name: {"profile": "production"}}))
        self.assertFalse(automatic("drummemory", {"drummemory": {"profile": "experimental"}}))

    def test_artifact_drift(self):
        from unittest.mock import patch
        with patch("website_promote.read", side_effect=["a","a","b","c"]):
            with self.assertRaisesRegex(ValueError, "artifact mismatch"):
                verify_artifacts(".", {"unixteletype": NEW})

    def test_exact_trusted_checks(self):
        self.assertTrue(approved(status(), NEW))
        for bad in [status("pending"), status("failure"), status(login="someone"), status(rev=OLD)]:
            self.assertFalse(approved(bad, NEW))
        self.assertFalse(approved({"sha":NEW,"statuses":status()["statuses"][:1]},NEW))
        missing = status()
        missing["statuses"][0]["creator"] = None
        self.assertFalse(approved(missing, NEW))
        stale = status()
        stale["statuses"].insert(0, status("failure")["statuses"][0])
        self.assertFalse(approved(stale, NEW))
    def test_rewrite_only_named_exact_pin(self):
        other=f'url = "github:unixteletype/drummemory/{OLD}";'
        self.assertEqual(rewrite_pins(source+other,{"unixteletype":NEW}),source.replace(OLD,NEW)+other)
        for bad in [{"nixos":NEW},{"unixteletype":"main"}]:
            with self.assertRaises(ValueError): rewrite_pins(source,bad)
    def test_lock_rejects_unrelated_dependency(self):
        before, after=lock(OLD),lock(NEW)
        validate_lock(before,after,{"unixteletype":NEW})
        changed=copy.deepcopy(after); changed["nodes"]["nixpkgs"]["locked"]["rev"]=NEW
        with self.assertRaises(ValueError): validate_lock(before,changed,{"unixteletype":NEW})
    def test_lock_rejects_new_transitive_input_and_wrong_rev(self):
        before, after=lock(OLD),lock(NEW)
        after["nodes"]["unixteletype"]["inputs"]["extra"]="nixpkgs"
        with self.assertRaises(ValueError): validate_lock(before,after,{"unixteletype":NEW})
        with self.assertRaises(ValueError): validate_lock(before,lock(OLD),{"unixteletype":NEW})

if __name__ == "__main__": unittest.main()
