"""Eight pairs of reporters in one loopback Open House, using the packaged server."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from contextlib import ExitStack
import hashlib
import hmac
import json
import os
from pathlib import Path
import socket
import sys
import tempfile
import threading

from paper_gallery import check, digest


class Reporter:
    def __init__(self, host, port, secret, returning):
        self.host = host
        self.socket = socket.create_connection(("127.0.0.1", port), timeout=8)
        self.socket.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        self.revision = self.ticket = self.awards = 0
        try:
            nonce = self.read(40)
            code = host.club_open.CODE
            self.socket.sendall(host.proof(code, nonce, b"visitor"))
            check(self.read(32) == host.proof(code, nonce, b"band"), "wrong host")
            key = hmac.digest(secret, code.encode() + nonce[:16], "sha256")
            self.socket.sendall(hashlib.sha256(key).digest())
            check(self.read(1) == bytes([int(not returning)]), "wrong identity")
            self.socket.sendall(hmac.digest(key, nonce, "sha256") if returning else key)
        except BaseException:
            self.socket.close()
            raise

    def read(self, n):
        return self.host.read_exact(self.socket, n)

    def packet(self, layout):
        return layout.unpack(self.read(layout.size))

    def step(self, op=0, target=None, zone=1):
        import club_house as home
        from club_pool import IDLE, FELT
        host = self.host
        pose = host.ROW.pack(0, 3., .02, 28., 0., zone, 0, 0, 255, 0, 0, 0, 0)
        action = home.ACTION.pack(op, 0, self.revision, self.ticket if target is None else target)
        self.socket.sendall(pose + action + IDLE + host.OBSERVE + bytes(1))
        header = self.packet(host.HEADER)
        self.seat = header[0]
        info = self.packet(home.HOME)
        self.revision, self.coins = info[:2]
        self.result, self.direction, self.item, self.peer, self.ticket = info[5:]
        self.kind, _, self.copy, award = self.packet(home.DETAIL)
        if not self.kind:
            self.awards += award
        self.read(FELT.size + host.SHOW.size + header[2] * host.ROW.size)
        board = self.read(32)
        check(not board[7] and board[4] == header[1], "unrequested social action")


def run_shift(reporters, pool, returning):
    import club_house as home

    def together(call):
        list(pool.map(lambda i: call(i, reporters[i]), range(len(reporters))))

    def inspect(condition, why):
        for i, p in enumerate(reporters):
            check(condition(i, p), f"{why}: seat {p.seat}, reply {p.result}, "
                  f"item {p.item}, issue {p.copy}, wallet {p.coins}")

    def confirm(earned):
        inspect(lambda i, p: not p.kind and not p.direction and p.coins == 6 and
                p.copy == expected[i] | (16 << (i // 2 % 4)) and p.awards == earned,
                "pair credit, edition, archive or award mismatch")

    expected = [(5, 6, 9, 10)[i // 2 % 4] for i in range(16)]
    together(lambda i, p: p.step())
    check(len({p.seat for p in reporters}) == 16, "duplicate seat")
    # Initial registration and DB setup can take longer than a street pose
    # lives. Exchange one ordinary movement update after everyone has joined.
    together(lambda i, p: p.step())
    if returning:
        confirm(0)
        together(lambda i, p: p.step(home.PITCH, reporters[i ^ 1].seat) if not i % 2 else p.step())
        inspect(lambda i, p: i % 2 or p.result == 13, "cooldown did not survive restart")
        confirm(0)
        return
    inspect(lambda i, p: p.coins == 4 and not p.copy and not p.kind, "new reporter")
    together(lambda i, p: p.step(home.PITCH, reporters[i ^ 1].seat) if not i % 2 else p.step())
    inspect(lambda i, p: i % 2 or p.result == 1, "pitch response")
    together(lambda i, p: p.step())
    inspect(lambda i, p: p.kind == home.PITCH and p.peer == reporters[i ^ 1].seat and
            p.direction == 1 + i % 2, "crossed invitations")
    tickets = [p.ticket for p in reporters]
    check(len(set(tickets)) == 8 and all(tickets[i] == tickets[i ^ 1] for i in range(16)),
          "tickets not paired")
    together(lambda i, p: p.step(home.CANCEL) if i % 2 else p.step())
    together(lambda i, p: p.step())
    inspect(lambda i, p: not p.kind and not p.direction and p.coins == 4, "decline")
    together(lambda i, p: p.step(home.PITCH, reporters[i ^ 1].seat) if not i % 2 else p.step())
    inspect(lambda i, p: i % 2 or p.result == 1, "pitch response")
    together(lambda i, p: p.step())
    inspect(lambda i, p: p.kind == home.PITCH and p.ticket != tickets[i] and
            p.peer == reporters[i ^ 1].seat, "new invitation")
    tickets = [p.ticket for p in reporters]
    together(lambda i, p: p.step(home.ACCEPT) if i % 2 else p.step())
    together(lambda i, p: p.step())
    inspect(lambda i, p: p.kind == home.PRESS and p.ticket == tickets[i], "missing consent")

    def file(i, p):
        story = expected[i] >> 2 if i % 2 else expected[i] & 3
        p.step(home.PRESS if story == 1 else home.ALTERNATE, zone=home.BAR if i % 2 else home.ARCADE)

    together(file)
    together(lambda i, p: p.step())
    inspect(lambda i, p: p.item == expected[i] and p.coins == 4 and not p.awards, "filed stories")
    # Both members attempt to go to press. Only one command per pair may win.
    together(lambda i, p: p.step(home.PRINT))
    for i in range(0, 16, 2):
        results = sorted(p.result for p in reporters[i:i+2])
        check(results == [1, 2], f"print race pair {i // 2}: {results}")
    together(lambda i, p: p.step(home.PRINT, tickets[i]))
    inspect(lambda i, p: p.result == 2, 'replayed receipt')
    together(lambda i, p: p.step())
    confirm(1)
    return [{"seat": p.seat, "partner": reporters[i ^ 1].seat, "edition": p.copy & 15,
             "wallet": p.coins, "awards": p.awards} for i, p in enumerate(reporters)]


def run(build):
    sys.path.insert(0, str(build))
    import orison_club as host
    import club_house
    check(all(Path(m.__file__).parent == build for m in (host, club_house)), "wrong package")
    secrets = [os.urandom(32) for _ in range(16)]
    with tempfile.TemporaryDirectory() as folder:
        for again in (False, True):
            club = host.Club(folder, open_house=True)
            server = host.Server(club, "127.0.0.1", 0)
            server.daemon_threads = False
            thread = threading.Thread(target=server.serve_forever, args=(.04,))
            thread.start()
            try:
                with ExitStack() as stack, ThreadPoolExecutor(16) as pool:
                    reporters = []
                    for secret in secrets:
                        player = Reporter(host, server.server_address[1], secret, again)
                        stack.callback(player.socket.close)
                        reporters.append(player)
                    report = run_shift(reporters, pool, again)
                    if not again:
                        clients = report
            finally:
                server.shutdown()
                thread.join()
                server.server_close()
                club.house.db.close()
    return dict(status="PASS", pairs=8, clients=clients, restart=True, release=str(build),
                scope="Sixteen TCP clients on one PC, one Python process. No rendered players.",
                server={p.name: digest(p) for p in build.glob("*.py")},
                probe=digest(Path(__file__)))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    print(json.dumps(run(parser.parse_args().build.resolve())))
