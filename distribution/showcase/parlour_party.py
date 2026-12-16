"""Four simultaneous 4B parties in sixteen local processes, then swap hosts."""

import argparse
from concurrent.futures import ProcessPoolExecutor, as_completed
from contextlib import contextmanager
import hashlib
import hmac
import json
import multiprocessing as mp
import os
from pathlib import Path
import socket
import sys
import tempfile
import threading

from paper_gallery import SIZE, check, digest
from walk_party import serve


def start(sync, seats, rooms, path):
    global barrier, identities, tickets
    barrier, identities, tickets = sync, seats, rooms
    load_build(path)


def load_build(path):
    sys.path.insert(0, str(path))
    import orison_club as host
    import club_house

    for module in (host, club_house):
        check(Path(module.__file__).parent == path, f"wrong {module.__name__} build")
    return host


@contextmanager
def connect(port, code, key, returning=False):
    import orison_club as host
    from test_club_parlour import Guest, PARLOUR, cards

    with socket.create_connection(("127.0.0.1", port), timeout=8) as sock:
        sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        challenge = host.read_exact(sock, 40)
        sock.sendall(host.proof(code, challenge, b"visitor"))
        check(host.read_exact(sock, 32) == host.proof(code, challenge, b"band"), "club proof")
        sock.sendall(hashlib.sha256(key).digest())
        check(host.read_exact(sock, 1) == bytes([int(not returning)]), "household identity")
        sock.sendall(hmac.digest(key, challenge, "sha256") if returning else key)
        p = Guest(cards.HouseholdSocket(sock))
        p.public = False
        p.view(cmd=PARLOUR)
        check(p.status == 238 and not p.book, "private room negotiation")
        yield p


def wait():
    barrier.wait(timeout=12)


def house(index):
    # Each owner also bought a different second piece. Each 4B has its
    # own music roll, including the two apartments sharing a rail height.
    return 32 | (1 << (index % 4)), 0x4B077777 | ((index % 15) << 20), bytes([index + 1]) + bytes(31)


def verify_private(p, index, key):
    from test_club_gallery import OWN

    check(p.read(key) == OWN and not p.visible, f"{index}: private gallery")
    check(not p.home[6] and not p.detail[0] and not p.detail[1], f"{index}: stale visit")
    installed, layout, roll = house(index)
    check(p.home[:5] == (6, 0, installed, installed, 0), f"{index}: wallet or furniture changed")
    check((p.layout, p.notes) == (layout, roll), f"{index}: wrong private music box")
    check(p.book == bytes(7), f"{index}: borrowed card")


def furnish(p, index):
    from club_house import ARRANGE, BUY, PLACE, PUNCH

    check(p.home[:5] == (0, 4, 0, 0, 0), "expected new resident")
    for op, item, target in (
        (BUY, 5, 0), (PLACE, 5, 0), (ARRANGE, 5, index % 15), (PUNCH, 0, index + 1),
        (BUY, index % 4, 0), (PLACE, index % 4, 0),
    ):
        check(p.flat(op, item, target) == 1, f"{index}: furnishing {op}")
    verify_private(p, index, 0)


def invite(p, group, role, seats):
    from test_club_parlour import GATHER, INVITE, ACCEPT, VISIT

    p.view()
    wait()
    p.view()
    check(p.visible == set(identities), "street reunion")
    wait()
    for guest in range(1, 4):
        size = 0x80 | (guest + 1)
        if role == 0:
            check(p.act(GATHER, target=seats[guest]) == 1, f"group {group}: invite {guest}")
        wait()
        p.view()
        if role == guest:
            check(p.detail[0] == INVITE and p.home[6:9] == (2, size, seats[0]), "wrong invitation")
            check(p.act(ACCEPT, size, p.home[-1]) == 1, "join")
        wait()
        p.view()
        if role <= guest:
            check(p.detail[:2] == (VISIT, 0) and p.home[7] == size, "party size")
            if role == 0:
                tickets[group] = p.home[-1]
        else:
            check(not p.detail[0], "joined without consent")
        wait()
    check(len(set(tickets)) == 4 and all(tickets), "four distinct live rooms")
    check(p.home[-1] == tickets[group], "wrong party ticket")
    wait()


