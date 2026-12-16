"""Sixteen local processes share one live Postmaster shift at a packaged club."""

import argparse
from concurrent.futures import ProcessPoolExecutor, as_completed
import hashlib
import json
import math
import multiprocessing as mp
import os
from pathlib import Path
import random
import sys
import tempfile
import threading
import time

from paper_gallery import SIZE, check, digest
from walk_party import connect, serve


# Exercise all three winning tiers without changing the shuffle or host clock.
MISSES = {2: (), 3: (3, 8), 4: (1, 4, 6, 7)}
HELPERS = ("post_gallery", "paper_gallery", "walk_party", "test_club_walk",
           "test_club_post", "test_club_avenue_wire", "test_club_road_wire",
           "test_club_calendar", "test_club_open", "test_club_wyrm")


def load_build(path):
    sys.path.insert(0, str(path))
    import orison_club as host
    for module in (host, host.club_post, host.club_wyrm):
        check(Path(module.__file__).parent == path, f"wrong {module.__name__} build")
    return host


def init(sync, signal, path, deck):
    global ready, opened, host, answers
    ready, opened = sync, signal
    host = load_build(path)
    # Each terminal gets the same read-only directory as the game. It never
    # reads a server object or sees the shuffled tray before a letter appears.
    data = json.loads(deck.read_text(encoding="utf-8"))
    bins = [row["unit"] for row in data["boxes"]] + ["dead"]
    answers = [bins.index(row["answer"]) for row in data["letters"]]


def guest(index, players, port, code):
    from test_club_post import JOIN, JOIN3, JOIN4, WATCH, Player
    try:
        time.sleep(index * .025)
        with connect(host, port, code, os.urandom(32)) as entrant:
            client = Player(entrant.sock)
            ready.wait(timeout=15)
            if index == 0:
                frame = client.send({2: JOIN, 3: JOIN3, 4: JOIN4}[players])
                opened.set()
            else:
                check(opened.wait(timeout=5), "no first player")
                time.sleep(index * .025)
                frame = client.send(JOIN if index < players else WATCH)
            report = sort_shift(index, players, client, frame)
            ready.wait(timeout=8)
            return report
    except Exception:
        ready.abort()
        raise


def sort_shift(index, players, client, frame):
    from test_club_post import ROLES, POLL, POINT, SEND, PLAY, WIN, control
    rng = random.Random(68 + index)
    misses = MISSES[players]
    role, generation = frame.role, frame.generation
    check(generation and (role in ROLES[:players] if index < players else role == 3),
          "incorrect seat")
    letters, reveals, intervals = {}, {}, []
    stamps = hints = 0
    start = time.monotonic()
    while time.monotonic() - start < 50:
        now = time.monotonic()
        check(frame.generation == generation and frame.role == role and frame.capacity == players,
              "seat changed")
        check(client.coins == 4 and client.revision == 0, "purse changed")
        if frame.phase == WIN:
            break
        check(1 <= frame.phase <= PLAY, f"unexpected phase {frame.phase}")
        action, word = POLL, 0
        if frame.phase == PLAY:
            check((frame.attendance & 15) == SIZE - players, "lost watcher")
            t = frame.token
            check(1 <= t <= 8 and frame.player == (t - 1) % players, "turn order")
            check(frame.sent == t - (not frame.mark), "letter count")
            check(frame.right == frame.sent - sum(x <= frame.sent for x in misses), "incorrect score")
            check(1 <= frame.letter <= len(answers) and letters.setdefault(t, frame.letter) == frame.letter,
                  "letter changed")
            answer = answers[frame.letter - 1]
            pick = (answer + int(t in misses)) % 25
            sorter = ROLES[frame.player]
            wanted = bytes(answer + 1 if n < players and r != sorter else 0
                           for n, r in enumerate(ROLES))
            check(all(v in (0, w) for v, w in zip(frame.hints, wanted)), "unexpected hint")
            if frame.mark:
                check(frame.answer == answer + 1 and frame.cursor == pick, "wrong box shown")
                check(frame.mark == 1 + int(t in misses) and frame.hints == wanted, "stamp or hints lost")
                stamp = (frame.letter, frame.player, frame.cursor, frame.answer,
                         frame.mark, frame.right, frame.hints.hex())
                check(reveals.setdefault(t, stamp) == stamp, "unstable stamp")
            else:
                check(frame.answer == 0, "answer before stamp")
                if role == sorter and frame.hints == wanted:
                    action, word = SEND, control(t, pick)
                    stamps += 1
                elif role not in (sorter, 3) and not frame.hints[ROLES.index(role)]:
                    action, word = POINT, control(t, answer)
                    hints += 1
        time.sleep(rng.uniform(.04, .06))
        frame = client.send(action, generation, word)
        time.sleep(rng.uniform(.04, .06))
        intervals.append((time.monotonic() - now) * 1000)
    check(frame.phase == WIN and frame.sent == 8 and frame.right == 8 - len(misses), "incomplete tray")
    check(len(set(letters.values())) == len(reveals) == 8, "missing letters or stamps")
    check(frame.token == frame.letter == frame.mark == frame.answer == 0, "stale letter")
    check(hints + stamps == (8 if role != 3 else 0), "missing action or active watcher")
    return dict(
        pid=os.getpid(), seat=client.seat, role=role, connections=len(client.rows),
        wallet=client.coins, generation=generation, sent=frame.sent, right=frame.right,
        audience=frame.attendance & 15, hints=hints, stamps=stamps, frames=len(intervals),
        reveals=hashlib.sha256(json.dumps(reveals, sort_keys=True).encode()).hexdigest(),
        p95_ms=round(sorted(intervals)[math.ceil(.95 * len(intervals)) - 1], 2),
    )


