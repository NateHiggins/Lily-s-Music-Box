"""A full club walks all six sites, trades bench seats and returns after a restart."""

import argparse
from concurrent.futures import ProcessPoolExecutor, as_completed
from contextlib import contextmanager
import hashlib
import hmac
import json
import multiprocessing
import os
from pathlib import Path
import random
import socket
import sys
import tempfile
import threading
import time

from paper_gallery import check, digest


COUNT = 16
# Each visitor takes a turn in reach. Other visitors witness from outside
# the trigger but within hearing range. Indices are independent of seat ids.
LEADS = {0: (10, 11), 1: (12, 13), 3: (0, 1, 2, 3), 4: (4, 5, 6, 7), 5: (14, 15), 2: (8, 9)}
HELPERS = ("walk_party.py", "paper_gallery.py", "test_club_walk.py", "test_club_wyrm.py")


@contextmanager
def serve(host, records):
    club = host.Club(records)
    server = host.Server(club, "127.0.0.1", 0)
    server.daemon_threads = False
    thread = threading.Thread(target=server.serve_forever, args=(.04,))
    thread.start()
    try:
        yield server.server_address[1], club.code
    finally:
        server.shutdown()
        thread.join()
        server.server_close()
        club.house.db.close()


@contextmanager
def connect(host, port, code, key, returning=False):
    from test_club_walk import Walker

    with socket.create_connection(("127.0.0.1", port), timeout=8) as sock:
        sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        challenge = host.read_exact(sock, 40)
        sock.sendall(host.proof(code, challenge, b"visitor"))
        check(host.read_exact(sock, 32) == host.proof(code, challenge, b"band"), "handshake")
        sock.sendall(hashlib.sha256(key).digest())
        check(host.read_exact(sock, 1) == bytes([int(not returning)]), "household")
        sock.sendall(hmac.digest(key, challenge, "sha256") if returning else key)
        client = Walker(sock)
        check(client.coins == 4, "wrong opening purse")
        yield client


def init(ready):
    global barrier
    barrier = ready


def visit(index, path, port, code, key):
    sys.path.insert(0, str(path))
    import orison_club as host

    check(Path(host.__file__).parent == path, "client imported the wrong build")
    with connect(host, port, code, key) as client:
        try:
            return route(index, client)
        except Exception:
            barrier.abort()
            raise


def route(index, client):
    from test_club_walk import BOWER, SITES, STREET, WAIT

    lag = random.Random(1929 + index)
    mask = 0
    timings = []
    stops = []
    for site, leads in LEADS.items():
        tag = f"visitor {index}, site {site}"
        _, _, z, zone = SITES[site]
        sign = 1 if zone == STREET else -1
        bench = site in (3, 4)
        both = 2 if bench else 1
        # During overlap two new visitors try a full bench. At the radio
        # one visitor takes over the dial before the other walks away.
        if bench or site == 2:
            phases = [("first", .85), ("overlap", 1.8), ("next", .9)]
        else:
            phases = [("together", WAIT[site] + .7)]
        first_poll = len(timings)
        assigned = None
        longest = -1.
        early, late = 0., float("inf")
        for phase, duration in phases + [("away", .2)]:
            barrier.wait(timeout=12)
            active = {
                "together": leads, "first": leads[:both], "overlap": leads,
                "next": leads[both:], "away": (),
            }[phase]
            source = index in active
            start = time.monotonic()
            while True:
                # Observer positions stay within 3.8 m of the local speaker.
                dx, dz = 3.28 * sign, (index - 7.5) * .19
                if source:
                    dx, dz = 1.05 * sign, (leads.index(index) - .5) * .26
                    if bench and assigned is not None:
                        dx, dz = .124, (.416 if not assigned else -.416)
                before = time.monotonic()
                time.sleep(lag.uniform(.025, .045))
                sent = time.monotonic()
                frame = client.stop_at(site, dx=dx, z=z + dz, sit=site if bench and source else 0,
                                       dial=BOWER if zone == STREET else 0)
                received = time.monotonic()
                time.sleep(lag.uniform(.025, .045))
                timings.append(time.monotonic() - before)
                check(client.coins == 4, f"{tag} purse changed")
                check(frame.visits in (mask, mask | (1 << site)), f"{tag} unrelated stamp")
                mask = frame.visits
                elapsed = frame.echo[site]
                if phase != "away":
                    if elapsed >= 0:
                        # Each packet bounds the original downbeat between
                        # request send and reply receipt, minus elapsed time.
                        # A rewind across a handoff breaks this intersection.
                        early = max(early, sent - elapsed - .002)
                        late = min(late, received - elapsed + .002)
                        check(early <= late and elapsed >= longest, f"{tag} playback jumped")
                        longest = elapsed
                    else:
                        check(longest < 0, f"{tag} lost playback")
                if bench:
                    slots = frame.benches[2 * (site - 3):2 * (site - 2)]
                    if source and client.seat in slots:
                        side = slots.index(client.seat)
                        check(assigned in (None, side) and not frame.full, f"{tag} side changed")
                        assigned = side
                    if phase == "overlap" and index in leads[both:]:
                        check(frame.full and assigned is None, f"{tag} sat on another visitor")
                if time.monotonic() - start >= duration:
                    break
            if phase == "away":
                # Every source has stepped away before we test for lingering sound.
                barrier.wait(timeout=10)
                frame = client.stop_at(site, dx=3.28 * sign)
                elapsed = frame.echo[site]
                check(elapsed == -1 and not any(frame.benches), f"{tag} stale site")
            else:
                check(len(client.rows) == COUNT and elapsed > 0., f"{tag} missing company")
                if bench:
                    pair = leads[both:] if phase == "next" else leads[:both]
                    check((client.seat in slots) == (index in pair), f"{tag} seat turnover")
                    check(all(slots) and slots[0] != slots[1], f"{tag} incomplete bench")
        check(mask & (1 << site) and longest >= WAIT[site], f"{tag} discovery missing")
        stops.append((site, len(timings) - first_poll, round(longest, 3)))
    check(mask == 63, "incomplete walk")
    return dict(pid=os.getpid(), seat=client.seat, polls=len(timings), mask=mask,
                p95=round(sorted(timings)[int(.95 * len(timings))] * 1000, 1), stops=stops)


