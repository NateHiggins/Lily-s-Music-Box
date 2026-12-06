"""The V2 performance matrix judges honestly and fails closed."""
from pathlib import Path
import copy
import json
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import v2_performance_matrix as matrix  # noqa: E402


def station(name: str, median: float = 9.0, p95: float = 12.0) -> dict:
    heading = {"yaw_degrees": 0.0, "frames": 120, "wall_ms_median": median, "wall_ms_p95": p95,
               "wall_ms_max": p95 + 3.0, "render_cpu_ms_median": 2.0, "render_gpu_ms_median": 5.0,
               "draw_calls": 2400, "primitives": 900000, "objects": 3000}
    return {"name": name, "valid": True, "frame": "building", "position": [0, 0, 0], "drift_m": 0.02,
            "room": "ROOM", "passage_residency": "DORMANT", "worst_heading": heading,
            "headings": [heading], "memory": {"video_bytes": 3_000_000_000}}


def samples() -> dict:
    return {"schema": matrix.SAMPLES_SCHEMA, "display_server": "windows", "vsync": False,
            "resolution": [1920, 1080], "failures": [],
            "startup": {"startup_ms": 21000.0, "startup_wall_ms": 21500.0},
            "stations": [station(name) for name in matrix.REQUIRED_STATIONS]}


def run_receipt() -> dict:
    return {"scene": "res://tests/V2PerformanceMatrix.tscn", "runner": "long", "windowed": True,
            "execution": {"exit_code": 0, "completed": True, "timed_out": False, "elapsed_s": 200.0},
            "source": {"repository_head": "a" * 40, "repository_tree": "b" * 40, "dirty_paths": 0}}


class Judge(unittest.TestCase):
    def test_a_measurement_within_budget_has_no_defects(self):
        verdict = matrix.judge(samples())
        self.assertEqual(verdict["defects"], [])
        self.assertEqual(len(verdict["rows"]), len(matrix.REQUIRED_STATIONS))
        self.assertEqual(verdict["worst"]["frame_ms_median"], 9.0)

    def test_a_station_over_the_frame_budget_is_a_defect(self):
        data = samples()
        data["stations"][1] = station(matrix.REQUIRED_STATIONS[1], median=36.4, p95=44.0)
        verdict = matrix.judge(data)
        self.assertEqual(len(verdict["defects"]), 1)
        self.assertIn("over budget: " + matrix.REQUIRED_STATIONS[1], verdict["defects"][0])
        self.assertTrue([row for row in verdict["rows"] if row["over_budget"]])

    def test_an_unruled_mark_is_a_note_and_never_a_defect(self):
        data = samples()
        data["stations"][0] = station(matrix.REQUIRED_STATIONS[0], median=12.0, p95=60.0)
        verdict = matrix.judge(data)
        self.assertEqual(verdict["defects"], [])
        self.assertEqual(len(verdict["notes"]), 1)

    def test_the_ruled_budget_is_thirty_and_sixty_is_only_noted(self):
        self.assertEqual(matrix.BUDGETS["frame_ms_median"]["limit"], 33.3)
        self.assertIn("v2_frame_target_20261113", matrix.BUDGETS["frame_ms_median"]["source"])
        data = samples()
        data["stations"][0] = station(matrix.REQUIRED_STATIONS[0], median=24.0, p95=30.0)
        verdict = matrix.judge(data)
        self.assertEqual(verdict["defects"], [])
        self.assertIn("short of the later target", verdict["notes"][0])

    def test_what_cannot_be_trusted_fails_closed(self):
        cases = {
            "headless": lambda d: d.update(display_server="headless"),
            "vsync": lambda d: d.update(vsync=True),
            "missing station": lambda d: d["stations"].pop(),
            "invalid station": lambda d: d["stations"][0].update(valid=False),
            "few frames": lambda d: d["stations"][0]["worst_heading"].update(frames=10),
            "drifted": lambda d: d["stations"][0].update(drift_m=4.0),
            "test failure": lambda d: d["failures"].append("the V2 world did not start"),
            "no startup": lambda d: d["startup"].update(startup_ms=0.0),
            "schema": lambda d: d.update(schema="something else"),
        }
        for label, damage in cases.items():
            with self.subTest(label):
                data = copy.deepcopy(samples())
                damage(data)
                self.assertTrue(matrix.judge(data)["defects"], label)


