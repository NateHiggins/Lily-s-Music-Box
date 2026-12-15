"""Loopback-only partner for v4_edition.gd and v4_critic.gd, using the packaged server."""

import hashlib
import hmac
import secrets
import json
from pathlib import Path
import socket
import subprocess
import sys
import time

sys.path.insert(0, sys.argv[2])
from orison_club import OBSERVE, SHOW, Club, PORT, HEADER, ROW, read_exact, proof
from club_pool import FELT, IDLE
from club_house import NONE, HOME, DETAIL, PITCH, PRESS, ACCEPT, ACTION

folder = Path(sys.argv[1])
build = Path(sys.argv[2])


def wait(name):
    end = time.monotonic() + 650
    while not (folder / name).exists():
        if (folder / "end").exists() or time.monotonic() > end:
            return False
        time.sleep(0.1)
    return True


def player(number):
    if not wait("ready" if number == 2 else "seat2"):
        return
    code = (folder / "invite").read_text()
    with socket.create_connection(("127.0.0.1", PORT), timeout=5) as peer:
        nonce = read_exact(peer, 40)
        peer.sendall(proof(code, nonce, b"visitor"))
        assert read_exact(peer, 32) == proof(code, nonce, b"band")
        key = bytes([number]) * 32
        peer.sendall(hashlib.sha256(key).digest())
        assert read_exact(peer, 1) == bytes([1])
        peer.sendall(key)
        editor = (folder / "critic").exists()
        order = ACTION.pack(PITCH, 0, 0, 1) if editor else NONE
        zone = 1
        deadline = time.monotonic() + 140
        while time.monotonic() < deadline:
            if (folder / "end").exists():
                return
            x, y, z = json.loads((folder / "ready").read_text())
            row = ROW.pack(0, x + 1.2, y, z, 0, zone, 0, 0, 42, 4, 2, 0, 0)
            peer.sendall(row + order + IDLE + OBSERVE)
            order = NONE
            count = HEADER.unpack(read_exact(peer, HEADER.size))[2]
            rev, coins, _, _, _, status, direction, item, _, ticket = HOME.unpack(
                read_exact(peer, HOME.size)
            )
            kind, _, edition, paid = DETAIL.unpack(read_exact(peer, DETAIL.size))
            read_exact(peer, FELT.size + SHOW.size)
            players = [ROW.unpack(read_exact(peer, ROW.size)) for _ in range(count)]
            if any(p[0] == 1 and p[8] == (44 if editor else 43) for p in players):
                (folder / "costume_seen").touch()
            if direction == 2 and kind == PITCH:
                order = ACTION.pack(ACCEPT, item, rev, ticket)
            if kind == PRESS:
                zone = 3 if editor else 4
                if not (item & 3 if editor else item >> 2):
                    order = ACTION.pack(PRESS, 0, rev, ticket)
                else:
                    zone = 1
            if paid:
                assert coins == 6 and (edition & 15) == (9 if editor else 6)
                assert edition >> 4 == (4 if editor else 2)
                (folder / "paid").write_text(str(coins))
            time.sleep(0.07)
        raise TimeoutError


def host():
    # Optional second route starts one player with three distinct back issues.
    if (folder / "three").exists():
        path = folder / "records"
        if path.exists():
            raise ValueError("fresh fixture required")
        seed = Club(path)
        local = secrets.token_bytes(32)
        (folder / "seed").write_bytes(local)
        key = hmac.digest(local, seed.house.salt, "sha256")
        identity = hashlib.sha256(key).digest()
        seed.house.register(seed.join(), identity, key, b"fixture")
        with seed.house.db:
            seed.house.db.executemany(
                "INSERT INTO back_issue VALUES(?,?)",
                [(identity, story) for story in (5, 6, 10)],
            )
            seed.house.db.execute("INSERT INTO edition VALUES(?,10,0)", (identity,))
        seed.house.db.close()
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
        player(int(sys.argv[3]))
