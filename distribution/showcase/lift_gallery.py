"""Sixteen local processes share one live Run the Car shift at a packaged club."""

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


HELPERS = ("lift_gallery", "paper_gallery", "walk_party", "test_club_walk",
           "test_club_lift", "test_club_avenue_wire", "test_club_road_wire",
           "test_club_calendar", "test_club_open", "test_club_wyrm")


def load_build(path):
    sys.path.insert(0, str(path))
    import orison_club as host
    for module in (host, host.club_lift, host.club_wyrm):
        check(Path(module.__file__).parent == path, f"wrong {module.__name__} build")
    return host


def init(sync, signal, path):
    global ready, opened, host
    ready, opened = sync, signal
    host = load_build(path)


def guest(index, players, port, code):
    from test_club_lift import JOIN, JOIN3, JOIN4, WATCH, Player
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
            report = ride_shift(index, players, client, frame)
            ready.wait(timeout=8)
            return report
    except Exception:
        ready.abort()
        raise


def ride_shift(index, players, client, frame):
    from test_club_lift import PLAY, POLL, ROLES, SEND, WIN, WIRE, control
    rng = random.Random(69 + index)
    role, generation = frame.role, frame.generation
    check(generation and (role in ROLES[:players] if index < players else role == 3),
          "incorrect seat")
    operator = ROLES.index(role) if role != 3 else -1
    deliveries, intervals = [], []
    pickups = drops = 0
    start = time.monotonic()
    while time.monotonic() - start < 90:
        now = time.monotonic()
        check(frame.generation == generation and frame.role == role and frame.capacity == players,
              "seat changed")
        check(client.coins == 4 and client.revision == 0, "purse changed")
        check(1 <= frame.phase <= WIN, f"unexpected phase {frame.phase}")
        check(0 <= frame.car <= 224 and not frame.stairs, "car outside shaft or missed pickup")
        riders = frame.calls()
        check(len({f for r in riders for f in r[:2]}) == 6, "floor reserved twice")
        live = frame.phase == PLAY and operator >= 0
        check(all(bool(r.token) == live for r in riders), "request leak or missing token")
        if live:
            check(len({r.token for r in riders}) == 3, "shared token")
        queue = [s - 1 for s in frame.stops if s]
        check(len(set(queue)) == len(queue) and set(queue) <= {r.stop for r in riders}, "bad route")
        for r in riders:
            check(r.origin % players != r.destination % players, "no handoff")
            check(bool(r.patience) == (not r.aboard and r.stop not in queue), "patience")
        if frame.delivered != len(deliveries):
            # The doors linger for 850 ms at each stop, enough for all
            # terminals to read back each completed ride independently.
            check(frame.delivered == len(deliveries) + 1 and frame.doors and frame.car % 32 == 0,
                  "missed a drop-off")
            deliveries.append(frame.car // 32)
        if frame.phase == WIN:
            break
        action, word = POLL, 0
        if frame.phase == PLAY:
            check((frame.attendance & 15) == SIZE - players, "lost watcher")
            for r in riders:
                if r.stop % players == operator and r.stop not in queue:
                    drops += r.aboard
                    pickups += 1 - r.aboard
                    action, word = SEND, control(r, pickups + drops)
                    break
        time.sleep(rng.uniform(.04, .06))
        frame = client.send(action, generation, word)
        time.sleep(rng.uniform(.04, .06))
        intervals.append((time.monotonic() - now) * 1000)
    check(frame.phase == WIN and frame.delivered >= 6, "missed top tier")
    check(frame.served == (1 << players) - 1, "idle operator")
    check(bool(drops + pickups) == (operator >= 0), "missing action or active watcher")
    return dict(
        pid=os.getpid(), seat=client.seat, role=role, connections=len(client.rows),
        wallet=client.coins, generation=generation, delivered=frame.delivered,
        served=frame.served, stairs=frame.stairs, stops=deliveries,
        audience=frame.attendance & 15, pickups=pickups, drops=drops, frames=len(intervals),
        final=hashlib.sha256(WIRE.pack(*frame._replace(role=0, seconds=0))).hexdigest(),
        p95_ms=round(sorted(intervals)[math.ceil(.95 * len(intervals)) - 1], 2),
    )


def run(path, players=4):
    server = load_build(path)
    modules = {p.name: digest(p) for p in sorted(path.glob("*.py"))}
    ctx = mp.get_context("spawn")
    sync = ctx.Barrier(SIZE)
    with tempfile.TemporaryDirectory() as folder, serve(server, folder) as (port, code):
        with ProcessPoolExecutor(SIZE, mp_context=ctx, initializer=init,
                                 initargs=(sync, ctx.Event(), path)) as pool:
            jobs = [pool.submit(guest, i, players, port, code) for i in range(SIZE)]
            try:
                for job in as_completed(jobs, timeout=110):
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
    check(len({(r["generation"], r["final"], tuple(r["stops"])) for r in rows}) == 1, "split route")
    check({r["role"] for r in rows if r["role"] != 3} == set((1, 2, 4, 5)[:players]), "operators")
    check(modules == {p.name: digest(p) for p in sorted(path.glob("*.py"))}, "package changed")
    return dict(
        status="PASS", release=path.as_posix(), clients=rows, players=players,
        delivered=rows[0]["delivered"], stairs=rows[0]["stairs"], served=rows[0]["served"],
        server=modules, helpers={n: digest(Path(__file__).with_name(n + ".py")) for n in HELPERS},
        scope="16 local Python processes. Staggered joins and 40-60 ms delay each way. "
              "Live club clock and lift. No rendering, ticket wallet or WAN test.",
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    parser.add_argument("--players", type=int, choices=(2, 3, 4), default=4)
    args = parser.parse_args()
    print(json.dumps(run(args.build.resolve(), args.players), indent=2))
