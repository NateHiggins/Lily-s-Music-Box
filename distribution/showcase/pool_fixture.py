"""Loopback-only seats 2 and 3 for v4_club_pool.gd, using the packaged server."""

import hashlib
from pathlib import Path
import socket
import subprocess
import sys
import time

sys.path.insert(0, sys.argv[2])
from orison_club import OBSERVE, SHOW, PORT, HEADER, ROW, read_exact, proof
from club_pool import CUE, FELT, IDLE, CENTRE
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
        row = ROW.pack(
            0,
            CENTRE[0] + (1.4 if number == 2 else -1.4),
            CENTRE[1] - 0.8,
            CENTRE[2],
            0,
            4,
            0,
            0,
            42,
            4,
            2,
            0,
            0,
        )
        cue = IDLE
        since = None
        before = None
        ready = False
        viewer = False
        while not (folder / "end").exists():
            peer.sendall(row + NONE + cue + OBSERVE)
            seat, _, n, *_ = HEADER.unpack(read_exact(peer, HEADER.size))
            assert seat == number
            read_exact(peer, HOME.size + DETAIL.size)
            felt = FELT.unpack(read_exact(peer, FELT.size))
            read_exact(peer, SHOW.size + n * ROW.size)
            if not ready:
                (folder / f"seat{number}").touch()
                ready = True
            game, a, b, _, shots, turn, _, _, flags = felt[:9]
            state = game, shots, turn, flags & 1
            if state != before:
                print(number, state, flush=True)
                since = time.monotonic()
                before = state
            cue = IDLE
            if (folder / "spectate").exists():
                if not viewer:
                    viewer = True
                    time.sleep(0.2 if number == 2 else 0.5)
                other = 5 - number
                stroke = (
                    game == 2
                    and (a, b)[turn] == number
                    and shots < 4
                    and not flags & 1
                    and time.monotonic() - since > 0.85
                    and (folder / "shoot").exists()
                )
                cue = CUE.pack(
                    2,
                    other,
                    game,
                    shots,
                    (-0.7480136752, 0.9154120684, -0.8881055117, -2.8556852341)[
                        shots % 4
                    ],
                    0.52,
                    2 if stroke else 0,
                )
                if (
                    game == 2
                    and shots == 4
                    and not flags & 1
                    and (folder / "depart").exists()
                    and number == 2
                ):
                    return
            elif game == 1 or (a == 1 and not game):
                if number == 2:
                    angle = {1: 0.9154120684, 3: -2.8556852341}.get(shots, 0)
                    fire = turn == 1 and not flags & 1 and shots in (1, 3)
                    action = (
                        (2 if time.monotonic() - since > 1.25 else 1) if fire else 0
                    )
                    cue = CUE.pack(1, 1, game, shots, angle, 0.52, action)
                if sum(felt[14::3]) == 4 and not (folder / f"clear{number}").exists():
                    (folder / f"clear{number}").touch()
            time.sleep(0.055)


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
        for seat in (2, 3):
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