def run(path, players=4):
    server = load_build(path)
    deck = path / "dead_letters.json"
    if path == Path(__file__).resolve().parent:
        deck = path.parents[1] / "game/data/dead_letters.json"
    check(deck.is_file(), "no Postmaster directory in build")
    modules = {p.name: digest(p) for p in (*sorted(path.glob("*.py")), deck)}
    ctx = mp.get_context("spawn")
    sync = ctx.Barrier(SIZE)
    with tempfile.TemporaryDirectory() as folder, serve(server, folder) as (port, code):
        with ProcessPoolExecutor(SIZE, mp_context=ctx, initializer=init,
                                 initargs=(sync, ctx.Event(), path, deck)) as pool:
            jobs = [pool.submit(guest, i, players, port, code) for i in range(SIZE)]
            try:
                for job in as_completed(jobs, timeout=75):
                    try:
                        job.result()
                    except threading.BrokenBarrierError:
                        continue
                rows = sorted((job.result() for job in jobs), key=lambda r: r["seat"])
            finally:
                sync.abort()
    check(len({r["pid"] for r in rows}) == len({r["seat"] for r in rows}) == SIZE,
          "independent processes and seats")
    check(all(r["connections"] == SIZE and r["audience"] == SIZE - players for r in rows), "attendance")
    check(len({(r["generation"], r["reveals"], r["right"]) for r in rows}) == 1, "split tray")
    counts = {r["role"]: r["stamps"] for r in rows if r["role"] != 3}
    check(set(counts) == set((1, 2, 4, 5)[:players]), "sorters")
    check(sum(counts.values()) == 8 and max(counts.values()) - min(counts.values()) <= 1, "rotation")
    check(sum(r["hints"] for r in rows) == 8 * (players - 1), "missing suggestions")
    check(modules == {p.name: digest(p) for p in (*sorted(path.glob("*.py")), deck)}, "package changed")
    return dict(
        status="PASS", release=path.as_posix(), clients=rows, players=players,
        sent=8, right=rows[0]["right"], reveals=rows[0]["reveals"], misses=MISSES[players],
        server=modules, helpers={n: digest(Path(__file__).with_name(n + ".py")) for n in HELPERS},
        scope="16 local Python processes. Staggered joins and 40-60 ms delay each way. "
              "Live club clock and deck. No rendering, ticket wallet or WAN test.",
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    parser.add_argument("--players", type=int, choices=(2, 3, 4), default=4)
    args = parser.parse_args()
    print(json.dumps(run(args.build.resolve(), args.players), indent=2))
