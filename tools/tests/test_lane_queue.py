"""The lane is first come, first served: real brokers, on a private mutex and state dir."""
from __future__ import annotations

import ctypes
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import time
import unittest

TOOLS = pathlib.Path(__file__).resolve().parents[1]
BROKERS = 5


class LaneQueueTests(unittest.TestCase):
    def setUp(self):
        self._dir = tempfile.TemporaryDirectory()
        self.state = pathlib.Path(self._dir.name)
        self.env = dict(os.environ, LOCALAPPDATA=str(self.state),
                        ORISON_LANE_TEST_MUTEX=f"Local\\OrisonLaneQueueTest{os.getpid()}")
        self.env.pop("ORISON_LANE_BROKER", None)

    def tearDown(self):
        self._dir.cleanup()

    def broker(self, name: str, order: pathlib.Path, hold: float, wait_minutes: float = 2) -> subprocess.Popen:
        code = f"import time,sys;open(sys.argv[1],'a').write({name!r}+chr(10));time.sleep({hold})"
        runs = self.state / f"{name}.json"
        runs.write_text(json.dumps([{"gpu": [sys.executable, "-c", code, str(order)], "scene": name,
                                     "log": str(self.state / f"{name}.log"), "timeout": 60}]), encoding="utf8")
        return subprocess.Popen(["pwsh", "-NoProfile", "-File", str(TOOLS / "lane.ps1"), "batch", "-BatchFile", str(runs),
                                 "-WaitMinutes", str(wait_minutes)], env=self.env,
                                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def has_started(self, name: str, order: pathlib.Path) -> bool:
        if order.exists() and name in order.read_text():
            return True
        for record in (self.state / "Orison/waiters").glob("*.json"):
            try:
                if json.loads(record.read_text(encoding="utf-8-sig"))["scene"] == name:
                    return True
            except (ValueError, OSError):
                pass
        return False

    def test_brokers_run_in_the_order_they_queued(self):
        order = self.state / "order.txt"
        names = [f"run{i}" for i in range(BROKERS)]
        brokers = []
        for i, name in enumerate(names):
            brokers.append(self.broker(name, order, hold=12 if i == 0 else 0.5))
            deadline = time.monotonic() + 30
            # Each one is running or on the queue, and the next stamps a later second.
            while not self.has_started(name, order):
                self.assertLess(time.monotonic(), deadline)
                time.sleep(0.05)
            time.sleep(1.1)
        for broker in brokers:
            self.assertEqual(broker.wait(120), 0)
        self.assertEqual(order.read_text().split(), names)

    def batch(self, name: str, order: pathlib.Path, scenes: list[str], hold: float = 0.2) -> tuple[subprocess.Popen, pathlib.Path]:
        runs = self.state / f"{name}.json"
        runs.write_text(json.dumps([
            {"gpu": [sys.executable, "-c", f"import time,sys;open(sys.argv[1],'a').write({s!r}+chr(10));time.sleep({hold})",
                     str(order)], "scene": s, "log": str(self.state / f"{s}.log"), "timeout": 60} for s in scenes]),
            encoding="utf8")
        broker = subprocess.Popen(["pwsh", "-NoProfile", "-File", str(TOOLS / "lane.ps1"), "batch", "-BatchFile", str(runs),
                                   "-WaitMinutes", "2"], env=self.env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return broker, runs

    def waiter_record(self, pid: int, timeout: float = 30) -> dict:
        path = self.state / "Orison/waiters" / f"{pid}.json"
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            try:
                return json.loads(path.read_text(encoding="utf-8-sig"))
            except (OSError, ValueError):
                time.sleep(0.05)
        self.fail(f"no waiter record for {pid}")

    def test_waiter_record_lists_each_run_of_its_batch(self):
        order = self.state / "order.txt"
        first = self.broker("holder", order, hold=6)
        while not (order.exists() and "holder" in order.read_text()):
            time.sleep(0.05)
        second, runs = self.batch("second", order, ["alpha", "beta", "gamma"])
        record = self.waiter_record(second.pid)
        self.assertEqual([r["scene"] for r in record["runs"]], ["alpha", "beta", "gamma"])
        self.assertEqual(pathlib.Path(record["batch_file"]), runs.resolve())
        self.assertEqual(first.wait(60), 0)
        self.assertEqual(second.wait(60), 0)

    def test_a_waiting_batch_takes_edits_to_its_runs(self):
        # Omni edits a queued batch's file: skip one run and swap two. The broker rereads it when its turn comes.
        order = self.state / "order.txt"
        first = self.broker("holder", order, hold=6)
        while not (order.exists() and "holder" in order.read_text()):
            time.sleep(0.05)
        second, runs = self.batch("second", order, ["alpha", "beta", "gamma"])
        self.waiter_record(second.pid)
        specs = json.loads(runs.read_text(encoding="utf8"))
        specs[1]["skip"] = True
        specs[0], specs[2] = specs[2], specs[0]
        runs.write_text(json.dumps(specs), encoding="utf8")
        self.assertEqual(first.wait(60), 0)
        self.assertEqual(second.wait(60), 0)
        self.assertEqual(order.read_text().split(), ["holder", "gamma", "alpha"])

    def test_a_broken_edit_falls_back_to_the_queued_runs(self):
        order = self.state / "order.txt"
        first = self.broker("holder", order, hold=6)
        while not (order.exists() and "holder" in order.read_text()):
            time.sleep(0.05)
        second, runs = self.batch("second", order, ["alpha", "beta"])
        self.waiter_record(second.pid)
        runs.write_text("[{not json", encoding="utf8")
        self.assertEqual(first.wait(60), 0)
        self.assertEqual(second.wait(60), 0)
        self.assertEqual(order.read_text().split(), ["holder", "alpha", "beta"])

    def test_a_render_batch_yields_to_a_waiting_test_between_pieces(self):
        # Lily's priorities: tests before renders. A multi-run render batch gives the lane to a waiting
        # test after its current piece, then carries on right behind it.
        order = self.state / "order.txt"
        runs = self.state / "render.json"
        code = "import time,sys;open(sys.argv[1],'a').write(sys.argv[2]+chr(10));time.sleep(float(sys.argv[3]))"
        runs.write_text(json.dumps([
            {"gpu": [sys.executable, "-c", code, str(order), f"piece{i}", "4" if i == 1 else "0.3"],
             "scene": f"comic stock piece {i}", "log": str(self.state / f"piece{i}.log"), "timeout": 60} for i in (1, 2, 3)]),
            encoding="utf8")
        render = subprocess.Popen(["pwsh", "-NoProfile", "-File", str(TOOLS / "lane.ps1"), "batch", "-BatchFile", str(runs),
                                   "-WaitMinutes", "2"], env=self.env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        deadline = time.monotonic() + 30
        while not (order.exists() and "piece1" in order.read_text()):
            self.assertLess(time.monotonic(), deadline)
            time.sleep(0.05)
        test = self.broker("QuickTest", order, hold=0.3)  # "Test" in the name: high priority
        self.assertEqual(render.wait(90), 0)
        self.assertEqual(test.wait(90), 0)
        self.assertEqual(order.read_text().split(), ["piece1", "QuickTest", "piece2", "piece3"])

    def capture_batch(self, order: pathlib.Path, cls: str | None, first_hold: float) -> subprocess.Popen:
        # A two-shot film authored as a res:// scene, optionally stating its class.
        runs = self.state / "film.json"
        code = "import time,sys;open(sys.argv[1],'a').write(sys.argv[2]+chr(10));time.sleep(float(sys.argv[3]))"
        specs = []
        for i in (1, 2):
            spec = {"gpu": [sys.executable, "-c", code, str(order), f"shot{i}", str(first_hold) if i == 1 else "0.3"],
                    "scene": "res://film/ZZFilm.tscn", "log": str(self.state / f"shot{i}.log"), "timeout": 60}
            if cls:
                spec["class"] = cls
            specs.append(spec)
        runs.write_text(json.dumps(specs), encoding="utf8")
        return subprocess.Popen(["pwsh", "-NoProfile", "-File", str(TOOLS / "lane.ps1"), "batch", "-BatchFile", str(runs),
                                 "-WaitMinutes", "2"], env=self.env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def wait_for_line(self, order: pathlib.Path, text: str) -> None:
        deadline = time.monotonic() + 30
        while not (order.exists() and text in order.read_text()):
            self.assertLess(time.monotonic(), deadline)
            time.sleep(0.05)

    def holder_record(self) -> dict:
        return json.loads((self.state / "Orison" / "lane_holder.json").read_text(encoding="utf-8-sig"))

    def test_a_capture_class_film_waits_as_medium_and_yields_between_shots(self):
        order = self.state / "order.txt"
        holder = self.broker("holder", order, hold=5)
        self.wait_for_line(order, "holder")
        film = self.capture_batch(order, "capture", first_hold=4)
        self.assertEqual(self.waiter_record(film.pid)["level"], "medium")
        self.assertEqual([r["class"] for r in self.waiter_record(film.pid)["runs"]], ["capture", "capture"])
        time.sleep(1.1)
        test = self.broker("LaterTest", order, hold=0.3)
        self.assertEqual(self.waiter_record(test.pid)["level"], "high")
        # FIFO: the film queued first and is admitted first, although the later test outranks it.
        self.wait_for_line(order, "shot1")
        self.assertEqual(order.read_text().split(), ["holder", "shot1"])
        self.assertEqual(self.holder_record().get("level"), "medium")
        for broker in (holder, film, test):
            self.assertEqual(broker.wait(90), 0)
        # Between its shots the film gave the lane to the waiting test, then carried on.
        self.assertEqual(order.read_text().split(), ["holder", "shot1", "LaterTest", "shot2"])
        history = [json.loads(line) for line in
                   (self.state / "Orison" / "run_history.jsonl").read_text(encoding="utf-8-sig").splitlines()]
        self.assertEqual([h["class"] for h in history if h["scene"] == "res://film/ZZFilm.tscn"], ["capture", "capture"])

    def test_a_film_without_a_class_keeps_todays_level_and_does_not_yield(self):
        order = self.state / "order.txt"
        film = self.capture_batch(order, None, first_hold=4)
        self.wait_for_line(order, "shot1")
        self.assertEqual(self.holder_record().get("level"), "high")
        test = self.broker("LaterTest", order, hold=0.3)
        self.assertEqual(film.wait(90), 0)
        self.assertEqual(test.wait(90), 0)
        self.assertEqual(order.read_text().split(), ["shot1", "shot2", "LaterTest"])

    def test_a_waiter_from_an_older_broker_is_ranked_by_its_name(self):
        # Records without "level" (older brokers) keep the name rule in the yield check.
        me = os.getpid()
        now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() + 60))
        self.queue_of({"old": {"pid": me, "scene": "res://tests/X.tscn", "worktree": "", "since_utc": now},
                       "new": {"pid": me, "scene": "2 runs", "worktree": "", "since_utc": now, "level": "medium"}})
        script = (f". '{TOOLS / 'lane_common.ps1'}'; "
                  "$LANE_LEVEL_NAMES = @('high','medium','low'); "
                  + (TOOLS / "lane.ps1").read_text(encoding="utf-8").split("function Get-LanePriority", 1)[1]
                  .split("function Add-LaneRunHistory", 1)[0].join(["function Get-LanePriority", ""]) +
                  "@(Get-OrisonLaneQueue) | Sort-Object scene | ForEach-Object { Get-QueuePriority $_ }")
        out = subprocess.run(["pwsh", "-NoProfile", "-Command", script], env=self.env, capture_output=True,
                             text=True, check=True).stdout.split()
        self.assertEqual(out, ["1", "0"])  # "2 runs" stated medium; the res:// test, unstated, is high

    def test_a_mixed_batch_is_ranked_by_its_remaining_runs(self):
        # [test, capture, capture]: once its test is done, the batch is a film and yields to a later test.
        order = self.state / "order.txt"
        runs = self.state / "mixed.json"
        code = "import time,sys;open(sys.argv[1],'a').write(sys.argv[2]+chr(10));time.sleep(float(sys.argv[3]))"
        specs = [{"gpu": [sys.executable, "-c", code, str(order), name, hold], "scene": scene, "class": cls,
                  "log": str(self.state / f"{name}.log"), "timeout": 60}
                 for name, hold, scene, cls in [("check", "4", "res://tests/Check.tscn", "test"),
                                                ("shot1", "0.3", "res://film/ZZFilm.tscn", "capture"),
                                                ("shot2", "0.3", "res://film/ZZFilm.tscn", "capture")]]
        runs.write_text(json.dumps(specs), encoding="utf8")
        mixed = subprocess.Popen(["pwsh", "-NoProfile", "-File", str(TOOLS / "lane.ps1"), "batch", "-BatchFile", str(runs),
                                  "-WaitMinutes", "2"], env=self.env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.wait_for_line(order, "check")
        test = self.broker("LaterTest", order, hold=0.3)
        self.assertEqual(mixed.wait(90), 0)
        self.assertEqual(test.wait(90), 0)
        self.assertEqual(order.read_text().split(), ["check", "LaterTest", "shot1", "shot2"])

    def test_class_spelling_is_normalized_and_bad_spelling_starts_nothing(self):
        # Batch entries: CAPTURE is capture (medium); -Class goes through the same function.
        order = self.state / "order.txt"
        holder = self.broker("holder", order, hold=4)
        self.wait_for_line(order, "holder")
        film = self.capture_batch(order, "CAPTURE", first_hold=0.3)
        record = self.waiter_record(film.pid)
        self.assertEqual(record["level"], "medium")
        self.assertEqual([r["class"] for r in record["runs"]], ["capture", "capture"])
        self.assertEqual(holder.wait(60), 0)
        self.assertEqual(film.wait(60), 0)
        bad = subprocess.run(["pwsh", "-NoProfile", "-File", str(TOOLS / "lane.ps1"), "run", "-Scene", "res://tests/X.tscn",
                              "-LogPath", str(self.state / "never.log"), "-Class", "urgent", "-WaitMinutes", "0.1"],
                             env=self.env, capture_output=True, text=True, timeout=60)
        self.assertEqual(bad.returncode, 64, bad.stdout + bad.stderr)
        self.assertFalse((self.state / "Orison" / "waiters").exists() and
                         any((self.state / "Orison" / "waiters").glob("*.json")))
        script = (f"$LANE_CLASSES = @('test','capture','render','lora'); "
                  + "function ConvertTo-LaneClass" + (TOOLS / "lane.ps1").read_text(encoding="utf-8")
                  .split("function ConvertTo-LaneClass", 1)[1].split("\nfunction ", 1)[0] +
                  "\nConvertTo-LaneClass 'CAPTURE'; ConvertTo-LaneClass ' Lora '; ConvertTo-LaneClass ''")
        out = subprocess.run(["pwsh", "-NoProfile", "-Command", script], capture_output=True, text=True, check=True).stdout
        self.assertEqual(out.splitlines(), ["capture", "lora", ""])

    def test_an_unknown_class_is_rejected_before_any_run(self):
        spec, output = self.environment_run("bad_class")
        spec["class"] = "urgent"
        result = self.run_environment_batch([spec])
        self.assertEqual(result.returncode, 64, result.stdout + result.stderr)
        self.assertFalse(output.exists())

    def test_every_finished_run_is_written_to_the_run_history(self):
        order = self.state / "order.txt"
        self.assertEqual(self.broker("historic", order, hold=0.4).wait(60), 0)
        lines = (self.state / "Orison" / "run_history.jsonl").read_text(encoding="utf-8-sig").splitlines()
        record = json.loads(lines[-1])
        self.assertEqual(record["scene"], "historic")
        self.assertEqual(record["exit"], 0)
        self.assertGreater(record["seconds"], 0.3)

    AUTO_SCENE = "res://tests/AutoProbe.tscn"
    STUB_RUNNER = (
        "param([string]$ProjectPath, [string]$LogPath, [string]$Scene, [int]$TimeoutSeconds = 0,\n"
        "    [switch]$Windowed, [string]$ShotDir, [string[]]$ExtraArgs)\n"
        "$t = if ($PSBoundParameters.ContainsKey('TimeoutSeconds')) { $TimeoutSeconds } else { $null }\n"
        "([ordered]@{ scene = $Scene; timeout = $t } | ConvertTo-Json -Compress) |"
        " Set-Content -LiteralPath ($LogPath + '.stub.json') -Encoding utf8\n"
        "exit 0\n")

    def stub_tools(self) -> pathlib.Path:
        # A private copy of the broker beside a stub runner: an ordinary scene run goes through
        # Invoke-OneRunBody exactly as in the lane, and the stub records the -TimeoutSeconds it was given.
        tools = self.state / "stub" / "tools"
        if not tools.exists():
            tools.mkdir(parents=True)
            for name in ("lane.ps1", "lane_common.ps1", "lane_timeouts.py"):
                (tools / name).write_bytes((TOOLS / name).read_bytes())
            for name in ("run_godot_serial.ps1", "run_godot_long_suite.ps1"):
                (tools / name).write_text(self.STUB_RUNNER, encoding="utf8")
        return tools

    def history(self, text: str | None) -> None:
        folder = self.state / "Orison"
        folder.mkdir(parents=True, exist_ok=True)
        path = folder / "run_history.jsonl"
        path.unlink(missing_ok=True)
        if text is not None:
            path.write_text(text, encoding="utf8")

    def passing_history(self, runs: int = 3, seconds: float = 100) -> str:
        line = {"scene": self.AUTO_SCENE, "runner": "serial", "windowed": False, "host": "this-pc",
                "seconds": seconds, "exit": 0}
        return "".join(json.dumps(line) + "\n" for _ in range(runs))

    def scene_run(self, timeout) -> tuple[subprocess.CompletedProcess, dict]:
        tools = self.stub_tools()
        log = self.state / "scene.log"
        stub = pathlib.Path(str(log) + ".stub.json")
        stub.unlink(missing_ok=True)
        spec = {"scene": self.AUTO_SCENE, "runner": "serial", "log": str(log), "project": str(self.state / "stub" / "game")}
        if timeout is not None:
            spec["timeout"] = timeout
        runs = self.state / "scene.json"
        runs.write_text(json.dumps([spec]), encoding="utf8")
        result = subprocess.run(["pwsh", "-NoProfile", "-File", str(tools / "lane.ps1"), "batch", "-BatchFile", str(runs),
                                 "-WaitMinutes", "2"], env=self.env, capture_output=True, text=True, timeout=120)
        self.assertTrue(stub.exists(), result.stdout + result.stderr)
        return result, json.loads(stub.read_text(encoding="utf-8-sig"))

    def test_auto_timeout_passes_a_history_ceiling_to_the_scene_runner(self):
        self.history(self.passing_history())
        result, seen = self.scene_run("auto")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(seen, {"scene": self.AUTO_SCENE, "timeout": 150})
        self.assertIn(f"auto ceiling for '{self.AUTO_SCENE}': 150 s", result.stdout)

    def test_auto_timeout_without_usable_history_passes_no_ceiling(self):
        nonfinite = json.dumps({"scene": self.AUTO_SCENE, "runner": "serial", "seconds": "Infinity", "exit": 0})
        malformed = "{not json\n\x01garbage\n[]\n" + "\n".join([nonfinite] * 3) + "\n"
        for label, text in [("missing", None), ("malformed", malformed), ("thin", self.passing_history(runs=2))]:
            with self.subTest(history=label):
                self.history(text)
                result, seen = self.scene_run("auto")
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertIsNone(seen["timeout"])  # the runner's own default stands
                self.assertIn("no usable history; the default ceiling stands", result.stdout)

    def test_numeric_and_absent_timeouts_reach_the_runner_unchanged(self):
        self.history(self.passing_history())
        for timeout, expected in [(77, 77), ("120", 120), (None, None)]:
            with self.subTest(timeout=timeout):
                result, seen = self.scene_run(timeout)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertEqual(seen["timeout"], expected)
                self.assertNotIn("auto ceiling", result.stdout)

    def test_auto_on_a_gpu_task_keeps_its_default_whatever_its_scene_label(self):
        self.history(self.passing_history())
        runs = self.state / "gpu_auto.json"
        runs.write_text(json.dumps([{"gpu": [sys.executable, "-c", "pass"], "scene": self.AUTO_SCENE, "runner": "serial",
                                     "log": str(self.state / "gpu_auto.log"), "timeout": "auto"}]), encoding="utf8")
        result = subprocess.run(["pwsh", "-NoProfile", "-File", str(TOOLS / "lane.ps1"), "batch", "-BatchFile", str(runs),
                                 "-WaitMinutes", "2"], env=self.env, capture_output=True, text=True, timeout=120)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("auto ceiling applies to scene runs only", result.stdout)
        self.assertNotIn("150 s", result.stdout)

    def test_a_failed_compile_check_ends_its_batch_even_when_continuing_past_failures(self):
        # 11-07: a broken script let two tests behind a failed CompileChangedScripts run to their ceilings.
        order = self.state / "order.txt"
        runs = self.state / "compile_first.json"
        mark = "import sys;open(sys.argv[1],'a').write(sys.argv[2]+chr(10));sys.exit(int(sys.argv[3]))"
        runs.write_text(json.dumps([
            {"gpu": [sys.executable, "-c", mark, str(order), "compile", "1"], "scene": "res://tests/CompileChangedScripts.tscn",
             "log": str(self.state / "compile.log"), "timeout": 60},
            {"gpu": [sys.executable, "-c", mark, str(order), "dependent", "0"], "scene": "res://tests/Dependent.tscn",
             "log": str(self.state / "dependent.log"), "timeout": 60}]), encoding="utf8")
        broker = subprocess.run(["pwsh", "-NoProfile", "-File", str(TOOLS / "lane.ps1"), "batch", "-BatchFile", str(runs),
                                 "-WaitMinutes", "2", "-ContinueOnFailure"], env=self.env, capture_output=True, text=True, timeout=120)
        self.assertNotEqual(broker.returncode, 0)
        self.assertEqual(order.read_text().split(), ["compile"])

    def queue_of(self, records: dict[str, dict]) -> list[int]:
        folder = self.state / "Orison/waiters"
        folder.mkdir(parents=True, exist_ok=True)
        for name, record in records.items():
            (folder / f"{name}.json").write_text(json.dumps(record), encoding="utf8")
        script = (f". '{TOOLS / 'lane_common.ps1'}'; "
                  "@(Get-OrisonLaneQueue) | ForEach-Object { $_.pid }")
        out = subprocess.run(["pwsh", "-NoProfile", "-Command", script], env=self.env, capture_output=True,
                             text=True, check=True).stdout
        return [int(line) for line in out.split()]

    def test_dead_brokers_and_reused_pids_do_not_block_the_queue(self):
        me = os.getpid()
        records = {
            "dead": {"pid": 4194300, "scene": "gone", "worktree": "", "since_utc": "2026-10-01T00:00:00Z"},
            # A live process that started after this stamp cannot be the broker that wrote it.
            "reused": {"pid": me, "scene": "old", "worktree": "", "since_utc": "2020-01-01T00:00:00Z"},
        }
        self.assertEqual(self.queue_of(records), [])

    def test_a_live_older_broker_stands_first(self):
        me = os.getpid()
        now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() + 60))
        self.assertEqual(self.queue_of({"me": {"pid": me, "scene": "x", "worktree": "", "since_utc": now}}), [me])

    def test_reader_allows_a_shared_write_handle(self):
        me = os.getpid()
        now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() + 60))
        self.queue_of({"me": {"pid": me, "scene": "x", "worktree": "", "since_utc": now}})
        record = self.state / "Orison/waiters/me.json"
        script = (f". '{TOOLS / 'lane_common.ps1'}'; "
                  f"$writer = [IO.File]::Open('{record}', 'Open', 'ReadWrite', 'ReadWrite'); "
                  "try { @(Get-OrisonLaneQueue) | ForEach-Object { $_.pid } } "
                  "finally { $writer.Dispose() }")
        result = subprocess.run(["pwsh", "-NoProfile", "-Command", script], env=self.env,
                                capture_output=True, text=True, check=True, timeout=30)
        self.assertEqual(result.stdout.split(), [str(me)])
        self.assertEqual(result.stderr, "")


    def test_a_departing_waiter_can_disappear_after_enumeration(self):
        me = os.getpid()
        now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() + 60))
        self.queue_of({"live": {"pid": me, "scene": "live", "worktree": "", "since_utc": now}})
        folder = self.state / "Orison/waiters"
        # Return an enumerated entry whose broker has already removed it.
        # A deterministic snapshot avoids relying on a filesystem timing race.
        script = (f". '{TOOLS / 'lane_common.ps1'}'; "
                  "function Get-ChildItem { "
                  f"[System.IO.FileInfo]::new('{folder / 'departed.json'}'); "
                  f"[System.IO.FileInfo]::new('{folder / 'live.json'}') }}; "
                  "@(Get-OrisonLaneQueue) | ForEach-Object { $_.pid }")
        result = subprocess.run(["pwsh", "-NoProfile", "-Command", script], env=self.env,
                                capture_output=True, text=True, check=True)
        self.assertEqual(result.stdout.split(), [str(me)])
        self.assertEqual(result.stderr, "")

    def test_a_direct_runner_refuses_while_anyone_is_queued(self):
        me = os.getpid()
        now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() + 60))
        self.queue_of({"me": {"pid": me, "scene": "x", "worktree": "", "since_utc": now}})
        script = (f". '{TOOLS / 'lane_common.ps1'}'; Test-OrisonLaneQueueAhead; "
                  "$env:ORISON_LANE_BROKER = \"$PID\"; Test-OrisonLaneQueueAhead")
        out = subprocess.run(["pwsh", "-NoProfile", "-Command", script], env=self.env, capture_output=True,
                             text=True, check=True).stdout.split()
        self.assertEqual(out, ["True", "False"])

    def environment_run(self, name, overrides=None, exit_code=0):
        output = self.state / f"{name}.out.json"
        code = ("import json,os,sys; "
                "open(sys.argv[1],'w').write(json.dumps([os.getenv('ORISON_TEST_ENV'),"
                "os.getenv('ORISON_TEST_NEW')])); sys.exit(int(sys.argv[2]))")
        spec = {"gpu": [sys.executable, "-c", code, str(output), str(exit_code)],
                "scene": name, "log": str(self.state / f"{name}.log"), "timeout": 30}
        if overrides is not None:
            spec["environment"] = overrides
        return spec, output

    def run_environment_batch(self, specs, *extra, parent_value="outer"):
        batch = self.state / "environment.json"
        batch.write_text(json.dumps(specs), encoding="utf8")
        env = dict(self.env, ORISON_TEST_ENV=parent_value)
        env.pop("ORISON_TEST_NEW", None)
        return subprocess.run(["pwsh", "-NoProfile", "-File", str(TOOLS / "lane.ps1"),
                               "batch", "-BatchFile", str(batch), "-WaitMinutes", "1", *extra],
                              env=env, capture_output=True, text=True, timeout=45)

    def test_batch_environment_is_scoped_and_null_unsets(self):
        first, a = self.environment_run("set", {"ORISON_TEST_ENV": "inner", "ORISON_TEST_NEW": "new"})
        second, b = self.environment_run("unset", {"ORISON_TEST_ENV": None})
        third, c = self.environment_run("restored")
        result = self.run_environment_batch([first, second, third])
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(json.loads(a.read_text()), ["inner", "new"])
        self.assertEqual(json.loads(b.read_text()), [None, None])
        self.assertEqual(json.loads(c.read_text()), ["outer", None])

    def test_failed_run_restores_environment_before_continuing(self):
        first, _ = self.environment_run("failed", {"ORISON_TEST_ENV": "inner"}, exit_code=7)
        second, output = self.environment_run("after_failure")
        result = self.run_environment_batch([first, second], "-ContinueOnFailure")
        self.assertEqual(result.returncode, 7, result.stdout + result.stderr)
        self.assertEqual(json.loads(output.read_text()), ["outer", None])

    def test_gpu_deadline_owns_descendants_and_preserves_output(self):
        for capture_inherited in (True, False):
            with self.subTest(capture_inherited=capture_inherited):
                name = "inherited" if capture_inherited else "redirected"
                log = self.state / f"{name}.log"
                marker = self.state / f"{name}.finished"
                pid_file = self.state / f"{name}.pid"
                child = "import pathlib,sys,time; time.sleep(5); pathlib.Path(sys.argv[1]).touch()"
                redirect = "" if capture_inherited else ", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL"
                parent = (
                    "import pathlib,subprocess,sys; "
                    f"child=subprocess.Popen([sys.executable, '-c', {child!r}, sys.argv[1]]{redirect}); "
                    "pathlib.Path(sys.argv[2]).write_text(str(child.pid)); "
                    "print('child started', flush=True); print('diagnostic', file=sys.stderr, flush=True)"
                )
                successor, output = self.environment_run(f"after_{name}")
                spec = {"gpu": [sys.executable, "-c", parent, str(marker), str(pid_file)],
                        "scene": name, "log": str(log), "timeout": 2}
                result = self.run_environment_batch([spec, successor], "-ContinueOnFailure")
                self.assertEqual(result.returncode, 124, result.stdout + result.stderr)
                self.assertIn("child started", log.read_text(encoding="utf-8-sig"))
                self.assertIn("diagnostic", log.read_text(encoding="utf-8-sig"))
                self.assertFalse(marker.exists())
                self.assertTrue(output.exists())
                kernel = ctypes.WinDLL("kernel32", use_last_error=True)
                kernel.OpenProcess.restype = ctypes.c_void_p
                kernel.CloseHandle.argtypes = [ctypes.c_void_p]
                kernel.WaitForSingleObject.argtypes = [ctypes.c_void_p, ctypes.c_uint32]
                handle = kernel.OpenProcess(0x100000, False, int(pid_file.read_text()))
                if handle:
                    try:
                        self.assertEqual(kernel.WaitForSingleObject(handle, 0), 0)
                    finally:
                        kernel.CloseHandle(handle)
                else:
                    self.assertEqual(ctypes.get_last_error(), 87)

    def test_empty_inherited_value_is_restored_exactly(self):
        first, _ = self.environment_run("override_empty", {"ORISON_TEST_ENV": "inner"})
        second, output = self.environment_run("restored_empty")
        result = self.run_environment_batch([first, second], parent_value="")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(json.loads(output.read_text()), ["", None])

    def test_launch_exception_restores_environment_and_releases_lane(self):
        batch = self.state / "launch_exception.json"
        output = self.state / "exception_restoration.json"
        batch.write_text(json.dumps([{
            "gpu": [str(self.state / "missing-executable.exe"), "unused"],
            "scene": "launch failure", "log": str(self.state / "never.log"),
            "environment": {"ORISON_TEST_ENV": "inner", "ORISON_TEST_NEW": "new"},
        }]), encoding="utf8")
        script = ("$ErrorActionPreference='Stop'; $caught=$false; "
                  f"try {{ & '{TOOLS / 'lane.ps1'}' batch -BatchFile '{batch}' -WaitMinutes 1 }} "
                  "catch { $caught=$true }; "
                  "$m=[Threading.Mutex]::new($false,$env:ORISON_LANE_TEST_MUTEX); "
                  "$free=$m.WaitOne(0); if($free){$m.ReleaseMutex()};$m.Dispose(); "
                  "@{caught=$caught;free=$free;old=[Environment]::GetEnvironmentVariable('ORISON_TEST_ENV');"
                  "added=[Environment]::GetEnvironmentVariable('ORISON_TEST_NEW')} | "
                  f"ConvertTo-Json | Set-Content -Encoding utf8 -LiteralPath '{output}'")
        env = dict(self.env, ORISON_TEST_ENV="outer")
        env.pop("ORISON_TEST_NEW", None)
        result = subprocess.run(["pwsh", "-NoProfile", "-Command", script], env=env,
                                capture_output=True, text=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(json.loads(output.read_text(encoding="utf-8-sig")),
                         {"caught": True, "free": True, "old": "outer", "added": None})

    def test_invalid_environment_is_rejected_before_any_run(self):
        for overrides in [[], {"bad=name": "x"}, {"ORISON_TEST_ENV": 3},
                          {"ORISON_LANE_BROKER": "x"}, {"orison_lane_test_mutex": "x"},
                          {"localappdata": "elsewhere"}]:
            with self.subTest(overrides=overrides):
                spec, output = self.environment_run("must_not_start", overrides)
                result = self.run_environment_batch([spec])
                self.assertEqual(result.returncode, 64, result.stdout + result.stderr)
                self.assertFalse(output.exists())


if __name__ == "__main__":
    unittest.main()
