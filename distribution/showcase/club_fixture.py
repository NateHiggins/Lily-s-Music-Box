"""Loopback-only companion for v4_club.gd. Use a fresh QA folder."""

import json
import hashlib
import hmac
from pathlib import Path
import socket
import subprocess
import sys
import time

sys.path.insert(0, sys.argv[2])
from club_pool import IDLE, FELT
from club_house import HOME, DETAIL, NONE, ACTION, ACCEPT
from orison_club import OBSERVE, SHOW, PORT, HEADER, ROW, read_exact, proof

folder = Path(sys.argv[1])


def put(name, text):
    temp = folder / (name + ".tmp")
    temp.write_text(text)
    temp.replace(folder / name)


def musician():
    until = time.monotonic() + 850
    while not (folder / "spot").exists():
        if time.monotonic() > until:
            raise TimeoutError
        time.sleep(0.1)
    x, y, z, yaw = json.loads((folder / "spot").read_text())
    code = (folder / "invite").read_text()
    with socket.create_connection(("127.0.0.1", PORT), timeout=4) as conn:
        nonce = read_exact(conn, 40)
        conn.sendall(proof(code, nonce, b"visitor"))
        assert read_exact(conn, 32) == proof(code, nonce, b"band")
        key = b"g" * 32
        conn.sendall(hashlib.sha256(key).digest())
        assert read_exact(conn, 1) == bytes([1])
        conn.sendall(key)
        command = NONE
        seen = False
        while time.monotonic() < until:
            flags = 3 if not (folder / "agree").exists() else 11
            row = ROW.pack(999, x, y, z, yaw, 0, flags | 32, 85, 41, 4, 2, 0, 0)
            conn.sendall(row + command + IDLE + OBSERVE)
            command = NONE
            seat, count, n, _, cut, serial, *_ = HEADER.unpack(
                read_exact(conn, HEADER.size)
            )
            rev, coins, owned, placed, stamps, result, direction, item, peer, offer = (
                HOME.unpack(read_exact(conn, HOME.size))
            )
            detail = DETAIL.unpack(read_exact(conn, DETAIL.size))
            if direction == 2 and detail[0] == 4:
                command = ACTION.pack(ACCEPT, item, rev, offer)
            if owned:
                put("received", str(owned))
            read_exact(conn, FELT.size + SHOW.size)
            data = [ROW.unpack(read_exact(conn, ROW.size)) for _ in range(n)]
            if any(r[0] == 1 for r in data):
                seen = True
            elif seen and count == 2 and n == 1:
                put("apart", "1")
            if any(r[0] == 1 and r[7] == 170 and r[6] >> 4 == 1 for r in data):
                put("heard", str(seat))
            if serial and cut:
                put("recorded", str(serial))
                return
            time.sleep(0.08)
    raise TimeoutError


def neighbour():
    from club_house import SWAP, INVITE, VISIT, FLAT, PLACE, CANCEL

    while not (folder / "door").exists():
        time.sleep(0.1)
    street, flat = json.loads((folder / "door").read_text())
    key = b"g" * 32
    code = (folder / "reopened").read_text()
    with socket.create_connection(("127.0.0.1", PORT), timeout=8) as conn:
        nonce = read_exact(conn, 40)
        conn.sendall(proof(code, nonce, b"visitor"))
        assert read_exact(conn, 32) == proof(code, nonce, b"band")
        conn.sendall(hashlib.sha256(key).digest())
        assert read_exact(conn, 1) == bytes([0])
        conn.sendall(hmac.digest(key, nonce, "sha256"))
        command = NONE
        zone = 1
        last_state = None
        declined = False
        invited = False
        while not (folder / "end").exists():
            pose = flat if zone == FLAT else street
            row = ROW.pack(0, *pose, zone, 1, 0, 41, 4, 2, 0, 0)
            conn.sendall(row + command + IDLE + OBSERVE)
            command = NONE
            seat, _, n, *_ = HEADER.unpack(read_exact(conn, HEADER.size))
            rev, coins, owned, placed, stamps, result, direction, item, peer, ticket = (
                HOME.unpack(read_exact(conn, HOME.size))
            )
            kind, shared, decor, badges = DETAIL.unpack(read_exact(conn, DETAIL.size))
            read_exact(conn, FELT.size + SHOW.size)
            rows = [ROW.unpack(read_exact(conn, ROW.size)) for _ in range(n)]
            state = (n, rev, owned, placed, result, direction, kind, shared)
            if state != last_state:
                print("neighbour", state, flush=True)
                last_state = state
            if direction == 2 and kind == SWAP and item == 2:
                if not declined:
                    command = ACTION.pack(CANCEL, item, rev, ticket)
                    declined = True
                elif (folder / "confirm").exists():
                    command = ACTION.pack(ACCEPT, item, rev, ticket)
            elif not direction and owned == 4 and not placed:
                zone = 255
                command = ACTION.pack(PLACE, 2, rev, 0)
            elif placed == 4 and not invited:
                zone = 1
                if n == 2 and (folder / "knock").exists():
                    command = ACTION.pack(INVITE, 0, rev, 1)
                    invited = True
            elif kind == VISIT:
                zone = FLAT
                if shared and len(rows) == 2 and decor == 4:
                    put("together", "1")
            elif invited and not direction and (folder / "together").exists():
                put("departed", "1")
                ride(conn)
                return
            time.sleep(0.08)