def run(path):
    sys.path.insert(0, str(path))
    import orison_club as host
    from test_club_walk import OFF

    check(Path(host.__file__).parent == path == Path(host.club_walk.__file__).parent,
          "wrong package")
    modules = {p.name: digest(p) for p in path.glob("*.py")}
    helpers = {n: digest(Path(__file__).with_name(n)) for n in HELPERS}
    ctx = multiprocessing.get_context("spawn")
    sync = ctx.Barrier(COUNT)
    keys = [os.urandom(32) for _ in range(COUNT)]
    with tempfile.TemporaryDirectory() as folder:
        with serve(host, folder) as (port, code):
            with ProcessPoolExecutor(COUNT, mp_context=ctx, initializer=init, initargs=(sync,)) as pool:
                jobs = [pool.submit(visit, i, path, port, code, key) for i, key in enumerate(keys)]
                try:
                    for job in as_completed(jobs, timeout=90):
                        try:
                            job.result()
                        except threading.BrokenBarrierError:
                            continue
                    rows = [job.result() for job in jobs]
                finally:
                    sync.abort()
        check(len({r["pid"] for r in rows}) == COUNT, "independent clients")
        check(len({r["seat"] for r in rows}) == COUNT, "unique seats")
        # Reopen the actual server with the same files and a new invitation.
        # Log back in reverse order, then read the old stamps over TCP.
        with serve(host, folder) as (port, code):
            for key, row in reversed(list(zip(keys, rows))):
                with connect(host, port, code, key, returning=True) as visitor:
                    frame = visitor.stop_at(1, dx=4.)
                    check(frame == OFF._replace(visits=63), "restart carried a timer or lost stamps")
                    check(visitor.coins == 4, "purse after restart")
                    row.update(restored=frame.visits, pennies=visitor.coins)
    stops = []
    for group in zip(*(row.pop("stops") for row in rows)):
        site = group[0][0]
        stops.append(dict(site=site, sources=[rows[i]["seat"] for i in LEADS[site]],
                          polls=sum(item[1] for item in group), seconds=min(item[2] for item in group)))
    check(modules == {p.name: digest(p) for p in path.glob("*.py")}, "package changed")
    return dict(status="PASS", release=path.as_posix(), clients=rows, sites=stops, server=modules,
                helpers=helpers, scope="Loopback, real clock, 25–45 ms before and after each poll. "
                "Playback timing checked, no rendered views or sound output.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    print(json.dumps(run(parser.parse_args().build.resolve()), separators=(",", ":")))
