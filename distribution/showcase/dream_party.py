"""Sixteen local Python clients playing the six shared dreams on the packaged club."""
import argparse
from collections import Counter
from concurrent.futures import ProcessPoolExecutor
import hashlib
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


def controls(frame):
    """Use only the drawing data the server last returned."""
    from test_club_dreams import HOLD, STRIKE, PAUSED
    if frame.ready != 3 or frame.age < 0 or frame.flags & PAUSED:
        return 0
    held = frame.flags & (1 << frame.role)
    other = frame.flags & (1 << (1 - frame.role))
    main = frame.lead == frame.role
    hold = HOLD if held else HOLD | STRIKE
    dial = frame.dial
    if frame.case == 0:
        if frame.count < 3:
            if not main:
                return hold
            if other and frame.age >= frame.count * .84:
                return STRIKE
    elif frame.case == 1:
        if (main and .25 < frame.progress < .76) or (not main and not frame.progress):
            return STRIKE
    elif frame.case == 2:
        if main and dial < (.55 if held else .43):
            return hold
        if not main and .36 <= dial <= .64:
            return hold
    elif frame.case == 3:
        if main and .39 < dial < .60 and not frame.count:
            return STRIKE
        if not main and frame.count:
            return hold
    elif frame.case == 4:
        if .37 < dial < .63:
            if not main:
                return hold
            if other and .62 < frame.progress < .86:
                return STRIKE
    elif not frame.count or frame.count == 1 << (1 - frame.role):
        return STRIKE
    return 0


def init(ready):
    global barrier
    barrier = ready


def play(index, path, port, code):
    sys.path.insert(0, str(path))
    import orison_club as club
    from test_club_dreams import Caller, DONE
    check(Path(club.__file__).parent == path, "wrong package")
    delay = random.Random(215 + index)
    with socket.create_connection(("127.0.0.1", port), timeout=8) as sock:
        sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        challenge = club.read_exact(sock, 40)
        sock.sendall(club.proof(code, challenge, b"visitor"))
        check(club.read_exact(sock, 32) == club.proof(code, challenge, b"band"), "handshake")
        secret = os.urandom(32)
        sock.sendall(hashlib.sha256(secret).digest())
        check(club.read_exact(sock, 1) == b"\x01", "household")
        sock.sendall(secret)
        player = Caller(sock)
        check(player.coins == 4, "opening purse")
        receipts = []
        for case in range(6):
            barrier.wait(timeout=25)
            first = index < COUNT // 2
            if first:
                waiting = player.join(case, helper=True)
                check(waiting.ready == 1, "two veterans matched")
            barrier.wait(timeout=8)
            if not first:
                player.join(case)
            start = time.monotonic()
            queries = 0
            while True:
                f = player.frame
                check(f.generation and f.case == case and not player.rows, "room privacy or lost call")
                if f.flags & DONE:
                    break
                check(time.monotonic() - start < 20, f"stalled at case {case}, {f}")
                action = controls(f)
                time.sleep(delay.uniform(.025, .045))
                player.poll(action)
                queries += 1
                time.sleep(delay.uniform(.025, .045))
            check(f.lead == 1 and f.role == int(not first), "wrong player leading")
            check(f.paid == 3 and player.coins == 7 + 3 * case, "incorrect reward")
            receipts.append(dict(generation=f.generation, lead=f.lead, role=f.role, wallet=player.coins,
                                 polls=queries, duration=round(f.age, 3)))
            player.ordinary()
            question = player.delivery(case)
            check(not player.rows, "private question exposed a roster")
            if first:
                check(not question.generation, "helper received a private question")
            else:
                check(question.generation == f.generation and question.case == case
                      and question.reserved == 1 and question.flags == DONE,
                      "missing personal question")
        barrier.wait(timeout=10)
        return dict(pid=os.getpid(), seat=player.seat, calls=receipts)


def run(path):
    sys.path.insert(0, str(path))
    import orison_club as host
    check(Path(host.club_dreams.__file__).parent == path, "wrong phone module")
    ctx = multiprocessing.get_context("spawn")
    with tempfile.TemporaryDirectory() as folder:
        club = host.Club(folder)
        server = host.Server(club, "127.0.0.1", 0)
        server.daemon_threads = False
        thread = threading.Thread(target=server.serve_forever, args=(.04,))
        thread.start()
        sync = ctx.Barrier(COUNT)
        try:
            with ProcessPoolExecutor(COUNT, mp_context=ctx, initializer=init, initargs=(sync,)) as pool:
                jobs = [pool.submit(play, i, path, server.server_address[1], club.code)
                        for i in range(COUNT)]
                try:
                    rows = [job.result(timeout=150) for job in jobs]
                finally:
                    sync.abort()
        finally:
            server.shutdown()
            thread.join()
            server.server_close()
            club.house.db.close()
        check(len({r["pid"] for r in rows}) == COUNT, "independent clients")
        check(len({r["seat"] for r in rows}) == COUNT, "independent seats")
        pairs = Counter(c["generation"] for r in rows for c in r["calls"])
        check(len(pairs) == 6 * COUNT // 2 and set(pairs.values()) == {2}, "isolated pairs")
        # A cold restart must agree with all clients.
        again = host.Club(folder)
        try:
            db = again.house.db
            check(db.execute("SELECT COUNT(*) FROM resident WHERE pennies=22").fetchone()[0]
                  == COUNT, "persisted purses")
            check(db.execute("SELECT COUNT(*) FROM dream_prize").fetchone()[0]
                  == 6 * COUNT, "persisted rewards")
            check(db.execute("SELECT COUNT(*) FROM dream_balance").fetchone()[0] == 0,
                  "paid cases still owe pennies")
            pending = db.execute(
                "SELECT episode, generation FROM dream_delivery WHERE pending=1"
            ).fetchall()
            check(Counter(pending) == Counter(
                (episode, call["generation"]) for row in rows
                for episode, call in enumerate(row["calls"]) if call["role"] == 1
            ), "private questions changed across restart")
        finally:
            again.house.db.close()
    return dict(status="PASS", release=path.as_posix(), clients=rows, pairs=len(pairs),
                pending_questions=len(pending), unpaid=0,
                server={p.name: digest(p) for p in path.glob("*.py")},
                helpers={n: digest(Path(__file__).with_name(n)) for n in (
                    "dream_party.py", "paper_gallery.py", "test_club_dreams.py", "test_club_wyrm.py"
                )})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    print(json.dumps(run(parser.parse_args().build.resolve())))
