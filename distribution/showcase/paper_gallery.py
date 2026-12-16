"""Run a full Paper Jam gallery against a packaged club on loopback.

Use --arcade to play all three cabinets in the same club at the same time.
Sixteen independent Python processes, no graphics. Delays on command submission
and presentation approximate a slower client. The server clock is untouched.
"""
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

SIZE = 16


def check(ok, why):
    if not ok:
        raise RuntimeError(why)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def guest(index, path, port, code, ready, seats, reports, games, done):
    group, player = index % len(games), index // len(games)
    game, seated = games[group], seats[group]
    expected = len(range(group, SIZE, len(games))) - 2
    sys.path.insert(0, str(path))
    import orison_club as club
    from test_club_paper import BOTH, FLIP, JOIN, POLL, REST, WATCH, PinballClient
    from test_club_midway import JUMP, RunnerClient
    from test_club_wyrm import PULSE, UP, DOWN, LEFT, CabinetClient
    check(Path(club.__file__).parent == path, "different server package")
    # No customer profile, invitation or cached key is used.
    with socket.create_connection(("127.0.0.1", port), timeout=7) as s:
        s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        challenge = club.read_exact(s, 40)
        s.sendall(club.proof(code, challenge, b"visitor"))
        check(club.read_exact(s, 32) == club.proof(code, challenge, b"band"), "proof")
        key = os.urandom(32)
        s.sendall(hashlib.sha256(key).digest())
        check(club.read_exact(s, 1) == b"\x01", "expected fresh household")
        s.sendall(key)
        client = {"paper": PinballClient, "midway": RunnerClient, "wyrm": CabinetClient}[game](s)
        ready.wait(timeout=10)
        if player == 0:
            frame = client.send(JOIN)
            seated.set()
        else:
            check(seated.wait(timeout=5), "no left operator")
            frame = client.send(JOIN if player == 1 else WATCH)
        role = min(3, player + 1)
        check(frame.role == role and frame.generation, "seat allocation")
        g = frame.generation
        rng = random.Random(215 + index)
        seq = 0
        intervals = []
        crowd = 0
        travel = 0.
        released = None
        pressed = None
        first = time.monotonic()
        hit = None
        end = None
        jumped = -1
        while time.monotonic() - first < 32.:
            start = time.monotonic()
            if frame.phase == 4 and game != "paper":
                hit = frame
                break
            if frame.phase == 4:
                if hit is None:
                    hit = frame
                check((frame.score, frame.tick) == (hit.score, hit.tick), "moving result")
                if frame.lights == 7 and frame.y < hit.y - 20.:
                    end = frame
                    break
            check(frame.phase <= 4, "round ended without return")
            op = POLL
            if frame.phase == 3:
                crowd = max(crowd, frame.audience)
            if frame.phase == 3 and game == "midway":
                obstacle = frame.target()
                number = frame.cleared + 3 - frame.tickets
                # Aim for the apex after the two simulated half trips plus
                # half of one input interval. Only the rack seen here counts.
                if (role == obstacle.role and number != jumped
                        and (obstacle.x - 148.) / frame.speed <= .57):
                    jumped = number
                    op = JUMP
            elif frame.phase == 3 and game == "wyrm":
                if role == 1 and seq == 0 and frame.tick == 12:
                    op = DOWN
                elif role == 1 and seq == 1 and frame.tick == 13:
                    op = LEFT
                elif role == 2 and not seq:
                    op = PULSE
                elif role == 2 and seq == 1 and frame.tick >= 4:
                    op = UP
            elif frame.phase == 3:
                travel = max(travel, 426. - frame.y)
                if role == 2:
                    if not seq:
                        op = BOTH
                    elif seq == 1 and frame.charge == 255:
                        op = FLIP
                if role == 1:
                    if not seq:
                        op = FLIP
                    elif seq == 1 and frame.score >= 1000 and (
                        math.hypot(frame.x - 251., frame.y - 379.) < 3.
                        and math.hypot(frame.vx, frame.vy) < 16.
                    ):
                        released = start
                        op = REST
                    elif seq == 2 and start - released >= .365:
                        pressed = start
                        op = FLIP
            seq += int(op != POLL)
            # Time on either side of the request. No server timer patch,
            # no process gets a score, address or playfield from another.
            time.sleep(rng.uniform(.040, .060))
            frame = client.send(op, g, 0 if op == POLL else seq)
            time.sleep(rng.uniform(.040, .060))
            intervals.append((time.monotonic() - start) * 1000.)
            check(frame.generation == g and frame.role == role, "role changed")
        check(hit and crowd == expected, f"incomplete {game} round")
        if game == "paper":
            check(end and travel > 250, "missing curtain")
            check(hit.score >= 1000 and hit.credit & 3 == 3 and hit.credit >> 2 == 1, "return")
            score = hit.score
        elif game == "midway":
            check(hit.cleared == 12 and hit.tickets == 3, "relay missed a jump")
            score = hit.notes
        else:
            check(hit.slams == 1 and hit.score == 5, "missing slam")
            score = hit.score
        check(hit.paid == int(role != 3) and client.coins == 4 + hit.paid, "prize")
        reports.put(dict(
            pid=os.getpid(), seat=client.seat, role=role, connections=len(client.rows),
            game=game, score=score, tick=hit.tick, wallet=client.coins, paid=hit.paid,
            audience=crowd, frames=len(intervals), rise=round(hit.y - end.y, 2) if end else None,
            pulse=round(1000. * (pressed - released), 2) if pressed else None,
            p95_ms=round(sorted(intervals)[math.ceil(.95 * len(intervals)) - 1], 2),
        ))
        # Keep every household on the floor until the last view confirms.
        # The runner takes longer than pinball and the flip tiles. Keep
        # finished players in the arcade, with live positions, until then.
        if len(games) > 1:
            until = time.monotonic() + 36.
            while not done.is_set():
                if game == "midway" and role == 1:
                    done.set()
                else:
                    client.ordinary()
                    time.sleep(.15)
                check(time.monotonic() < until, "no Midway finish")
        ready.wait(timeout=6)


