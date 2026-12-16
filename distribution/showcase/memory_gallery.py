"""Watch sixteen local processes solve one live, shuffled Sand-Glass board."""
import argparse
import hashlib
import json
import math
import multiprocessing as mp
import os
from pathlib import Path
import random
import socket
import sys
import tempfile
import threading
import time

from paper_gallery import SIZE, check, digest


ROLES = (1, 2, 4, 5)


def choose(frame, seen):
    """Each visitor remembers only faces seen on their own connection."""
    down = [i for i, value in enumerate(frame.board) if not value]
    if frame.first:
        face = frame.board[frame.first - 1]
        for i in down:
            if seen.get(i) == face:
                return i
    else:
        singles = {}
        for i in down:
            if i in seen:
                if seen[i] in singles:
                    return singles[seen[i]]
                singles[seen[i]] = i
    return next((i for i in down if i not in seen), down[0])


def guest(index, path, port, code, ready, opened, reports, players):
    sys.path.insert(0, str(path))
    import orison_club as club
    from test_club_memory import JOIN, JOIN3, JOIN4, WATCH, POLL, FLIP, PLAY, WIN, Player, control
    check(Path(club.__file__).parent == path, "different server package")
    rng = random.Random(index + 47)
    with socket.create_connection(("127.0.0.1", port), timeout=7) as sock:
        sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        challenge = club.read_exact(sock, 40)
        sock.sendall(club.proof(code, challenge, b"visitor"))
        check(club.read_exact(sock, 32) == club.proof(code, challenge, b"band"), "proof")
        key = os.urandom(32)
        sock.sendall(hashlib.sha256(key).digest())
        check(club.read_exact(sock, 1) == b"\x01", "expected fresh household")
        sock.sendall(key)
        client = Player(sock)
        ready.wait(timeout=15)
        if index == 0:
            frame = client.send({2: JOIN, 3: JOIN3, 4: JOIN4}[players])
            opened.set()
        else:
            check(opened.wait(timeout=5), "no host player")
            time.sleep(.025 * index)
            frame = client.send(JOIN if index < players else WATCH)
        role, g = frame.role, frame.generation
        check(g and (role in ROLES[:players] if index < players else role == 3), "seat allocation")
        seen, peeks = {}, {}
        intervals = []
        flips = 0
        start = time.monotonic()
        while time.monotonic() - start < 60:
            now = time.monotonic()
            check(frame.generation == g and frame.role == role and frame.capacity == players, "seat changed")
            check(frame.mask.bit_count() == frame.matched * 2, "match count")
            for i, value in enumerate(frame.board):
                visible = bool(frame.mask & (1 << i)) or i + 1 in (frame.first, frame.second)
                check(bool(value) == visible, "face visibility")
                if value:
                    check(1 <= value <= 8 and seen.setdefault(i, value) == value, "face changed")
            if frame.phase == WIN:
                break
            check(1 <= frame.phase <= PLAY, "round lost or abandoned")
            op, word = POLL, 0
            if frame.phase == PLAY:
                check(frame.attendance & 15 == SIZE - players, "lost watcher")
                check(frame.player == (frame.token - 1) % players, "turn order")
                if frame.second:
                    peek = (frame.first, frame.second, frame.mask, frame.board.hex())
                    check(peeks.setdefault(frame.tries, peek) == peek, "unstable reveal")
                elif role == ROLES[frame.player]:
                    time.sleep(rng.uniform(.14, .24))
                    op, word = FLIP, control(frame.token, choose(frame, seen))
                    flips += 1
            time.sleep(rng.uniform(.04, .06))
            frame = client.send(op, g, word)
            time.sleep(rng.uniform(.04, .06))
            intervals.append((time.monotonic() - now) * 1000)
        check(frame.phase == WIN and frame.mask == 65535 and frame.matched == 8, "incomplete round")
        check(sorted(frame.board) == sorted(list(range(1, 9)) * 2), "invalid deck")
        check(len(peeks) == frame.tries, "missed a reveal")
        check(client.coins == 4 and client.revision == 0, "household changed")
        reports.put(dict(
            pid=os.getpid(), seat=client.seat, role=role, connections=len(client.rows),
            wallet=client.coins, generation=g, attempts=frame.tries, matched=frame.matched,
            audience=frame.attendance & 15, print_index=frame.print_index,
            flips=flips, frames=len(intervals), board=frame.board.hex(),
            reveals=hashlib.sha256(json.dumps(peeks, sort_keys=True).encode()).hexdigest(),
            p95_ms=round(sorted(intervals)[math.ceil(.95 * len(intervals)) - 1], 2),
        ))
        ready.wait(timeout=6)


def run(path, players=4):
    sys.path.insert(0, str(path))
    import orison_club as host
    check(Path(host.__file__).parent == path, "build folder")
    check(Path(host.club_memory.__file__).parent == path, "memory host source")
    modules = {p.name: digest(p) for p in sorted(path.glob("*.py"))}
    ctx = mp.get_context("spawn")
    with tempfile.TemporaryDirectory() as folder:
        club = host.Club(folder)
        server = host.Server(club, "127.0.0.1", 0)
        server.daemon_threads = False
        thread = threading.Thread(target=server.serve_forever, args=(.04,))
        thread.start()
        ready, opened, reports = ctx.Barrier(SIZE), ctx.Event(), ctx.Queue()
        workers = []
        try:
            for index in range(SIZE):
                proc = ctx.Process(target=guest, args=(
                    index, path, server.server_address[1], club.code, ready, opened, reports, players,
                ))
                proc.start()
                workers.append(proc)
            stop = time.monotonic() + 82
            rows = sorted([reports.get(timeout=max(0, stop - time.monotonic())) for _ in workers],
                          key=lambda r: r["seat"])
            for proc in workers:
                proc.join(max(0, stop - time.monotonic()))
                check(proc.exitcode == 0, "client did not finish cleanly")
        finally:
            for proc in workers:
                if proc.is_alive():
                    proc.terminate()
                    proc.join()
            reports.close()
            server.shutdown()
            thread.join()
            server.server_close()
            club.house.db.close()
    check(len({r["pid"] for r in rows}) == SIZE, "client independence")
    check(len({r["seat"] for r in rows}) == SIZE, "seat reuse")
    check(all(r["connections"] == SIZE and r["audience"] == SIZE - players for r in rows), "attendance")
    check(len({(r["generation"], r["print_index"], r["board"], r["reveals"]) for r in rows}) == 1,
          "split board or reveal history")
    counts = {r["role"]: r["flips"] for r in rows if r["role"] != 3}
    check(set(counts) == set(ROLES[:players]) and max(counts.values()) - min(counts.values()) <= 1,
          "unbalanced turns")
    check(sum(counts.values()) == rows[0]["attempts"] * 2, "flip total")
    return {
        "status": "PASS", "players": players, "clients": rows, "release": path.as_posix(),
        "scope": "16 local Python processes. 40-60 ms delay each way, staggered arrivals, live host clock. No renderer, ticket wallet or WAN test.",
        "helpers": {name: digest(Path(__file__).with_name(name)) for name in (
            "memory_gallery.py", "paper_gallery.py", "test_club_memory.py", "test_club_wyrm.py",
        )},
        "server": modules,
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    parser.add_argument("--players", type=int, choices=(2, 3, 4), default=4)
    args = parser.parse_args()
    print(json.dumps(run(args.build.resolve(), args.players), indent=2))
