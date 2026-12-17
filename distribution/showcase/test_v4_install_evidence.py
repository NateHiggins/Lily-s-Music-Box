"""Negative checks for the Windows release evidence. No game or installer needed."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

from audit_v4_installed_runs import verify_install_evidence


class WindowsEvidence(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.site = Path(folder.name)
        self.files = {"Orison.pck": "a" * 64, "Orison.exe": "b" * 64}
        self.install = self.site / "clean-install"
        self.install.mkdir()
        for name in [*self.files, "unins000.dat", "unins000.exe"]:
            (self.install / name).touch()
        setup = self.site / "sample.bin"
        setup.write_bytes(b"fixture")
        token = hashlib.sha256(setup.read_bytes()).hexdigest()
        self.fresh = dict(setup=str(setup), sha256=token, version="4.0 Preview 132", profile_files=5)
        self.write("setup", dict(setup=str(setup), bytes=7, sha256=token))
        self.write("observer/client", dict(release=self.fresh["version"], files=self.files, installer_sha256=token))
        self.write("standalone-check", dict(
            passed=True, issues=[], client_files=len(self.files), installer_checked=True,
            shortcut_checked=True, installer_version=self.fresh["version"], release=self.fresh["version"],
            installer_sha256=token.upper(), manifest_sha256=hashlib.sha256(
                (self.site / "observer/client.json").read_bytes()).hexdigest().upper()))
        self.write("normal-launch/result", dict(exit=0, script_override=False, mode=0,
                                                cases=0, frames=433, ready_ms=50, exit_ms=60))

        profile = "normal-launch/profile/OrisonV4Private/"
        self.write(profile + "first_visit", dict(ready_ms=50, events=[dict(elapsed_ms=0, state=dict(mode=0, cases=0))]))
        self.write(profile + "visit_log", dict(roof=dict(frames=433)))

    def write(self, name, obj):
        path = self.site / (name + ".json")
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(obj), encoding="utf-8")

    def verify(self):
        return verify_install_evidence(self.site, 132, self.fresh, self.files, self.files["Orison.pck"])

    def test_consistent_records(self):
        self.assertEqual(self.verify()["normal_ready_ms"], 50)

    def test_missing_or_wrong_proof(self):
        for name, edits in [
            ("setup", {"bytes": 6}), ("setup", {"sha256": "0" * 64}),
            ("observer/client", {"files": {}}), ("observer/client", {"release": "4.0 Preview 131"}),
            ("standalone-check", {"shortcut_checked": False}),
            ("standalone-check", {"installer_checked": False}),
            ("standalone-check", {"installer_sha256": "f" * 64}),
            ("standalone-check", {"manifest_sha256": "f" * 64}),
            ("standalone-check", {"client_files": 1}),
            ("standalone-check", {"issues": ["different shortcut"]}),
            ("normal-launch/result", {"script_override": True}),
            ("normal-launch/result", {"cases": 2}),
            ("normal-launch/result", {"ready_ms": 0}),
            ("normal-launch/result", {"ready_ms": 45}),
            ("normal-launch/result", {"frames": 235}),
            ("normal-launch/profile/OrisonV4Private/first_visit", {"events": []}),
        ]:
            with self.subTest(name=name, edits=edits):
                old = json.loads((self.site / (name + ".json")).read_bytes())
                self.write(name, old | edits)
                with self.assertRaises(ValueError):
                    self.verify()
                self.write(name, old)

    def test_extra_client_content(self):
        (self.install / "unlisted.pck").touch()
        with self.assertRaisesRegex(ValueError, "unexpected client"):
            self.verify()


if __name__ == "__main__":
    unittest.main()
