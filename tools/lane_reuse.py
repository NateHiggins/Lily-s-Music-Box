#!/usr/bin/env python3
"""Reuse before you run: a warm checkout, or a receipt on the same inputs.

Two lane costs that need no new Godot run (lane efficiency review, 2026-12-04):

* A fresh worktree pays `--import` twice before any suite (about 600 s of lane).
  Switching a warm checkout that already has the import cache re-imports only the
  files that differ. `checkouts` lists this repository's worktrees and names candidates
  to switch (after checking who owns them).
* The same scene is often run again on inputs that already passed. `receipts`
  finds earlier receipts with the same scene, test source digest and runtime-input
  digest, computed with tools/run_receipt.py's own functions.

Subcommands
-----------
  checkouts [--branch REF] [--json]
      For each worktree: path length, warm import cache, the engine pin compared
      with the canonical checkout's, clean or dirty, locked, whether the lane holder
      or a live waiter names it, when the lane last ran there (a checkout used
      within --quiet-hours, default 6, is not a candidate), the branch it is on (line-ending-only .import
      rewrites are counted apart and do not make a checkout dirty; untracked,
      non-ignored files do), and how many game/ files differ
      from REF (default origin/main). Lists as candidates the idle, clean, warm,
      unlocked, short-path checkouts on a detached HEAD, pinned first, then by
      fewest differing files. A candidate is not a go-ahead: an idle checkout can
      be held by a supervisor waiting on a later stage, so verify ownership before
      switching it. A checkout on a named branch belongs to that branch's task and
      the canonical checkout is never a candidate.
  receipts --scene res://tests/X.tscn [--worktree W] [--roots DIR ...] [--days N] [--json]
      Lists receipts under the roots (default C:/ov/reports and D:/ov_reports,
      modified in the last N days, default 14) for the same scene whose
      execution completed, exited 0 without a timeout, and whose test_sha256 and
      runtime_inputs_sha256 are present and equal W's (default: this checkout).
      Exits 2 when W has no test digest or runtime-input digest for the scene
      (a missing scene or script never matches anything).

The survey runs git in every worktree and takes a minute or two on this machine.

Read-only. It never switches a branch, copies a pin, starts Godot or touches the
lane state. A receipt does not record extra_args, environment or the engine, so a
match is a candidate to read, not proof that the planned run is redundant.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_receipt  # noqa: E402

DEFAULT_ROOTS = ["C:/ov/reports", "D:/ov_reports"]
# What a receipt does not record, so an input match cannot rule it out.
RECEIPT_GAPS = ["the scene file itself (.tscn) beyond its root script",
                "the test's transitive dependencies (preloads, helper scripts, fixtures) outside the runtime inputs",
                "extra_args (flags such as --write-movie, --resolution, --import)",
                "environment values (SHOT_DIR, APPDATA, scope variables)",
                "engine identity (.godot-engine.json pin and binary hash)"]
OWNERSHIP = ("an idle checkout can still be held by a supervisor waiting on a later stage: "
             "confirm with whoever last worked there before switching it")
SHORT_PATH = 24  # AGENTS.md: deep paths break Godot's import cache


def _git(cwd: Path, *args: str) -> str:
    try:
        return subprocess.run(["git", "-C", str(cwd), *args], capture_output=True, text=True,
                              check=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return ""


def state_dir() -> Path:
    base = os.environ.get("ORISON_LANE_STATE_DIR") or os.environ.get("LOCALAPPDATA") or os.environ.get("TEMP") or "."
    return Path(base) if os.environ.get("ORISON_LANE_STATE_DIR") else Path(base) / "Orison"


def _pid_alive(pid: int) -> bool:
    if pid <= 0:
        return False
    if os.name == "nt":
        out = subprocess.run(["tasklist", "/FI", f"PID eq {pid}", "/NH"], capture_output=True, text=True).stdout
        return str(pid) in out
    try:
        os.kill(pid, 0)
        return True
    except OSError:
        return False


def _norm(path: str) -> str:
    return os.path.normcase(os.path.normpath(path)) if path else ""


def lane_claims(directory: Path, alive=_pid_alive) -> dict[str, str]:
    """Worktree path (normalised) -> who names it: the lane holder or a live waiter."""
    claims: dict[str, str] = {}
    records = [("holder", directory / "lane_holder.json")]
    waiters = directory / "waiters"
    if waiters.is_dir():
        records += [("waiter", p) for p in sorted(waiters.glob("*.json"))]
    for kind, path in records:
        try:
            record = json.loads(path.read_text(encoding="utf-8-sig"))
        except (OSError, ValueError):
            continue
        if not isinstance(record, dict) or not record.get("worktree"):
            continue
        if kind == "waiter" and not alive(int(record.get("pid") or 0)):
            continue
        claims[_norm(str(record["worktree"]))] = f"{kind} pid {record.get('pid')} '{record.get('scene', '')}'"
    return claims


def last_lane_use(directory: Path) -> dict[str, str]:
    """Worktree path (normalised) -> the latest started_utc in run_history.jsonl."""
    latest: dict[str, str] = {}
    try:
        lines = (directory / "run_history.jsonl").read_text(encoding="utf-8-sig", errors="replace").splitlines()
    except OSError:
        return latest
    for line in lines:
        try:
            row = json.loads(line)
            key, when = _norm(str(row["worktree"])), str(row["started_utc"])
        except (ValueError, KeyError, TypeError):
            continue
        if when > latest.get(key, ""):
            latest[key] = when
    return latest


def worktrees(repo: Path) -> list[dict]:
    out, current = [], {}
    for line in _git(repo, "worktree", "list", "--porcelain").splitlines() + [""]:
        if not line:
            if current:
                out.append(current)
            current = {}
            continue
        key, _, value = line.partition(" ")
        current[key] = value if value else True
    return out


def canonical_root(repo: Path) -> Path:
    common = _git(repo, "rev-parse", "--path-format=absolute", "--git-common-dir")
    return Path(common).parent if common else repo


def _warm(path: Path) -> bool:
    imported = path / "game" / ".godot" / "imported"
    try:
        with os.scandir(imported) as entries:
            return next(entries, None) is not None
    except OSError:
        return False


def _read_bytes(path: Path) -> bytes | None:
    try:
        return path.read_bytes()
    except OSError:
        return None


def survey(repo: Path, ref: str, claims: dict[str, str], used: dict[str, str] | None = None,
           quiet_hours: float = 6.0, now: float | None = None) -> list[dict]:
    canonical = canonical_root(repo)
    pin = _read_bytes(canonical / ".godot-engine.json")
    trees = [t for t in worktrees(repo) if not t.get("bare") and Path(str(t.get("worktree", ""))).is_dir()]
    with ThreadPoolExecutor(max_workers=8) as pool:
        rows = list(pool.map(lambda tree: _survey_one(tree, ref, claims, canonical, pin), trees))
    cutoff = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime((now or time.time()) - quiet_hours * 3600))
    for row in rows:
        row["last_lane_run_utc"] = (used or {}).get(_norm(row["path"]))
        if row["last_lane_run_utc"] and row["last_lane_run_utc"] > cutoff:
            # Someone ran here lately: a detached HEAD is no proof the checkout is free.
            row["unavailable"].append(f"lane run here at {row['last_lane_run_utc']}")
    return rows


def _survey_one(tree: dict, ref: str, claims: dict[str, str], canonical: Path, pin: bytes | None) -> dict:
    path = Path(str(tree.get("worktree", "")))
    local_pin = _read_bytes(path / ".godot-engine.json")
    # Godot rewrites .import files with line-ending-only changes; only real changes make a checkout busy.
    changed = set(_git(path, "diff", "--name-only", "HEAD").splitlines())
    dirty = sorted(set(_git(path, "diff", "--ignore-cr-at-eol", "--name-only", "HEAD").splitlines()))
    # git diff never lists untracked files; an unsaved addition (a new .gd, say) is work in progress too.
    untracked = [l for l in _git(path, "ls-files", "--others", "--exclude-standard").splitlines() if l.strip()]
    diff = _git(path, "diff", "--name-only", "HEAD", ref, "--", "game")
    branch = str(tree.get("branch", "")).removeprefix("refs/heads/")
    row = {"path": path.as_posix(), "path_length": len(path.as_posix()),
           "head": str(tree.get("HEAD", ""))[:9], "branch": branch or None,
           "canonical": _norm(str(path)) == _norm(str(canonical)),
           "locked": "locked" in tree, "warm": _warm(path),
           "pin": "match" if pin is not None and local_pin == pin else ("missing" if local_pin is None else "differs"),
           "dirty_files": len(dirty), "untracked_files": len(untracked), "line_ending_only": len(changed - set(dirty)), "lane": claims.get(_norm(str(path))),
           "game_files_to_switch": len(diff.splitlines()) if diff or _git(path, "rev-parse", "--verify", "-q", ref) else None}
    reasons = []
    if row["canonical"]:
        reasons.append("canonical checkout")
    if row["branch"]:
        reasons.append(f"on {row['branch']}")
    if row["locked"]:
        reasons.append("locked")
    if row["dirty_files"]:
        reasons.append(f"{row['dirty_files']} dirty")
    if row["untracked_files"]:
        reasons.append(f"{row['untracked_files']} untracked")
    if row["lane"]:
        reasons.append(f"in lane use ({row['lane']})")
    if not row["warm"]:
        reasons.append("cold import cache")
    if row["path_length"] > SHORT_PATH:
        reasons.append("deep path")
    if row["game_files_to_switch"] is None:
        reasons.append(f"{ref} unknown there")
    row["unavailable"] = reasons
    return row


def candidates(rows: list[dict]) -> list[dict]:
    """Idle, clean, warm checkouts, best first. Candidates only: ownership is not knowable from here."""
    ready = [r for r in rows if not r["unavailable"]]
    ready.sort(key=lambda r: (r["pin"] != "match", r["game_files_to_switch"], r["path_length"]))
    return ready


PRUNE = {".git", ".godot", "imported", "frames", "node_modules", "__pycache__"}


def _is_link(path: str) -> bool:
    isjunction = getattr(os.path, "isjunction", None)
    return os.path.islink(path) or bool(isjunction and isjunction(path))


def receipts(scene: str, worktree: Path, roots: list[Path], days: float) -> tuple[dict, list[dict]]:
    project = worktree / "game"
    test_rel = run_receipt.scene_test_script(project, scene)
    test_path = Path(test_rel) if test_rel else None
    want = {"test_sha256": run_receipt.sha256_file(test_path) if test_path and test_path.is_file() else None,
            "runtime_inputs_sha256": run_receipt.runtime_inputs_sha256(worktree)}
    missing = [k for k, v in want.items() if not v]
    if missing:
        # A missing scene or test script hashes to null; null must never "match" another null.
        raise ValueError(f"{scene} has no current {' or '.join(missing)} in {worktree} (is the scene there, with a test script?)")
    cutoff = time.time() - days * 86400
    found = []
    for root in roots:
        if not root.is_dir():
            continue
        for folder, dirs, files in os.walk(root):
            # Junctions (C:/ov/reports links movies and evidence to D:) would be walked twice; image,
            # import-cache and repository folders hold no receipts.
            dirs[:] = [d for d in dirs if d.lower() not in PRUNE and not _is_link(os.path.join(folder, d))]
            for name in files:
                if not name.endswith(".receipt.json"):
                    continue
                path = Path(folder) / name
                try:
                    if path.stat().st_mtime < cutoff:
                        continue
                    receipt = json.loads(path.read_text(encoding="utf-8-sig"))
                except (OSError, ValueError):
                    continue
                if not isinstance(receipt, dict) or receipt.get("scene") != scene:
                    continue
                execution, source = receipt.get("execution") or {}, receipt.get("source") or {}
                if execution.get("completed") is not True or execution.get("exit_code") != 0 or execution.get("timed_out"):
                    continue
                if not source.get("test_sha256") or not source.get("runtime_inputs_sha256"):
                    continue
                if source.get("runtime_inputs_sha256") != want["runtime_inputs_sha256"]:
                    continue
                if source.get("test_sha256") != want["test_sha256"]:
                    continue
                found.append({"receipt": path.as_posix(), "finished_utc": execution.get("finished_utc"),
                              "elapsed_s": execution.get("elapsed_s"), "windowed": receipt.get("windowed"),
                              "runner": receipt.get("runner"), "head": str(source.get("repository_head", ""))[:9],
                              "pass_lines": (receipt.get("log") or {}).get("pass_lines")})
    found.sort(key=lambda r: str(r["finished_utc"]), reverse=True)
    return want, found


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    c = sub.add_parser("checkouts")
    c.add_argument("--branch", default="origin/main")
    c.add_argument("--repo", type=Path, default=Path(__file__).resolve().parent.parent)
    c.add_argument("--quiet-hours", type=float, default=6.0,
                   help="a checkout the lane ran in within this many hours is not a candidate")
    c.add_argument("--json", action="store_true")
    r = sub.add_parser("receipts")
    r.add_argument("--scene", required=True)
    r.add_argument("--worktree", type=Path, default=Path(__file__).resolve().parent.parent)
    r.add_argument("--roots", nargs="+", type=Path, default=[Path(p) for p in DEFAULT_ROOTS])
    r.add_argument("--days", type=float, default=14.0)
    r.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)
    if args.command == "checkouts":
        rows = survey(args.repo, args.branch, lane_claims(state_dir()), last_lane_use(state_dir()), args.quiet_hours)
        ranked = candidates(rows)
        pick = ranked[0] if ranked else None
        if args.json:
            print(json.dumps({"ref": args.branch, "candidates": [r["path"] for r in ranked],
                              "ownership": OWNERSHIP, "checkouts": rows}, indent=1))
            return 0
        for row in sorted(rows, key=lambda r: (bool(r["unavailable"]), r["path"])):
            files = "?" if row["game_files_to_switch"] is None else row["game_files_to_switch"]
            state = "candidate" if not row["unavailable"] else "; ".join(row["unavailable"])
            print(f"{row['path']:<60} {row['head']}  pin {row['pin']:<7} {files:>5} game files  {state}")
        if pick:
            print(f"\nBest candidate: {pick['path']} ({pick['game_files_to_switch']} game files differ from {args.branch}).")
            print(f"  Verify ownership first: {OWNERSHIP}.")
            print(f"  Then: git -C {pick['path']} switch -c <your-branch> {args.branch}")
            if pick["line_ending_only"]:
                print(f"  It has {pick['line_ending_only']} line-ending-only change(s); read `git -C {pick['path']} status` "
                      "and resolve any the switch refuses, file by file.")
            if pick["pin"] != "match":
                print("  Copy the canonical .godot-engine.json into it before any run.")
        else:
            print("\nNo candidate: no idle, clean, warm checkout on a detached HEAD. A fresh short-path worktree needs --import twice.")
        return 0
    try:
        want, found = receipts(args.scene, args.worktree.resolve(), args.roots, args.days)
    except ValueError as error:
        print(f"No comparison: {error}", file=sys.stderr)
        return 2
    if args.json:
        print(json.dumps({"scene": args.scene, "inputs": want, "matches": found, "not_compared": RECEIPT_GAPS}, indent=1))
        return 0
    print(f"{args.scene}: test {str(want['test_sha256'])[:12]}  runtime inputs {want['runtime_inputs_sha256'][:12]}")
    for row in found:
        print(f"  {row['finished_utc']}  {row['runner']:<6} {'windowed' if row['windowed'] else 'headless':<8} "
              f"{row['elapsed_s']} s  head {row['head']}  {row['receipt']}")
    print(f"{len(found)} passing receipt(s) on these exact inputs." if found else "No passing receipt on these exact inputs.")
    print("Not compared, because a receipt does not record them:")
    for gap in RECEIPT_GAPS:
        print(f"  - {gap}")
    if found:
        print("A match is a candidate to read, not proof the planned run is redundant.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
