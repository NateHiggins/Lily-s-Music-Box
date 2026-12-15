"""Loopback second musician for the 4B music roll probe."""

import json
from pathlib import Path
import sys
import threading
import time

sys.path.insert(0, sys.argv[2])
from orison_club import OBSERVE, SHOW, Club, Server, ROOM, ROW, HEADER, read_exact
from club_pool import IDLE, FELT
from club_house import (
    HOME,
    DETAIL,
    ACTION,
    BUY,
    PLACE,
    PUNCH,
    HARMONY,
    INVITE,
    VISIT,
    ACCEPT,
    FLAT,
    NONE,
)
from radio_fixture import peer, wait

folder = Path(sys.argv[1])


def musician():
    if not wait("spot"):
        return
    x, y, z = json.loads((folder / "spot").read_text())
    with peer(2) as sock:

        def play(zone, cmd=NONE):
            pos = (x + 1, y, z) if zone == 0 else (0, 0, 0)
            raw = ROW.pack(ROOM if zone else 0, *pos, 0, zone, 0, 0, 42, 4, 2, 0, 0)
            sock.sendall(raw + cmd + IDLE + OBSERVE)
            h = HEADER.unpack(read_exact(sock, HEADER.size))
            state = HOME.unpack(read_exact(sock, HOME.size))
            detail = DETAIL.unpack(read_exact(sock, DETAIL.size))
            read_exact(sock, FELT.size + SHOW.size + ROW.size * h[2])
            assert state[5] < 2, state
            return h, state, detail

        for rev, (op, i, value) in enumerate(
            [
                (BUY, 5, 0),
                (PLACE, 5, 0),
                (PUNCH, 0, 2),
                (PUNCH, 4, 8),
                (PUNCH, 8, 4),
                (PUNCH, 12, 1),
            ]
        ):
            assert play(255, ACTION.pack(op, i, rev, value))[1][5] == 1
        zone = 0
        cmd = NONE
        joined = False
        deadline = time.monotonic() + 180
        while time.monotonic() < deadline and not (folder / "end").exists():
            h, stats, detail = play(zone, cmd)
            cmd = NONE
            if detail[0] == INVITE:
                cmd = ACTION.pack(ACCEPT, stats[7], stats[0], stats[-1])
            if detail[0] == VISIT:
                zone = FLAT
            if detail[1] and h[5] == 5 and not joined:
                assert not any(h[8][16:])
                cmd = ACTION.pack(HARMONY, 1, stats[0], stats[-1])
                joined = True
            if h[5] == 7:
                assert h[8][0] == 5 and h[8][16] == 2
                (folder / "duet").write_text(h[8].hex())
            if joined and h[5] == 6:
                assert not any(h[8][16:])
                (folder / "withdrawn").touch()
                return
            time.sleep(0.07)


club = Club(folder / "records")
with Server(club) as server:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        (folder / "invite").write_text(club.code)
        musician()
        assert wait("end")
    finally:
        server.shutdown()