def run(path, arcade=False):
    games = ("paper", "wyrm", "midway") if arcade else ("paper",)
    sys.path.insert(0, str(path))
    import orison_club as host
    sources = sorted(path.glob("*.py"))
    check(Path(host.__file__).parent == path, "build folder")
    check(Path(host.club_paper.__file__).parent == path, "pinball host source")
    modules = {p.name: digest(p) for p in sources}
    ctx = mp.get_context("spawn")
    with tempfile.TemporaryDirectory() as folder:
        club = host.Club(folder)
        server = host.Server(club, "127.0.0.1", 0)
        server.daemon_threads = False
        thread = threading.Thread(target=server.serve_forever, args=(.04,))
        thread.start()
        ready, reports = ctx.Barrier(SIZE), ctx.Queue()
        seated = [ctx.Event() for _ in games]
        done = ctx.Event()
        workers = []
        try:
            for index in range(SIZE):
                proc = ctx.Process(target=guest, args=(
                    index, path, server.server_address[1], club.code, ready, seated, reports, games, done,
                ))
                proc.start()
                workers.append(proc)
            stop = time.monotonic() + 50
            for proc in workers:
                proc.join(max(0, stop - time.monotonic()))
                check(proc.exitcode == 0, "client did not finish cleanly")
            rows = sorted([reports.get(timeout=1) for _ in workers], key=lambda r: r["seat"])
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
        check(all(r["connections"] == SIZE for r in rows), "missing participant")
        for game in games:
            group = [r for r in rows if r["game"] == game]
            check(len({(r["tick"], r["score"]) for r in group}) == 1, f"split {game} verdict")
            check(sum(r["paid"] for r in group) == 2, f"{game} payout count")
    return {
        "status": "PASS", "clients": rows, "release": path.as_posix(),
        "scope": "16 scripted Python clients, local sockets, 40–60 ms artificial delay on each side of each exchange. No renderer or actual WAN.",
        "helpers": {name: digest(Path(__file__).with_name(name)) for name in (
            "paper_gallery.py", "test_club_paper.py", "test_club_wyrm.py", "test_club_midway.py",
        )},
        "server": modules,
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    parser.add_argument("--arcade", action="store_true")
    args = parser.parse_args()
    print(json.dumps(run(args.build.resolve(), args.arcade), indent=2))
