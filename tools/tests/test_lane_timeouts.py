"""tools/lane_timeouts.py: ceilings from a private run history, never the live one."""
from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
import lane_timeouts as lt  # noqa: E402


def row(scene, seconds, exit=0, runner="long", windowed=False, host="this-pc"):
    return {"scene": scene, "runner": runner, "windowed": windowed, "host": host, "seconds": seconds, "exit": exit}


class CeilingTests(unittest.TestCase):
    def test_p95_times_factor_within_runner_bounds(self):
        rows = [row("res://tests/A.tscn", s) for s in (100, 110, 120, 130, 400)]
        # nearest-rank p95 of five is the largest: 400 * 1.5
        self.assertEqual(lt.resolve(rows, "res://tests/A.tscn", "long", False), 600)

    def test_floor_and_cap(self):
        quick = [row("res://tests/Q.tscn", 5) for _ in range(5)]
        self.assertEqual(lt.resolve(quick, "res://tests/Q.tscn", "long", False), 180)
        self.assertEqual(lt.resolve([dict(r, runner="serial") for r in quick], "res://tests/Q.tscn", "serial", False), 60)
        slow = [row("res://tests/S.tscn", 1400) for _ in range(5)]
        self.assertEqual(lt.resolve(slow, "res://tests/S.tscn", "long", False), 1500)

    def test_thin_history_gives_no_answer(self):
        rows = [row("res://tests/T.tscn", 100), row("res://tests/T.tscn", 100)]
        self.assertIsNone(lt.resolve(rows, "res://tests/T.tscn", "long", False))

    def test_only_local_passing_runs_of_the_same_key_count(self):
        scene = "res://tests/K.tscn"
        rows = [row(scene, 100) for _ in range(3)]
        rows += [row(scene, 1400, exit=124), row(scene, 1400, exit=1), row(scene, 1400, host="Optimus"),
                 row(scene, 1400, windowed=True), row(scene, 1400, runner="serial")]
        self.assertEqual(lt.resolve(rows, scene, "long", False), 180)

    def test_window_keeps_the_most_recent_runs(self):
        scene = "res://tests/W.tscn"
        rows = [row(scene, 1000) for _ in range(10)] + [row(scene, 100) for _ in range(lt.WINDOW)]
        self.assertEqual(lt.resolve(rows, scene, "long", False), 180)

    def test_non_scene_jobs_never_resolve(self):
        rows = [row(s, 100, runner="serial") for s in ("", "voice production a 4 clips", "recipe:gate") for _ in range(5)]
        for scene in ("", "voice production a 4 clips", "recipe:gate"):
            self.assertIsNone(lt.resolve(rows, scene, "serial", False))
        self.assertEqual(lt.suggest(rows), [])

    def test_nonfinite_and_nonpositive_timings_are_discarded(self):
        scene = "res://tests/N.tscn"
        bad = [row(scene, s) for s in ("Infinity", float("inf"), float("nan"), "-Infinity", 0, -5, "abc", None)]
        self.assertIsNone(lt.resolve(bad + [row(scene, 100)] * 2, scene, "long", False))  # two real runs: thin
        self.assertEqual(lt.resolve(bad + [row(scene, 200)] * 3, scene, "long", False), 300)
        kills = [row(scene, s, exit=124) for s in ("Infinity", float("nan"), -1)]
        (entry,) = lt.suggest(bad + [row(scene, 200)] * 3 + kills)
        self.assertEqual((entry["kills"], entry["kill_minutes_saved"]), (3, 0.0))

    def test_suggest_counts_kills_it_would_shorten(self):
        scene = "res://tests/H.tscn"
        rows = [row(scene, 200) for _ in range(4)] + [row(scene, 1500, exit=124)]
        (entry,) = lt.suggest(rows)
        self.assertEqual(entry["ceiling_s"], 300)
        self.assertEqual(entry["kills"], 1)
        self.assertEqual(entry["kill_minutes_saved"], 20.0)


class CommandLineTests(unittest.TestCase):
    def run_tool(self, history, *args):
        return subprocess.run([sys.executable, str(TOOLS / "lane_timeouts.py"), "--history", str(history), *args],
                              capture_output=True, text=True)

    def test_resolve_prints_seconds_or_exits_3(self):
        with tempfile.TemporaryDirectory() as tmp:
            history = Path(tmp) / "run_history.jsonl"
            lines = [row("res://tests/R.tscn", 300, windowed=True) for _ in range(3)]
            # a BOM, a blank line and a malformed line are tolerated, as lane.ps1 may write any of them
            history.write_text("﻿" + "\n".join(json.dumps(l) for l in lines) + "\n\nnot json\n", encoding="utf-8")
            done = self.run_tool(history, "resolve", "--scene", "res://tests/R.tscn", "--runner", "long", "--windowed")
            self.assertEqual((done.returncode, done.stdout.strip()), (0, "450"))
            thin = self.run_tool(history, "resolve", "--scene", "res://tests/R.tscn", "--runner", "long")
            self.assertEqual((thin.returncode, thin.stdout.strip()), (3, ""))
            missing = self.run_tool(Path(tmp) / "absent.jsonl", "resolve", "--scene", "res://tests/R.tscn")
            self.assertEqual(missing.returncode, 3)

    def test_suggest_survives_infinite_rows(self):
        with tempfile.TemporaryDirectory() as tmp:
            history = Path(tmp) / "run_history.jsonl"
            good = [json.dumps(row("res://tests/I.tscn", 100)) for _ in range(3)]
            history.write_text("\n".join(good + ['{"scene": "res://tests/I.tscn", "runner": "long", "seconds": Infinity, "exit": 0}',
                                                 '{"scene": "res://tests/I.tscn", "runner": "long", "seconds": "Infinity", "exit": 124}']),
                               encoding="utf-8")
            done = self.run_tool(history, "suggest")
            self.assertEqual(done.returncode, 0, done.stderr)
            self.assertIn("res://tests/I.tscn", done.stdout)


if __name__ == "__main__":
    unittest.main()
