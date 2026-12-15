"""Loopback-only companion for v4_club.gd. Use a fresh QA folder."""

import json
import hashlib
from pathlib import Path
import socket
import subprocess
import sys
import time

sys.path.insert(0, sys.argv[2])
from club_house import HOME, NONE, ACTION, ACCEPT
from orison_club import PORT, HEADER, ROW, read_exact, proof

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
        while time.monotonic() < until:
            flags = 3 if not (folder / "agree").exists() else 11
            row = ROW.pack(999, x, y, z, yaw, 0, flags, 85, 41, 4, 2, 0, 0)
            conn.sendall(row + command)
            command = NONE
            seat, count, n, _, cut, serial, *_ = HEADER.unpack(
                read_exact(conn, HEADER.size)
            )
            rev, coins, owned, placed, stamps, result, direction, item, peer, offer = (
                HOME.unpack(read_exact(conn, HOME.size))
            )
            if direction == 2:
                command = ACTION.pack(ACCEPT, item, rev, offer)
            if owned:
                put("received", str(owned))
            data = [ROW.unpack(read_exact(conn, ROW.size)) for _ in range(n)]
            if any(r[0] == 1 and r[7] == 170 for r in data):
                put("heard", str(seat))
            if serial and cut:
                put("recorded", str(serial))
                return
            time.sleep(0.08)
    raise TimeoutError


def host():
    end = time.monotonic() + 880
    child = None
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
    musician() if len(sys.argv) == 4 else host()
