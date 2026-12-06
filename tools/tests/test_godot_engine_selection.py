"""The lane resolves the selected Godot binary and verifies configured pins."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


def install_runner(checkout):
    tools = checkout / "tools"
    tools.mkdir()
    shutil.copy2(ROOT / "tools/lane_common.ps1", tools / "lane_common.ps1")
    script = checkout / "resolve.ps1"
    common = str(tools / "lane_common.ps1").replace("'", "''")
    script.write_text(f"$ErrorActionPreference='Stop'\n. '{common}'\nResolve-OrisonGodot\n",
                      encoding="utf-8")
    return script


def pin_engine(checkout):
    renderer = checkout / "engine.exe"
    console = checkout / "engine.console.exe"
    renderer.write_bytes(b"engine")
    console.write_bytes(b"wrapper")
    hashes = {str(binary): hashlib.sha256(binary.read_bytes()).hexdigest()
              for binary in (renderer, console)}
    (checkout / ".godot-engine.json").write_text(
        json.dumps({"path": str(console), "sha256": hashes[str(console)], "binaries": hashes}),
        encoding="utf-8")
    return renderer, console


def resolve(script, override=None):
    environment = os.environ.copy()
    environment.pop("ORISON_GODOT_EXE", None)
    if override:
        environment["ORISON_GODOT_EXE"] = str(override)
    return subprocess.run(["pwsh", "-NoProfile", "-File", str(script)], env=environment,
                          capture_output=True, text=True)


class EngineSelection(unittest.TestCase):
    def test_both_engine_and_console_are_hash_bound(self):
        with tempfile.TemporaryDirectory() as temp:
            checkout = Path(temp)
            script = install_runner(checkout)
            renderer, console = pin_engine(checkout)
            good = resolve(script)
            self.assertEqual(good.returncode, 0, good.stderr)
            self.assertEqual(Path(good.stdout.strip()), console)

            renderer.write_bytes(b"tampered engine")
            bad = resolve(script)
            self.assertNotEqual(bad.returncode, 0)
            self.assertIn("hash mismatch", bad.stderr)

    def test_linked_worktree_inherits_the_shared_checkout_pin(self):
        with tempfile.TemporaryDirectory() as temp:
            canonical = Path(temp) / "canonical checkout"
            linked = Path(temp) / "linked checkout"
            canonical.mkdir()
            subprocess.run(["git", "-C", str(canonical), "init", "-q"], check=True)
            subprocess.run(["git", "-C", str(canonical), "-c", "user.name=Engine Test",
                            "-c", "user.email=engine@example.invalid", "commit", "-qm", "fixture",
                            "--allow-empty"], check=True)
            subprocess.run(["git", "-C", str(canonical), "worktree", "add", "-qd", str(linked), "HEAD"],
                           check=True)
            script = install_runner(linked)
            shared_renderer, shared_console = pin_engine(canonical)

            inherited = resolve(script)
            self.assertEqual(inherited.returncode, 0, inherited.stderr)
            self.assertEqual(Path(inherited.stdout.strip()), shared_console)

            shared_renderer.write_bytes(b"tampered inherited binary")
            changed = resolve(script)
            self.assertNotEqual(changed.returncode, 0)
            self.assertIn("hash mismatch", changed.stderr)

            _, local_console = pin_engine(linked)
            local = resolve(script)
            self.assertEqual(local.returncode, 0, local.stderr)
            self.assertEqual(Path(local.stdout.strip()), local_console)

            explicit = resolve(script, shared_console)
            self.assertEqual(explicit.returncode, 0, explicit.stderr)
            self.assertEqual(Path(explicit.stdout.strip()), shared_console)


if __name__ == "__main__":
    unittest.main()
