"""Open House public calls. Independent loopback processes and temporary profiles only."""
import argparse
from collections import Counter
from concurrent.futures import ProcessPoolExecutor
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

from dream_party import controls, init
import dream_party
from paper_gallery import check, digest


class Guest:
    def __init__(self, port, profile, returning, index):
        import orison_club as host
        from club_house import ACTION
        self.host = host
        self.random = random.Random(800 + index)
        self.sock = socket.create_connection(("127.0.0.1", port), timeout=8)
        self.sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        if not returning:
            profile.write_bytes(os.urandom(32))
        nonce = self.take(40)
        protocol = b"open-house-v1"
        key = hmac.digest(profile.read_bytes(), protocol + nonce[:16], "sha256")
        self.sock.sendall(hmac.digest(protocol, nonce + protocol + b"visitor", "sha256"))
        check(self.take(32) == hmac.digest(protocol, nonce + protocol + b"band", "sha256"), "club")
        self.sock.sendall(hashlib.sha256(key).digest())
        check(self.take(1) == bytes([int(not returning)]), "profile changed")
        self.sock.sendall(hmac.digest(key, nonce, "sha256") if returning else key)
        self.seat = None
        self.send(ACTION.pack(0, 0x58, 0, 0), probe=True)

    def take(self, size):
        return self.host.read_exact(self.sock, size)

    def send(self, command=None, probe=False, interrupt=False):
        from club_house import HOME, DETAIL, NONE
        from club_pool import FELT, IDLE
        from test_club_dreams import APARTMENTS, Frame, WIRE
        host = self.host
        cmd = command or NONE
        at_phone = cmd[0] == 41
        floor, x = APARTMENTS[cmd[1] & 7] if at_phone else (0, 0)
        row = host.ROW.pack(0, x, -84 + floor * 3.4, -4., 0., 253 if at_phone else 255,
                            0, 0, 255, 0, 0, 0, 0)
        time.sleep(self.random.uniform(.025, .045))
        self.sock.sendall(row + cmd + IDLE + host.OBSERVE + (b"\x80" if probe else b"\xc0\x00"))
        if interrupt:
            # A single framing byte proves the host processed the request.
            # Lose the rest before decoding any wallet or completion data.
            self.take(1)
            self.sock.close()
            return
        header = host.HEADER.unpack(self.take(host.HEADER.size))
        check(header[0] and self.seat in (None, header[0]), "moved seat")
        self.seat = header[0]
        check(header[2] == 0, "a private room sent a roster")
        self.wallet = HOME.unpack(self.take(HOME.size))[1]
        self.take(DETAIL.size + FELT.size + host.SHOW.size)
        frame = Frame(*WIRE.unpack(self.take(WIRE.size))) if at_phone else None
        board = self.take(176)
        check(board[4] == header[1] == 1, "hidden players named in public count")
        if probe:
            check(header[4] == 238, "call directory negotiation")
        else:
            self.take(12 + (15 if header[4] & 16 else 0))
            self.openings = self.take(11)[-1]
            check(self.openings < 64, "unknown directory bits")
        time.sleep(self.random.uniform(.025, .045))
        return frame

    def call(self, number, bits, generation, sequence, interrupt=False):
        from club_house import ACTION
        return self.send(ACTION.pack(41, number | bits, generation, sequence), interrupt=interrupt)


