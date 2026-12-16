"""Compare first-time admission with one busy writer using a disposable club."""
import hashlib
import json
import os
import socket
import sqlite3
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor, TimeoutError
from contextlib import closing
from pathlib import Path


def countdown(first, generation, enter, home, signup):
    """Bring the observer in while two players are counting down to play."""
    from test_club_wyrm import JOIN, POLL, WATCH
    partner = enter()
    starter = partner.send(JOIN)
    assert (starter.role, starter.phase) == (2, 2)

    def play():
        left = first.send(POLL, generation)
        right = partner.send(POLL, generation)
        assert (left.role, right.role) == (1, 2)
        assert left.generation == right.generation == generation
        return left, right

    for _ in range(9):
        play()
        time.sleep(.055)
    duration = 2.3
    with ThreadPoolExecutor(max_workers=1) as pool:
        with closing(sqlite3.connect(Path(home) / 'house.sqlite')) as db:
            db.execute("BEGIN IMMEDIATE")
            late = pool.submit(enter, True)
            assert signup.wait(4.)
            joined = time.monotonic()
            cycles = 0
            while time.monotonic() - joined < duration:
                play()
                assert not late.done()
                cycles += 1
                time.sleep(.04)
            db.rollback()
        other = late.result(timeout=4)
    spectator = other.send(WATCH)
    assert spectator.role == 3
    until = time.monotonic() + 1.1
    while time.monotonic() < until:
        left, right = play()
        spectator = other.send(POLL, generation)
        if left.phase == right.phase == spectator.phase == 3:
            break
        time.sleep(.02)
    assert left.phase == right.phase == spectator.phase == 3 and spectator.role == 3
    assert all(s.audience == 1 and s.generation == generation for s in (left, right, spectator))
    return dict(paired_exchanges=cycles, hold_seconds=duration,
                roles=[left.role, right.role, spectator.role], phase=left.phase, match=True)


def exercise(build, game, paired=False):
    sys.path.insert(0, str(build))
    import orison_club as server
    from test_club_midway import RunnerClient
    from test_club_paper import PinballClient
    from test_club_wyrm import CabinetClient, JOIN, POLL, WATCH
    assert Path(server.__file__).parent == build
    client = {"paper": PinballClient, "wyrm": CabinetClient, "midway": RunnerClient}[game]
    with tempfile.TemporaryDirectory() as home:
        host = server.Club(home)
        hub = server.Server(host, "127.0.0.1", 0)
        hub.daemon_threads = False
        worker = threading.Thread(target=hub.serve_forever, args=(.04,))
        worker.start()
        sockets = []
        signup = threading.Event()

        def enter(late=False):
            s = socket.create_connection(hub.server_address, timeout=8)
            sockets.append(s)
            challenge = server.read_exact(s, 40)
            s.sendall(server.proof(host.code, challenge, b"visitor"))
            assert server.read_exact(s, 32) == server.proof(host.code, challenge, b"band")
            key = os.urandom(32)
            s.sendall(hashlib.sha256(key).digest())
            assert server.read_exact(s, 1) == b"\x01"
            s.sendall(key)
            if late:
                signup.set()
            return client(s)

        try:
            first = enter()
            frame = first.send(JOIN)
            assert frame.role == 1
            if paired:
                return dict(game=game, **countdown(first, frame.generation, enter, home, signup))
            duration = 2.3
            with ThreadPoolExecutor(max_workers=1) as pool:
                with closing(sqlite3.connect(Path(home) / 'house.sqlite')) as db:
                    # A writer in another connection holds just the write slot.
                    # Real client messages and the club's normal clock keep running.
                    db.execute("BEGIN IMMEDIATE")
                    late = pool.submit(enter, True)
                    assert signup.wait(4.)
                    joined = time.perf_counter()
                    lag = []
                    time.sleep(.12)
                    while time.perf_counter() - joined < duration:
                        start = time.perf_counter()
                        with ThreadPoolExecutor(max_workers=1) as reader:
                            msg = reader.submit(first.send, POLL, frame.generation)
                            try:
                                received = msg.result(timeout=max(.001, duration - (start - joined)))
                            except TimeoutError:
                                db.rollback()
                                received = msg.result(timeout=4.)
                            lag.append((time.perf_counter() - start) * 1000.)
                        if not received.phase:
                            break
                        time.sleep(.04)
                    db.rollback()
                other = late.result(timeout=6.)
            spectator = other.send(WATCH)
            origin = first.send(POLL, frame.generation)
            return dict(game=game, release=str(build), hold_seconds=duration,
                        registration_ms=round((time.perf_counter()-joined)*1000.),
                        count=len(lag), maximum_ms=round(max(lag), 2),
                        operator=origin.role, spectator=spectator.role,
                        intact=(origin.generation==frame.generation and origin.role==1
                                and origin.audience==1 and spectator.role==3),
                        source=hashlib.sha256((build / "orison_club.py").read_bytes()).hexdigest(),
                        households=hashlib.sha256((build / "club_house.py").read_bytes()).hexdigest())
        finally:
            for s in sockets:
                s.close()
            hub.shutdown()
            worker.join()
            hub.server_close()
            host.house.db.close()


if __name__ == "__main__":
    build = Path(sys.argv[1]).resolve()
    print(json.dumps([exercise(build, name, "--paired" in sys.argv[2:])
                      for name in ("paper", "wyrm", "midway")]))
