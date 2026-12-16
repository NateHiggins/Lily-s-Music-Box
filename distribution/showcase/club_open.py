"""Resources and social board exclusive to an opt-in Open House."""

from collections import Counter, deque
import ipaddress
import math
import secrets
import ssl
import struct
import threading
import time

from club_house import GIVE, SWAP, INVITE, VISIT, HARMONY, FLAT
from club_wyrm import WAITING, AUDIENCE

CODE = "open-house-v1"
RESTRICTED = {GIVE, *range(SWAP, INVITE + 1), VISIT, HARMONY}
LAN = tuple(map(ipaddress.IPv4Network, ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")))
BOARD = struct.Struct("<12BI16s")
ENROL, WITHDRAW, LEFT, RIGHT = range(1, 5)
LOBBY, PLAY, RESULTS = range(1, 4)
DURATION = (0, 15, 18, 7)


def directory(base):
    root = base.resolve()
    where = root / "open-house"
    if where.resolve() != where:
        raise ValueError("Open House requires its own records directory")
    return where


def context(cert, key):
    if cert is None and key is None:
        return None
    if not cert or not key:
        raise ValueError("Use --cert and --key together")
    tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    tls.minimum_version = ssl.TLSVersion.TLSv1_2
    tls.load_cert_chain(cert, key)
    return tls


def check_bind(ip, tls):
    if ip.is_loopback:
        return
    if not any(ip in network for network in LAN):
        raise ValueError("Choose an explicit loopback or private LAN IPv4 address")
    if not isinstance(tls, ssl.SSLContext) or tls.protocol != ssl.PROTOCOL_TLS_SERVER:
        raise ValueError("Open House on a LAN requires both --cert and --key")


class Admission:
    """Reserve a worker before starting its TLS handshake. Keep no IP log."""

    def __init__(self):
        self.lock = threading.Lock()
        self.active = Counter()
        self.attempts = deque()

    def reserve(self, ip):
        local = ipaddress.IPv4Address(ip).is_loopback
        with self.lock:
            now = time.monotonic()
            while self.attempts and now - self.attempts[0][0] >= 30.:
                self.attempts.popleft()
            if len(self.attempts) >= 64 or self.active.total() >= 24:
                return False
            if not local and (
                self.active[ip] >= 4 or sum(host == ip for _, host in self.attempts) >= 12
            ):
                return False
            self.attempts.append((now, ip))
            self.active[ip] += 1
            return True

    def release(self, ip):
        with self.lock:
            self.active[ip] -= 1
            if not self.active[ip]:
                del self.active[ip]


def opening(cabinet, club, seat):
    if (
        cabinet.phase != WAITING or seat in cabinet.roles
        or seat in club.house.pending or seat in club.billiards.players
        or seat in club.dreams.active
        or any(club.house.apart(seat, member) for member in cabinet.roles)
    ):
        return 0
    filled = sum(role != AUDIENCE for role in cabinet.roles.values())
    return cabinet.capacity << 4 | filled


class StreetChorus:
    """A short round on one server clock. Only consenting seat numbers appear."""

    def __init__(self):
        self.phase = 0
        self.deadline = 0.
        self.notes = bytes(16)
        self.scores = {}
        self.struck = {}
        self.next = set()

    def leave(self, seat):
        self.next.discard(seat)
        self.scores.pop(seat, None)
        self.struck.pop(seat, None)
        if not self.scores:
            self.phase = 0

    def advance(self, now):
        while self.phase and now >= self.deadline:
            if self.phase == RESULTS:
                self.scores.clear()
                self.struck.clear()
                self.phase = 0
            else:
                self.phase += 1
                self.deadline += DURATION[self.phase]
        if not self.phase and self.next:
            self.phase = LOBBY
            self.deadline = now + DURATION[LOBBY]
            self.scores = dict.fromkeys(self.next, 0)
            self.next.clear()
            self.notes = bytes(1 + secrets.randbelow(2) for _ in range(16))

    def action(self, seat, kind, now):
        self.advance(now)
        if kind == ENROL:
            if self.phase == LOBBY:
                self.scores[seat] = 0
            else:
                self.next.add(seat)
                self.advance(now)
        elif kind == WITHDRAW:
            self.leave(seat)
            self.advance(now)
        elif kind in (LEFT, RIGHT) and self.phase == PLAY and seat in self.scores:
            score = self.scores[seat]
            if score == 16 or now - self.struck.get(seat, -1.) < .12 - 1e-8:
                return
            self.struck[seat] = now
            self.scores[seat] = score + 1 if kind - 2 == self.notes[score] else max(score - 1, 0)

    def board(self, club, seat, kind, now):
        self.action(seat, kind, now)
        visible = {
            n for n, row in club.rows.items()
            if row and not club.house.apart(seat, n) and now - club.last[n] < 1.5
            and row[5] not in (FLAT, 255)
        }
        visible.add(seat)
        # Opting into the chorus shares a result but never a private position.
        scores = {n: v for n, v in self.scores.items() if not club.house.apart(seat, n)}
        best = max(scores.values(), default=0)
        leaders = [n for n, score in scores.items() if best and score == best]
        leader = leaders[0] if len(leaders) == 1 else 0
        goal = bool(scores) and sum(scores.values()) >= 10 * len(scores)
        machines = (club.wyrm, club.paper, club.midway, club.relevo)
        offers = [opening(c, club, seat) for c in machines]
        return BOARD.pack(
            *offers, len(visible), self.phase, max(0, math.ceil(self.deadline - now)) if self.phase else 0,
            int(seat in scores), len(scores), scores.get(seat, 0), best, goal, leader,
            self.notes if self.phase in (PLAY, RESULTS) else bytes(16),
        )
