"""tools/lane_reuse.py: lane claims, the checkout choice and the exact-input receipt match."""
from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
import lane_reuse as lr  # noqa: E402


def checkout(path, **over):
    base = {"path": path, "path_length": len(path), "pin": "match", "game_files_to_switch": 10, "unavailable": []}
    base.update(over)
    return base


class ClaimTests(unittest.TestCase):
    def test_holder_and_live_waiters_claim_their_worktrees(self):
        with tempfile.TemporaryDirectory() as tmp:
            state = Path(tmp)
            (state / "waiters").mkdir()
            (state / "lane_holder.json").write_text(json.dumps({"pid": 1, "worktree": "C:\\ov\\a", "scene": ""}))
            (state / "waiters" / "2.json").write_text(json.dumps({"pid": 2, "worktree": "C:/ov/b", "scene": "x"}))
            (state / "waiters" / "3.json").write_text(json.dumps({"pid": 3, "worktree": "C:/ov/c", "scene": "y"}))
            (state / "waiters" / "bad.json").write_text("{")
            claims = lr.lane_claims(state, alive=lambda pid: pid == 2)
            self.assertIn(lr._norm("C:/ov/a"), claims)  # the holder counts whatever its pid
            self.assertIn(lr._norm("C:/ov/b"), claims)
            self.assertNotIn(lr._norm("C:/ov/c"), claims)  # a stale waiter does not


class LastUseTests(unittest.TestCase):
    def test_latest_run_per_worktree(self):
        with tempfile.TemporaryDirectory() as tmp:
            state = Path(tmp)
            rows = [{"worktree": "C:\\ov\\a", "started_utc": "2026-12-06T01:00:00Z"},
                    {"worktree": "C:/ov/a", "started_utc": "2026-12-06T03:00:00Z"},
                    {"worktree": "C:/ov/b", "started_utc": "2026-12-05T03:00:00Z"}]
            (state / "run_history.jsonl").write_text("\n".join(json.dumps(r) for r in rows) + "\n{bad\n")
            used = lr.last_lane_use(state)
            self.assertEqual(used[lr._norm("C:/ov/a")], "2026-12-06T03:00:00Z")
            self.assertEqual(used[lr._norm("C:/ov/b")], "2026-12-05T03:00:00Z")
            self.assertEqual(lr.last_lane_use(state / "absent"), {})


class CandidateTests(unittest.TestCase):
    def test_prefers_pinned_then_fewest_files_then_short_path(self):
        rows = [checkout("C:/ov/far", game_files_to_switch=50),
                checkout("C:/ov/unpinned", pin="missing", game_files_to_switch=1),
                checkout("C:/ov/near", game_files_to_switch=5),
                checkout("C:/ov/n2", game_files_to_switch=5),
                checkout("C:/ov/busy", game_files_to_switch=0, unavailable=["in lane use"])]
        self.assertEqual([r["path"] for r in lr.candidates(rows)], ["C:/ov/n2", "C:/ov/near", "C:/ov/far", "C:/ov/unpinned"])

    def test_nothing_available(self):
        self.assertEqual(lr.candidates([checkout("C:/ov/x", unavailable=["on a branch"])]), [])


class ReceiptTests(unittest.TestCase):
    def write(self, folder, name, scene="res://tests/A.tscn", exit_code=0, timed_out=False, test="t1", inputs="r1"):
        receipt = {"scene": scene, "runner": "long", "windowed": True,
                   "execution": {"exit_code": exit_code, "timed_out": timed_out, "finished_utc": name, "elapsed_s": 10},
                   "source": {"repository_head": "abc", "test_sha256": test, "runtime_inputs_sha256": inputs},
                   "log": {"pass_lines": 1}}
        (folder / f"{name}.log.receipt.json").write_text(json.dumps(receipt))

    def test_only_passing_receipts_on_identical_inputs_match(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            nested = root / "case" / "logs"
            nested.mkdir(parents=True)
            self.write(nested, "2026-12-05-good")
            self.write(root, "2026-12-06-good")
            self.write(root, "failed", exit_code=1)
            self.write(root, "killed", exit_code=0, timed_out=True)
            self.write(root, "other-scene", scene="res://tests/B.tscn")
            self.write(root, "old-test", test="t0")
            self.write(root, "old-inputs", inputs="r0")
            (root / "broken.receipt.json").write_text("{")
            pruned = root / "frames"
            pruned.mkdir()
            self.write(pruned, "2026-12-07-in-a-frame-folder")
            with mock.patch.object(lr.run_receipt, "scene_test_script", return_value=str(root / "a.gd")), \
                    mock.patch.object(lr.run_receipt, "sha256_file", return_value="t1"), \
                    mock.patch.object(lr.run_receipt, "runtime_inputs_sha256", return_value="r1"), \
                    mock.patch.object(Path, "is_file", return_value=True):
                want, found = lr.receipts("res://tests/A.tscn", root, [root, root / "missing"], days=14)
            self.assertEqual(want, {"test_sha256": "t1", "runtime_inputs_sha256": "r1"})
            self.assertEqual([Path(r["receipt"]).name for r in found],
                             ["2026-12-06-good.log.receipt.json", "2026-12-05-good.log.receipt.json"])


class WorktreeListTests(unittest.TestCase):
    def test_porcelain_parse(self):
        text = ("worktree C:/ov/a\nHEAD 1111\nbranch refs/heads/x\n\n"
                "worktree C:/ov/b\nHEAD 2222\ndetached\nlocked\n\n")
        with mock.patch.object(lr, "_git", return_value=text):
            trees = lr.worktrees(Path("."))
        self.assertEqual([t["worktree"] for t in trees], ["C:/ov/a", "C:/ov/b"])
        self.assertEqual(trees[0]["branch"], "refs/heads/x")
        self.assertTrue(trees[1]["locked"])


if __name__ == "__main__":
    unittest.main()