CLEAN = {"head": "a" * 40, "content_changed": [], "untracked_game_paths": []}
PIN = {"base": "4.7.1-stable", "sha256": "d" * 64, "path": "C:/engine/godot.console.exe",
       "binaries": {"C:/engine/godot.exe": "e" * 64}}


class Receipt(unittest.TestCase):
    def write(self, folder: Path, data: dict, run: dict, checkout: dict | None = None,
              pinned: bool = False) -> Path:
        (folder / "samples.json").write_text(json.dumps(data), encoding="utf-8")
        (folder / "run.json").write_text(json.dumps(run), encoding="utf-8")
        if pinned:
            (folder / matrix.ENGINE_PIN).write_text(json.dumps(PIN), encoding="utf-8")
        out = folder / "receipt.json"
        # The machine's own pin, if any, must not decide a fixture.
        with patch.object(matrix, "checkout_facts", return_value=checkout or CLEAN),                 patch.object(matrix, "ROOT", folder):
            self.code = matrix.admit(folder / "samples.json", folder / "run.json", out, folder)
        return out

    def test_admit_then_check_agree(self):
        with tempfile.TemporaryDirectory() as temp:
            out = self.write(Path(temp), samples(), run_receipt())
            self.assertEqual(self.code, 0)
            receipt = json.loads(out.read_text(encoding="utf-8"))
            self.assertEqual(receipt["result"], "PASS")
            self.assertEqual(receipt["commit"], "a" * 40)
            self.assertNotIn("computer_name", json.dumps(receipt))
            self.assertEqual(matrix.check(out, True), 0)

    def test_a_checkout_that_is_not_its_commit_is_not_admitted_clean(self):
        for label, checkout in {
            "changed": dict(CLEAN, content_changed=["game/scripts/a.gd"]),
            "untracked": dict(CLEAN, untracked_game_paths=["game/scripts/b.gd"]),
            "another commit": dict(CLEAN, head="c" * 40),
        }.items():
            with self.subTest(label), tempfile.TemporaryDirectory() as temp:
                out = self.write(Path(temp), samples(), run_receipt(), checkout)
                self.assertEqual(self.code, 1)
                self.assertEqual(matrix.check(out, True), 1)

    def test_an_unexamined_checkout_is_a_defect(self):
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp)
            (folder / "samples.json").write_text(json.dumps(samples()), encoding="utf-8")
            (folder / "run.json").write_text(json.dumps(run_receipt()), encoding="utf-8")
            self.assertEqual(matrix.admit(folder / "samples.json", folder / "run.json", folder / "r.json"), 1)

    def test_line_ending_noise_in_the_lane_count_does_not_fail_a_clean_checkout(self):
        with tempfile.TemporaryDirectory() as temp:
            run = run_receipt()
            run["source"]["dirty_paths"] = 2000
            self.write(Path(temp), samples(), run)
            self.assertEqual(self.code, 0)

    def test_a_failed_run_is_not_admitted_clean(self):
        for label, damage in {
            "failed": lambda r: r["execution"].update(exit_code=1),
            "timed out": lambda r: r["execution"].update(timed_out=True),
            "another scene": lambda r: r.update(scene="res://tests/Other.tscn"),
        }.items():
            with self.subTest(label), tempfile.TemporaryDirectory() as temp:
                run = run_receipt()
                damage(run)
                out = self.write(Path(temp), samples(), run)
                self.assertEqual(self.code, 1)
                self.assertEqual(matrix.check(out, True), 1)

    def test_pinned_measurements_require_the_actual_engine_hash(self):
        cases = [
            ("stock", "4.7.1-stable (official)", "a" * 64, 1),
            ("other custom", "4.7.1-stable (custom_build)", "f" * 64, 1),
            ("missing hash", "4.7.1-stable (custom_build)", "", 1),
            ("pinned launcher", "4.7.1-stable (custom_build)", "d" * 64, 0),
            ("pinned engine", "4.7.1-stable (custom_build)", "e" * 64, 0),
        ]
        for label, engine, digest, code in cases:
            with self.subTest(label), tempfile.TemporaryDirectory() as temp:
                data = samples()
                data.update(engine=engine, engine_sha256=digest)
                out = self.write(Path(temp), data, run_receipt(), pinned=True)
                self.assertEqual(self.code, code)
                receipt = json.loads(out.read_text(encoding="utf-8"))
                self.assertEqual(receipt["engine"]["pin"]["sha256"], "d" * 64)
                self.assertEqual(receipt["engine"]["measured_sha256"], digest)
                self.assertNotIn("C:/engine", json.dumps(receipt["engine"]))
                self.assertEqual(matrix.check(out, True), code)
                if code:
                    self.assertTrue(any("pinned engine" in line for line in receipt["defects"]))

    def test_linked_checkout_uses_its_shared_pin_unless_it_has_its_own(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            linked = root / "linked"
            linked.mkdir()
            (linked / ".git").write_text("gitdir: example", encoding="utf-8")
            common = root / "canonical" / ".git"
            shared_pin = common.parent / matrix.ENGINE_PIN
            common.mkdir(parents=True)
            shared_pin.write_text(json.dumps(PIN), encoding="utf-8")
            with patch.object(matrix.subprocess, "run") as git:
                git.return_value.returncode = 0
                git.return_value.stdout = str(common) + "\n"
                self.assertEqual(matrix.engine_pin_path(linked), shared_pin)
                inherited = matrix.engine_facts({"engine_sha256": "e" * 64}, matrix.engine_pin_path(linked))
                self.assertEqual(matrix._engine_defects(inherited), [])
                local_pin = linked / matrix.ENGINE_PIN
                local_pin.write_text(json.dumps(PIN), encoding="utf-8")
                git.reset_mock()
                self.assertEqual(matrix.engine_pin_path(linked), local_pin)
                git.assert_not_called()

    def test_checked_receipt_agrees_with_the_sample_engine_hash(self):
        for field in ("different sample hash", "missing sample hash", "missing receipt hash"):
            with self.subTest(field), tempfile.TemporaryDirectory() as temp:
                data = samples()
                data.update(engine="4.7.1-stable (custom_build)", engine_sha256="d" * 64)
                out = self.write(Path(temp), data, run_receipt(), pinned=True)
                self.assertEqual(self.code, 0)
                receipt = json.loads(out.read_text(encoding="utf-8"))
                if field == "different sample hash":
                    receipt["samples"]["engine_sha256"] = "f" * 64
                elif field == "missing sample hash":
                    del receipt["samples"]["engine_sha256"]
                else:
                    del receipt["engine"]["measured_sha256"]
                out.write_text(json.dumps(receipt), encoding="utf-8")
                self.assertEqual(matrix.check(out, True), 1)

    def test_a_legacy_pinned_receipt_can_still_be_checked(self):
        with tempfile.TemporaryDirectory() as temp:
            data = samples()
            data.update(engine="4.7.1-stable (custom_build)", engine_sha256="d" * 64)
            out = self.write(Path(temp), data, run_receipt(), pinned=True)
            receipt = json.loads(out.read_text(encoding="utf-8"))
            del receipt["engine"]["measured_sha256"]
            del receipt["samples"]["engine_sha256"]
            out.write_text(json.dumps(receipt), encoding="utf-8")
            self.assertEqual(matrix.check(out, True), 0)

    def test_an_unpinned_machine_or_an_older_receipt_is_not_held_to_a_pin(self):
        with tempfile.TemporaryDirectory() as temp:
            data = samples()
            data["engine"] = "4.7.1-stable (official)"
            out = self.write(Path(temp), data, run_receipt())
            self.assertEqual(self.code, 0)
            receipt = json.loads(out.read_text(encoding="utf-8"))
            self.assertIsNone(receipt["engine"]["pin"])
            del receipt["engine"]
            out.write_text(json.dumps(receipt), encoding="utf-8")
            self.assertEqual(matrix.check(out, True), 0)

    def test_no_receipt_is_incomplete_not_a_pass(self):
        with tempfile.TemporaryDirectory() as temp:
            self.assertEqual(matrix.check(Path(temp) / "absent.json", True), 2)

    def test_the_station_table_in_the_test_covers_the_required_set(self):
        source = (ROOT / "game/tests/v2_performance_matrix.gd").read_text(encoding="utf-8")
        for name in matrix.REQUIRED_STATIONS:
            self.assertIn('"name": "%s"' % name, source)


if __name__ == "__main__":
    unittest.main()