def play(index, folder, kit, port, restart):
    sys.path.insert(0, str(kit))
    from test_club_dreams import DONE, HELPER, ASK, OFF
    sync = dream_party.barrier
    profile = folder / ("visitor_%02d.key" % index)
    p = Guest(port, profile, restart, index)
    helper = index >= 8
    results = []
    try:
        check(p.wallet == (22 if restart else 4), "wrong opening purse")
        sync.wait(14)
        if restart:
            for n in range(6):
                response = p.call(n, 112, 0, 0)
                expected = not helper and n == index % 6
                check(bool(response.generation) == expected and not p.openings, "private bookmark")
                if expected:
                    check(response.flags == DONE and response.reserved == 1 and response.case == n,
                          "wrong answer on restart")
                    check(p.call(n, 112, response.generation, 0) == OFF, "restart receipt")
                    results.append(response.generation)
            sync.wait(12)
            return dict(pid=os.getpid(), recovered=results, wallet=p.wallet)
        lost_seat = None
        for n in range(6):
            sync.wait(25)
            first = index == n
            seq = 1
            if first:
                f = p.call(n, ASK, 0, seq)
                check(f.ready == 1 and not p.openings, "unrequested listing")
            else:
                p.send()
                check(not p.openings, "first press must wait privately")
            sync.wait(6)
            if first:
                seq += 1
                f = p.call(n, 48, f.generation, seq)
                check(not p.openings, "caller sees own post")
            else:
                start = time.monotonic()
                while True:
                    p.send()
                    if p.openings == 1 << n:
                        break
                    check(time.monotonic() - start < 3, "missing announcement")
            sync.wait(6)
            # All helpers saw the request and set out for the same phone.
            if helper:
                f = p.call(n, ASK | HELPER, 0, seq)
            sync.wait(6)
            if not helper and not first:
                f = p.call(n, ASK, 0, seq)
                check(f.ready == 3, "waiting helper not paired")
            start = time.monotonic()
            while not f.flags & DONE:
                check(f.generation and f.case == n and time.monotonic() - start < 22,
                      f"lost call {index} / {n} / {f}")
                seq += 1
                move = controls(f)
                if n == 5 and not helper:
                    # Wait for the other shutter, then lose all eight replies.
                    if f.count == 1 << (1 - f.role) and move:
                        lost_seat = p.seat
                        p.call(n, move, f.generation, seq, interrupt=True)
                        time.sleep(.25)
                        p = Guest(port, profile, True, index)
                        check(p.seat != lost_seat and p.wallet == 22, "no paid return")
                        recovered = p.call(n, 112, 0, 0)
                        check(recovered.generation == f.generation and recovered.flags == DONE
                              and recovered.reserved == 1, "lost reply after reconnect")
                        break
                    move = 0
                f = p.call(n, move | (HELPER if helper else 0), f.generation, seq)
            if not lost_seat:
                check(f.paid == 3, "missing deposit")
            check(not p.openings and p.wallet == 7 + n * 3, "reward or stale ad")
            check((f.role == f.lead) != helper, "helper became lead")
            results.append([f.generation, f.role, p.wallet])
            p.send()
            note = p.call(n, 112, 0, 0)
            if helper:
                check(note == OFF, "helper received a private reply")
            else:
                check(note.generation == f.generation, "question missing")
                if n != index % 6:
                    check(p.call(n, 112, note.generation, 0) == OFF, "receipt missing")
        sync.wait(15)
        return dict(pid=os.getpid(), calls=results, disconnected=lost_seat, seat=p.seat)
    except BaseException:
        sync.abort()
        raise
    finally:
        p.sock.close()


def session(kit, folder, restart):
    import orison_club as host
    ctx = multiprocessing.get_context("spawn")
    sync = ctx.Barrier(16)
    club = host.Club(folder, open_house=True)
    server = host.Server(club, "127.0.0.1", 0)
    server.daemon_threads = False
    thread = threading.Thread(target=server.serve_forever, args=(.04,))
    thread.start()
    try:
        with ProcessPoolExecutor(16, mp_context=ctx, initializer=init, initargs=(sync,)) as pool:
            jobs = [pool.submit(play, i, folder, kit, server.server_address[1], restart)
                    for i in range(16)]
            try:
                rows = [job.result(timeout=180) for job in jobs]
            except BaseException:
                sync.abort()
                for task in jobs:
                    if task.done() and task.exception():
                        print(task.exception(), file=sys.stderr)
                raise
    finally:
        server.shutdown()
        thread.join()
        server.server_close()
        club.house.db.close()
    check(len({r["pid"] for r in rows}) == 16, "not independent")
    return rows


def run(kit):
    sys.path.insert(0, str(kit))
    import orison_club as host
    check(Path(host.__file__).parent == kit and Path(host.club_dreams.__file__).parent == kit,
          "not testing the package")
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        original = session(kit, folder, False)
        groups = Counter((n, f[0]) for r in original for n, f in enumerate(r["calls"]))
        check(len(groups) == 48 and set(groups.values()) == {2}, "mismatched pairs")
        check(sum(r["disconnected"] is not None for r in original) == 8, "expected eight losses")
        check(len({r["seat"] for r in original}) == 16, "duplicate seat")
        restored = session(kit, folder, True)
        for i, visitor in enumerate(restored):
            expect = [original[i]["calls"][i % 6][0]] if i < 8 else []
            check(visitor["recovered"] == expect, "recovered a different call")
        club = host.Club(folder, open_house=True)
        try:
            db = club.house.db
            for table, count in (("dream_prize", 96), ("dream_balance", 0),
                                 ("dream_delivery WHERE pending=1", 0), ("resident WHERE pennies=22", 16)):
                check(db.execute("SELECT COUNT(*) FROM " + table).fetchone()[0] == count, table)
        finally:
            club.house.db.close()
        return dict(status="PASS", pairs=len(groups), prizes=96, recovered=8, reconnects=8,
                    release=str(kit), server=digest(kit / "orison_club.py"),
                    script=digest(Path(__file__)), before=original, after=restored)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("kit", type=Path)
    print(json.dumps(run(parser.parse_args().kit.resolve())))