def party(p, index, turn, old_key):
    from test_club_parlour import ARRANGE, CANCEL, VISIT, gallery

    # Second time around, former guests host. Every visitor changes groups.
    role = (index // 4 - turn) % 4
    group = (index + role * turn) % 4
    owners = [((r + turn) % 4) * 4 + (group - r * turn) % 4 for r in range(4)]
    seats = [identities[j] for j in owners]
    invite(p, group, role, seats)
    key = tickets[group]
    slot = 1 + 4 * turn + group
    toys = (1 << (slot - 1)) | (1 << (8 + group))
    installed, layout, notes = house(owners[0])
    wall = (0x4E000000 if not role else 0x4D000000) | toys

    def see(members, ring=0):
        value = p.read(key, toys if not role else 0)
        check(value == wall | ring, f"{index}: wrong display or bell {value:#x}")
        check(p.visible == set(members), f"{index}: wrong visitors {p.visible}")
        check(p.detail[:3] == (VISIT, 1, installed), f"{index}: wrong host furnishings")
        check(p.home[7] == 0x80 | len(members) and p.home[-1] == key, "membership")
        check(p.notes == notes and p.layout == layout, f"{index}: wrong host roll or layout")

    if role:
        check(p.read(key) == gallery.OWN and not p.visible, "no projection before host")
    wait()
    if not role:
        see(seats)
    wait()
    see(seats)
    wait()
    # Knowing another party's key does not grant a view or ring a toy.
    foreign = tickets[(group + 1) % 4]
    foreign_slot = 1 + 4 * turn + (group + 1) % 4
    check(p.read(foreign, gallery.tap(1, foreign_slot)) == gallery.OWN, "other host's exhibit")
    check(p.visible == set(seats), "other host's guest list")
    if old_key:
        check(old_key != key and p.read(old_key) == gallery.OWN, "old key regained access")
    if role:
        check(p.flat(ARRANGE, 5, 14) != 1, "visitor moved a host's music box")
    wait()
    see(seats)
    wait()
    if role == 1:
        check(p.read(key, gallery.tap(2, slot)) == wall | gallery.ring(1, slot), "ring")
    wait()
    see(seats, gallery.ring(1, slot))
    wait()
    if role == 1:
        check(p.flat(CANCEL, 0x84, key) == 1, "first guest leave")
    wait()
    # Read the transient chime independently of whether its .75 s has elapsed.
    if role == 1:
        verify_private(p, index, key)
    else:
        check(p.read(key, toys if not role else 0) in (wall, wall | gallery.ring(1, slot)),
              "lost exhibit after departure")
        check(p.visible == set(seats) - {seats[1]} and p.home[7] == 0x83
              and p.home[-1] == key and p.notes == notes and p.layout == layout,
              "departing guest evicted a resident or changed the room")
    wait()
    if not role:
        check(p.flat(CANCEL, 0x83, key) == 1, "host end")
    wait()
    verify_private(p, index, key)
    wait()
    return key, dict(host=seats[0], seats=seats, toys=toys, bell=slot, remaining=3)


def visit(index, port, code, key):
    try:
        with connect(port, code, key) as p:
            identities[index] = p.seat
            # Finish registration before all sixteen music-box purchases.
            wait()
            furnish(p, index)
            wait()
            previous, visits = 0, []
            for turn in range(2):
                previous, report = party(p, index, turn, previous)
                visits.append(report)
            return dict(pid=os.getpid(), seat=p.seat, visits=visits)
    except Exception:
        barrier.abort()
        raise


def run(path):
    host = load_build(path)
    modules = {p.name: digest(p) for p in sorted(path.glob("*.py"))}
    ctx = mp.get_context("spawn")
    sync = ctx.Barrier(SIZE)
    seats = ctx.RawArray("I", SIZE)
    rooms = ctx.RawArray("I", 4)
    keys = [os.urandom(32) for _ in range(SIZE)]
    with tempfile.TemporaryDirectory() as folder:
        with serve(host, folder) as (port, code):
            with ProcessPoolExecutor(SIZE, mp_context=ctx, initializer=start,
                                     initargs=(sync, seats, rooms, path)) as pool:
                jobs = [pool.submit(visit, i, port, code, key) for i, key in enumerate(keys)]
                try:
                    for job in as_completed(jobs, timeout=80):
                        try:
                            job.result()
                        except threading.BrokenBarrierError:
                            continue
                    rows = [job.result() for job in jobs]
                finally:
                    sync.abort()
        check(len({r["pid"] for r in rows}) == len(set(seats)) == SIZE, "independent clients")
        with serve(host, folder) as (port, code):
            for index in reversed(range(SIZE)):
                with connect(port, code, keys[index], returning=True) as p:
                    verify_private(p, index, 0)
    rounds = []
    for turn in range(2):
        groups = [r["visits"][turn] for r in rows if r["visits"][turn]["host"] == r["seat"]]
        check(len(groups) == 4 and len({r["toys"] for r in groups}) == 4, "room overlap")
        check(sorted(n for g in groups for n in g["seats"]) == sorted(seats), "attendance")
        rounds.append(groups)
    check(modules == {p.name: digest(p) for p in path.glob("*.py")}, "package changed")
    helpers = ["parlour_party", "paper_gallery", "walk_party", "test_club_parlour",
               "test_club_card_wire", "test_club_gallery", "test_club_avenue_wire",
               "test_club_road_wire", "test_club_calendar", "test_club_open", "test_club_wyrm"]
    return dict(status="PASS", release=path.as_posix(), clients=SIZE, restarts=1, restored=SIZE,
                pids=[r["pid"] for r in rows], rounds=rounds, server=modules,
                helpers={n: digest(Path(__file__).with_name(n + ".py")) for n in helpers},
                scope="16 local TCP clients, real club clock. Identical room coordinates, "
                      "staged toy sets, in-game purchases and rolls. No rendering or WAN.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    print(json.dumps(run(parser.parse_args().build.resolve()), separators=(",", ":")))
