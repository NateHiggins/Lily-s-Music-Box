#!/usr/bin/env python3
"""Run ceilings taken from the lane's own history.

A probe that hangs on the long runner's 1,500 s default costs 25 minutes before
anyone learns it hung (lane efficiency review, 2026-12-04: 639 lane minutes in a
week went to 124 kills). This tool derives a ceiling for a scene from how long its
earlier successful runs took, so a stalled run fails in minutes instead.

It reads run_history.jsonl in the lane state folder (%LOCALAPPDATA%/Orison, the
file tools/lane.ps1 appends one line to per finished run). Only runs on this PC
that exited 0 count, keyed by (scene, runner, windowed).

    ceiling = clamp(ceil(p95 * FACTOR), runner floor, runner maximum)

where p95 is the nearest-rank 95th percentile of the last WINDOW passing runs, the
floor is 60 s on the serial runner (its own default) and 180 s on the long runner,
and the maximum is the runner's own (180 and 1,500 s). Only res:// scenes qualify:
import runs, GPU commands and recipes keep their own limits. With
fewer than MIN_RUNS passing runs there is no suggestion, and the caller keeps the
runner's own default; nothing gets a shorter ceiling from thin evidence.

Subcommands
-----------
  resolve --scene S --runner serial|long [--windowed]
          Print the ceiling in seconds and exit 0, or print nothing and exit 3
          when the history is too thin. tools/lane.ps1 calls this for a batch
          entry whose "timeout" is "auto".
  suggest [--scene SUBSTRING] [--json]
          Print a table of every scene with enough history: its runs, p95,
          suggested ceiling, and how many runs the ceiling would have cut
          short (passing runs above it) and how many 124 kills it would
          have ended sooner.

--history PATH overrides the history file (tests use a private one).
Read-only: it never writes the history or touches the lane.
"""
from __future__ import annotations

import argparse
import json
import math
import os
import sys
from pathlib import Path

FACTOR = 1.5
FLOOR = {"serial": 60, "long": 180}  # serial: its own default; long: the review's floor
MIN_RUNS = 3
WINDOW = 40
RUNNER_MAX = {"serial": 180, "long": 1500}
HOST = "this-pc"


def default_history() -> Path:
    base = os.environ.get("LOCALAPPDATA") or os.environ.get("TEMP") or "."
    return Path(base) / "Orison" / "run_history.jsonl"


def read_history(path: Path) -> list[dict]:
    rows = []
    if not path.is_file():
        return rows
    with path.open(encoding="utf-8-sig", errors="replace") as handle:
        for line in handle:
            line = line.strip()
            if not line:
                continue
            try:
                row = json.loads(line)
            except json.JSONDecodeError:
                continue
            if isinstance(row, dict):
                rows.append(row)
    return rows


def key_of(row: dict) -> tuple[str, str, bool]:
    return (str(row.get("scene") or ""), str(row.get("runner") or "serial"), bool(row.get("windowed")))


def _local(row: dict) -> bool:
    return str(row.get("host") or HOST) == HOST


def percentile(values: list[float], q: float) -> float:
    """Nearest-rank percentile; values need not be sorted."""
    ordered = sorted(values)
    rank = max(1, math.ceil(q * len(ordered)))
    return ordered[rank - 1]


def ceiling_for(seconds: list[float], runner: str) -> int | None:
    recent = seconds[-WINDOW:]
    if len(recent) < MIN_RUNS:
        return None
    cap = RUNNER_MAX.get(runner, RUNNER_MAX["long"])
    return max(FLOOR.get(runner, FLOOR["long"]), min(cap, math.ceil(percentile(recent, 0.95) * FACTOR)))


def timing(row: dict) -> float | None:
    """A row's seconds when it is a real duration: finite and positive ("Infinity", NaN, 0 and
    negatives are discarded before any percentile)."""
    try:
        seconds = float(row.get("seconds"))
    except (TypeError, ValueError):
        return None
    return seconds if math.isfinite(seconds) and seconds > 0 else None


def passing_seconds(rows: list[dict], key: tuple[str, str, bool]) -> list[float]:
    out = []
    for row in rows:
        if not _local(row) or key_of(row) != key or str(row.get("exit")) != "0":
            continue
        seconds = timing(row)
        if seconds is not None:
            out.append(seconds)
    return out


def resolve(rows: list[dict], scene: str, runner: str, windowed: bool) -> int | None:
    if not scene.startswith("res://"):
        return None  # imports, GPU tasks and recipes: their history is not a Godot run on that runner
    return ceiling_for(passing_seconds(rows, (scene, runner, windowed)), runner)


def suggest(rows: list[dict], needle: str = "") -> list[dict]:
    keys = sorted({key_of(r) for r in rows if _local(r) and key_of(r)[0].startswith("res://")})
    table = []
    for key in keys:
        scene, runner, windowed = key
        if needle and needle.lower() not in scene.lower():
            continue
        seconds = passing_seconds(rows, key)
        ceiling = ceiling_for(seconds, runner)
        if ceiling is None:
            continue
        kills = [r for r in rows if _local(r) and key_of(r) == key and str(r.get("exit")) == "124"]
        saved = sum(max(0.0, (timing(r) or 0.0) - ceiling) for r in kills)
        table.append({"scene": scene, "runner": runner, "windowed": windowed, "passing_runs": len(seconds),
                      "p95_s": round(percentile(seconds[-WINDOW:], 0.95), 1), "ceiling_s": ceiling,
                      "passing_over_ceiling": sum(1 for s in seconds if s > ceiling),
                      "kills": len(kills), "kill_minutes_saved": round(saved / 60, 1)})
    return table


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--history", type=Path, default=None)
    sub = parser.add_subparsers(dest="command", required=True)
    r = sub.add_parser("resolve")
    r.add_argument("--scene", required=True)
    r.add_argument("--runner", default="serial", choices=sorted(RUNNER_MAX))
    r.add_argument("--windowed", action="store_true")
    s = sub.add_parser("suggest")
    s.add_argument("--scene", default="")
    s.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)
    rows = read_history(args.history or default_history())
    if args.command == "resolve":
        ceiling = resolve(rows, args.scene, args.runner, args.windowed)
        if ceiling is None:
            return 3
        print(ceiling)
        return 0
    table = suggest(rows, args.scene)
    if args.json:
        print(json.dumps(table, indent=1))
        return 0
    print(f"{'ceiling':>7} {'p95':>7} {'runs':>5} {'over':>4} {'kills':>5} {'min saved':>9}  runner   scene")
    for row in table:
        print(f"{row['ceiling_s']:>7} {row['p95_s']:>7} {row['passing_runs']:>5} {row['passing_over_ceiling']:>4} "
              f"{row['kills']:>5} {row['kill_minutes_saved']:>9}  {row['runner']:<6}{'+w' if row['windowed'] else '  '} {row['scene']}")
    total = sum(r["kill_minutes_saved"] for r in table)
    print(f"{len(table)} scenes with enough history; 124 kills among them would have ended {total:.0f} lane minutes sooner")
    return 0


if __name__ == "__main__":
    sys.exit(main())