def ride(conn):
    # Derive departure from the server header alone. Never read the game clock.
    seconds = None
    depart = None
    while not (folder / "end").exists():
        if seconds is not None and depart is None and (folder / "platform").exists():
            depart = seconds - seconds % 72 + 9.59
            if depart - seconds < 1:
                depart += 72
        aboard = depart is not None and 0 <= seconds - depart < 26.41
        row = (
            ROW.pack(0, 0.59, 0.025, 0.64, 0, 6, 11, 85, 41, 4, 2, 0, 0)
            if aboard
            else player_waiting()
        )
        conn.sendall(row + NONE + IDLE + OBSERVE)
        _, _, n, _, _, serial, seconds, *_ = HEADER.unpack(
            read_exact(conn, HEADER.size)
        )
        _, coins, _, _, stamps, *_ = HOME.unpack(read_exact(conn, HOME.size))
        read_exact(conn, DETAIL.size + FELT.size + SHOW.size)
        rows = [ROW.unpack(read_exact(conn, ROW.size)) for _ in range(n)]
        if aboard and any(r[0] == 1 and r[5] == 6 for r in rows):
            if serial and stamps & 64:
                put("train_record", str(coins))
                return
        time.sleep(0.08)


def player_waiting():
    return ROW.pack(0, 79.48, 16.68, -2.55, 0, 1, 0, 0, 41, 4, 2, 0, 0)


def host():
    end = time.monotonic() + 880
    child = None
    records = folder / "records"
    records.mkdir()
    (records / "venue-6.wax").write_bytes(bytes([7, 0, 0, 0, 255]) + bytes(7))
    server_script = Path(sys.argv[2]) / "orison_club.py"
    try:
        for epoch in range(2):
            server = subprocess.Popen(
                [
                    sys.executable,
                    str(server_script),
                    "--records",
                    str(folder / "records"),
                ],
                stdout=subprocess.PIPE,
                text=True,
            )
            try:
                code = server.stdout.readline().strip().split()[-1]
                assert len(code) == 8 and code.isdecimal()
                print("server", server.pid, "epoch", epoch, flush=True)
                put("invite" if not epoch else "reopened", code)
                if not epoch:
                    child = subprocess.Popen(
                        [sys.executable, __file__, *sys.argv[1:], "guest"]
                    )
                    print("musician", child.pid, flush=True)
                else:
                    child = subprocess.Popen(
                        [sys.executable, __file__, *sys.argv[1:], "neighbour"]
                    )
                    print("returning player", child.pid, flush=True)
                while time.monotonic() < end:
                    if server.poll() is not None:
                        raise RuntimeError("club exited")
                    if (folder / "end").exists():
                        return
                    if not epoch and (folder / "restart").exists():
                        break
                    time.sleep(0.1)
                if time.monotonic() >= end:
                    raise TimeoutError
                assert child.wait(4) == 0 and (folder / "recorded").exists()
                print(
                    "saved",
                    (folder / "records" / "venue-0.wax").read_bytes().hex(),
                    flush=True,
                )
            finally:
                server.terminate()
                server.wait()
                server.stdout.close()
    finally:
        if child and child.poll() is None:
            child.terminate()
            child.wait()


if __name__ == "__main__":
    if len(sys.argv) == 3:
        host()
    elif sys.argv[3] == "guest":
        musician()
    else:
        neighbour()
