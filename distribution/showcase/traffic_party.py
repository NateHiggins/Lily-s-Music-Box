"""Sixteen independent club connections. Fifteen arrive once a car is waiting."""
import argparse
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


def init(stopped, ready):
    global crossing, witnesses
    crossing, witnesses = stopped, ready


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


def avenue_visit(index, path, port, code):
    """Drive only the pedestrian pose. Read a real departure from the wire."""
    sys.path.insert(0, str(path))
    import orison_club as host
    from test_club_avenue_wire import HERE, QUERY, STREET, Visitor, main

    check(Path(host.__file__).parent == path, "avenue client package")
    if index:
        check(crossing.wait(100), "no stopped avenue driver")
        time.sleep(.04 * index)
    # The first seat stands in the westbound lane. Arrivals stay on the
    # near pavement, where they can see the queue but never hold it.
    pose = (STREET, ((index - 8) * .7, 0., 3.)) if index else HERE
    lag = random.Random(1929 + index)
    times = []
    held = None
    stopped = 0
    moved = 0
    with connect(host, port, code, os.urandom(32)) as link:
        client = Visitor(link.sock)
        client.public = False
        client.view(pose, QUERY)
        start = time.monotonic()
        while time.monotonic() - start < (14 if index else 95):
            time.sleep(lag.uniform(.048, .092))
            sent = time.perf_counter()
            frame = client.view(pose)
            times.append((time.perf_counter() - sent) * 1000)
            check(client.money == (0, 4), "avenue purse changed")
            check(frame[0] == 1 and frame[1] <= 12 and frame[2] <= 12, "avenue frame")
            cars = main(frame)
            if held is None:
                held = next((t for t in cars.values() if t[2] & 9 == 9 and t[6] == 0), None)
                if held is None:
                    check(not index, "arrival missed the waiting driver")
                    continue
            trip = cars.get(held[0])
            check(trip and trip[:2] == held[:2] and trip[3:5] == held[3:5]
                  and trip[2] & 3 == held[2] & 3, "lost or replaced avenue driver")
            if trip[2] & 8:
                check(trip == held and trip[2] & 16, "creep or no brake while occupied")
                stopped += 1
                if index:
                    if stopped == 12:
                        with witnesses.get_lock():
                            witnesses.value += 1
                elif stopped == 12:
                    crossing.set()
                elif witnesses.value == COUNT - 1:
                    break  # Disconnect only after all 15 guests saw the held journey.
            else:
                check(index and stopped >= 12 and witnesses.value == COUNT - 1,
                      "premature release")
                check(trip[5] >= held[5] + moved, "avenue driver reversed")
                moved = trip[5] - held[5]
                if moved >= 200 and trip[6] > 0:
                    break
        check(stopped >= 12 and witnesses.value == COUNT - 1 and (not index or moved >= 200),
              "incomplete avenue crossing")
        return dict(pid=os.getpid(), seat=client.seat, probes=len(times), stopped=stopped,
                    held_by_player=index == 0, released=moved >= 200, moved_cm=moved,
                    journey=held[0], kind=held[1], held_cm=held[5], held_wire=held,
                    p95_ms=round(sorted(times)[int(.95 * len(times))], 2))


def run(path, avenue=False):
    sys.path.insert(0, str(path))
    import orison_club as host

    check(Path(host.__file__).parent == path == Path(host.club_traffic.__file__).parent,
          "server package")
    if avenue:
        check(Path(host.club_avenue.__file__).parent == path, "avenue server package")
    route = avenue_visit if avenue else visit
    ctx = multiprocessing.get_context("spawn")
    with tempfile.TemporaryDirectory() as folder, serve(host, folder) as (port, code):
        with ProcessPoolExecutor(COUNT, mp_context=ctx, initializer=init,
                                 initargs=(ctx.Event(), ctx.Value("i", 0))) as pool:
            jobs = [pool.submit(route, i, path, port, code) for i in range(COUNT)]
            results = [job.result(timeout=115 if avenue else 40) for job in jobs]
    check(len({r["pid"] for r in results}) == COUNT, "independent clients")
    check(len({r["seat"] for r in results}) == COUNT, "distinct seats")
    if avenue:
        check(len({r["held_wire"] for r in results}) == 1, "different stopped journeys")
        check(sum(r["released"] for r in results) == COUNT - 1, "incomplete departure")
    return dict(status="PASS", release=str(path), clients=results,
                scope="Local private club, real time, 16 Python processes, no rendered play.",
                source={p.name: digest(p) for p in path.glob("*.py")})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("release", type=Path)
    parser.add_argument("--avenue", action="store_true", help="cross the main trolley avenue")
    args = parser.parse_args()
    print(json.dumps(run(args.release.resolve(), args.avenue), indent=2))
