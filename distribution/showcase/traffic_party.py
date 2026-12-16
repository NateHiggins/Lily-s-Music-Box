"""Sixteen independent club connections. Fifteen arrive once a car is waiting."""
from concurrent.futures import ProcessPoolExecutor
import json
import multiprocessing
import os
from pathlib import Path
import random
import sys
import tempfile
import time

from paper_gallery import check, digest
from walk_party import connect, serve

COUNT = 16


def init(stopped):
    global crossing
    crossing = stopped


def visit(index, path, port, code):
    sys.path.insert(0, str(path))
    import orison_club as host
    from test_club_road_wire import Driver, PROBE, STREET, car

    check(Path(host.__file__).parent == path, "client package")
    if index:
        check(crossing.wait(20), "no stopped driver")
    lag = random.Random(1929 + index)
    pose = (STREET, (-189. if index else -185.65, 0., -39.))
    times = []
    stopped = 0
    released = False
    with connect(host, port, code, os.urandom(32)) as link:
        client = Driver(link.sock)
        client.public = False
        client.poll(pose, PROBE)
        start = time.monotonic()
        while time.monotonic() - start < (9 if index else 18):
            time.sleep(lag.uniform(.048, .092))
            sent = time.perf_counter()
            frame = client.poll(pose)
            times.append((time.perf_counter() - sent) * 1000)
            check(client.money == (0, 4), "purse changed")
            position, flags = car(frame)
            if position == 10572 and flags == 128:
                stopped += 1
                if not index:
                    if stopped == 12:
                        crossing.set()
                    if stopped == 60:
                        break  # Walk away by disconnecting.
            elif stopped and index and position > 10772 and not flags & 128:
                released = True
                break
            elif index:
                check(stopped, "guest first missed the stop")
            elif stopped:
                raise AssertionError("driver crept forward while occupied")
        check(stopped >= 10 and (not index or released), "incomplete crossing")
        return dict(pid=os.getpid(), seat=client.seat, probes=len(times), stopped=stopped,
                    held_by_player=index == 0, released=released,
                    p95_ms=round(sorted(times)[int(.95 * len(times))], 2))


def run(path):
    sys.path.insert(0, str(path))
    import orison_club as host

    check(Path(host.__file__).parent == path == Path(host.club_traffic.__file__).parent,
          "server package")
    ctx = multiprocessing.get_context("spawn")
    with tempfile.TemporaryDirectory() as folder, serve(host, folder) as (port, code):
        with ProcessPoolExecutor(COUNT, mp_context=ctx, initializer=init,
                                 initargs=(ctx.Event(),)) as pool:
            jobs = [pool.submit(visit, i, path, port, code) for i in range(COUNT)]
            results = [job.result(timeout=40) for job in jobs]
    check(len({r["pid"] for r in results}) == COUNT, "independent clients")
    check(len({r["seat"] for r in results}) == COUNT, "distinct seats")
    return dict(status="PASS", release=str(path), clients=results,
                scope="Local private club, real time, 16 Python processes, no rendered play.",
                source={p.name: digest(p) for p in path.glob("*.py")})


if __name__ == "__main__":
    print(json.dumps(run(Path(sys.argv[1]).resolve()), indent=2))
