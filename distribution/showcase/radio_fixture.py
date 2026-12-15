"""Loopback-only partner for v4_radio.gd, using the packaged server."""

import hashlib
import json
from pathlib import Path
import socket
import subprocess
import sys
import time

sys.path.insert(0, sys.argv[2])
from orison_club import OBSERVE, SHOW, TUNED, PORT, HEADER, ROW, read_exact, proof
from club_pool import FELT, IDLE
from club_house import NONE, HOME, DETAIL

folder = Path(sys.argv[1])
build = Path(sys.argv[2])


def wait(name):
    end = time.monotonic() + 650
    while not (folder / name).exists():
        if (folder / "end").exists() or time.monotonic() > end:
            return False
        time.sleep(0.1)
    return True


def peer(number):
    code = (folder / "invite").read_text()
    sock = socket.create_connection(("127.0.0.1", PORT), timeout=5)
    nonce = read_exact(sock, 40)
    sock.sendall(proof(code, nonce, b"visitor"))
    assert read_exact(sock, 32) == proof(code, nonce, b"band")
    key = bytes([number]) * 32
    sock.sendall(hashlib.sha256(key).digest())
    assert read_exact(sock, 1) == bytes([1])
    sock.sendall(key)
    return sock


def exchange(sock, row):
    sock.sendall(row + NONE + IDLE + OBSERVE)
    h = HEADER.unpack(read_exact(sock, HEADER.size))
    read_exact(sock, HOME.size + DETAIL.size + FELT.size + SHOW.size + ROW.size * h[2])
    return h


def player():
    if not wait("spot"):
        return
    x, y, z = json.loads((folder / "spot").read_text())
    with peer(2) as sock:
        row = ROW.pack(0, x + 1, y, z, 0, 0, 40, 85, 41, 4, 2, 0, 0)
        for _ in range(150):
            h = exchange(sock, row)
            if h[4] and h[5] == 1:
                assert h[8][8] == 170 and h[8][17] == 85
                break
            time.sleep(0.07)
        else:
            raise TimeoutError("no disc")
    if not wait("late"):
        return
    with peer(3) as sock:
        h = exchange(sock, ROW.pack(TUNED, 0, 0, 0, 0, 4, 0, 0, 42, 4, 2, 0, 0))
        assert h[2] == 1 and h[11] == 0 and h[10] == 1 and h[12] == 2
        assert h[15][8] == 170 and h[15][17] == 85
        (folder / "listening").write_text(json.dumps([h[9], h[6]]))
        for _ in range(60):
            exchange(sock, ROW.pack(TUNED, 0, 0, 0, 0, 4, 0, 0, 42, 4, 2, 0, 0))
            time.sleep(0.065)


def host():
    server = subprocess.Popen(
        [
            sys.executable,
            str(build / "orison_club.py"),
            "--records",
            str(folder / "records"),
        ],
        stdout=subprocess.PIPE,
        text=True,
    )
    children = []
    try:
        code = server.stdout.readline().strip().split()[-1]
        assert len(code) == 8 and code.isdecimal()
        (folder / "invite").write_text(code)
        for seat in (2,):
            children.append(
                subprocess.Popen([sys.executable, __file__, *sys.argv[1:], str(seat)])
            )
        assert wait("end")
        for child in children:
            assert child.wait(5) == 0
    finally:
        for child in [*children, server]:
            if child.poll() is None:
                child.terminate()
                child.wait()
        server.stdout.close()


if __name__ == "__main__":
    if len(sys.argv) == 3:
        host()
    else:
        player()
