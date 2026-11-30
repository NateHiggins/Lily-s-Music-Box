"""The golden lineage check accepts one handed-on campaign and refuses a broken chain."""
from pathlib import Path
import json
import subprocess
import sys
import tempfile
import unittest

TOOL = Path(__file__).resolve().parents[1] / "check_golden_lineage.py"


def _write(root: Path, stage: str, body: dict) -> None:
    folder = root / stage
    folder.mkdir()
    contract = {"schema_version": 2, "evidence_kind": "runtime_contract", "human_pacing": False,
                "lineage": "seed", "contracts": {stage: {"passed": True}}}
    contract.update(body)
    (folder / f"{stage}.runtime.json").write_text(json.dumps(contract), encoding="utf-8")


def _chain(root: Path, left_input: str = "c") -> None:
    _write(root, "golden_opening", {"input_save_sha256": "", "output_save_sha256": "a"})
    _write(root, "golden_middle", {"input_save_sha256": "a", "output_save_sha256": "b", "input_lineage": "seed"})
    _write(root, "golden_late", {"input_save_sha256": "b", "output_save_sha256": "d", "input_lineage": "seed"})
    _write(root, "golden_finished", {"input_save_sha256": "d", "output_save_sha256": "e",
                                     "choice_checkpoint_sha256": "c", "input_lineage": "seed"})
    _write(root, "golden_left", {"input_save_sha256": left_input, "output_save_sha256": "f", "input_lineage": "seed"})


def _run(root: Path) -> int:
    return subprocess.run([sys.executable, str(TOOL), str(root)], capture_output=True, text=True).returncode


class GoldenLineageTests(unittest.TestCase):
    def test_one_handed_on_campaign_passes(self):
        with tempfile.TemporaryDirectory() as folder:
            _chain(Path(folder))
            self.assertEqual(_run(Path(folder)), 0)

    def test_left_from_another_save_fails(self):
        with tempfile.TemporaryDirectory() as folder:
            _chain(Path(folder), left_input="e")
            self.assertEqual(_run(Path(folder)), 1)

    def test_another_campaign_fails(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            _chain(root)
            path = root / "golden_late" / "golden_late.runtime.json"
            data = json.loads(path.read_text(encoding="utf-8"))
            data["lineage"] = "other"
            path.write_text(json.dumps(data), encoding="utf-8")
            self.assertEqual(_run(root), 1)


if __name__ == "__main__":
    unittest.main()
