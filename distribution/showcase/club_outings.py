"""Opt-in outings. The only durable data is a day per opaque household or pair."""

from dataclasses import dataclass, field
import datetime as dt
import hashlib
from functools import lru_cache
import json
import math
import os
from pathlib import Path
import struct
import tempfile

from club_house import STREET

POLL, JOIN, LEAVE, WAVE, STAMP, NEXT = range(6)
IDLE, QUEUED, PAIRED, WAVED, COMPLETE, SOLO = range(6)
REPLY = struct.Struct("<IBBBB")
EMPTY = bytes(REPLY.size)
BATCH = 3.
STALE = 1.5
TRAVEL_GRACE = 10.
HISTORY = 30
LIMIT = 4096
# plaza.gd PLACES: roof, street, shop, arcade, bar, overlook.
ROUTE = (0, 3, 2, 1, 4, 5, 3, 1, 4, 0, 3, 2, 1, 4, 5, 1, 3)


def day_index(real_day):
    month, day = real_day.month, real_day.day
    if (month, day) == (2, 29):
        day = 28
    year = 1928 if (month, day) >= (11, 10) else 1929
    return (dt.date(year, month, day) - dt.date(1928, 11, 10)).days


def destination(real_day):
    return ROUTE[day_index(real_day) % len(ROUTE)]


@dataclass
class Pair:
    seats: tuple
    key: str
    first: bool
    waves: set = field(default_factory=set)
    stamps: set = field(default_factory=set)

    def other(self, seat):
        return self.seats[1] if seat == self.seats[0] else self.seats[0]


class Outings:
    """Called under Club.lock. Polls never open files or change a wallet."""

    def __init__(self, club):
        self.path = Path(club.path) / "outings.json"
        self.salt = club.house.salt
        self.day = None
        self.waiting = {}
        self.pairs = {}
        self.skip = {}
        self.next_batch = 0.
        self.met, self.done = {}, {}
        self.writable = True
        try:
            with self.path.open("rb") as source:
                raw = source.read(524289)
            if len(raw) > 524288:
                raise ValueError("oversized outing file")
            data = json.loads(raw)
            for name in ("met", "done"):
                rows = data[name]
                if (not isinstance(rows, dict) or len(rows) > LIMIT
                        or not all(len(key) == 32 and type(day) is int and 0 < day <= dt.date.max.toordinal()
                                   for key, day in rows.items())):
                    raise ValueError("invalid outing record")
            self.met, self.done = data["met"], data["done"]
        except FileNotFoundError:
            pass
        except (OSError, KeyError, TypeError, ValueError, RecursionError):
            # Preserve an unreadable record for recovery. No invented stamp.
            self.writable = False

    def _key(self, *owners):
        # Never store names, individual seat IDs, coordinates, or clear pairings.
        return hashlib.blake2b(b"".join(sorted(owners)), key=self.salt, digest_size=16,
                               person=b"Orison.outings").hexdigest()

    def _save(self, meeting=None, owner=None):
        if not self.writable:
            return False
        if (meeting is None or self.met.get(meeting) == self.day) and (
                owner is None or self.done.get(owner) == self.day):
            return True
        met, done = self.met.copy(), self.done.copy()
        for rows, key in ((met, meeting), (done, owner)):
            if key is not None:
                rows.pop(key, None)
                rows[key] = self.day
                if len(rows) > LIMIT:
                    del rows[next(iter(rows))]
        temp = None
        try:
            with tempfile.NamedTemporaryFile(
                mode="w", encoding="ascii", dir=self.path.parent, prefix=".outing-", delete=False
            ) as handle:
                temp = Path(handle.name)
                json.dump({"met": met, "done": done}, handle, separators=(",", ":"))
                handle.flush()
                os.fsync(handle.fileno())
            os.replace(temp, self.path)
        except OSError:
            if temp:
                try:
                    temp.unlink(missing_ok=True)
                except OSError:
                    pass
            return False
        self.met, self.done = met, done
        return True

    def partner(self, seat):
        pair = self.pairs.get(seat)
        return pair.other(seat) if pair else None

    def drop(self, seat):
        self.waiting.pop(seat, None)
        self.skip.pop(seat, None)
        pair = self.pairs.pop(seat, None)
        if pair:
            self.pairs.pop(pair.other(seat), None)

    @staticmethod
    def _live(club, seat, now, timeout=STALE):
        row = club.rows.get(seat)
        return (seat in club.house.people and row and row[5] in range(9)
                and not row[6] & 4 and now - club.last.get(seat, -math.inf) < timeout)

    def _clean(self, club, now):
        for seat in (*self.pairs, *self.waiting):
            peer = self.partner(seat)
            # An already matched player can stall while loading the next
            # district. Only the lease survives: wave and stamp still require
            # near()'s two fresh poses. Pauses and hidden rooms never qualify.
            timeout = TRAVEL_GRACE if peer else STALE
            if not self._live(club, seat, now, timeout) or (peer and club.house.apart(seat, peer)):
                self.drop(seat)

    def _match(self, club, now):
        if len(self.waiting) < 2 or now < self.next_batch:
            return
        self.next_batch = now + BATCH
        seats = list(self.waiting)
        choices = {}
        for pos, a in enumerate(seats):
            for j in range(pos + 1, len(seats)):
                b = seats[j]
                if club.house.apart(a, b):
                    continue
                key = self._key(club.house.people[a], club.house.people[b])
                if key in (self.skip.get(a), self.skip.get(b)):
                    continue
                fresh = self.day - self.met.get(key, 0) >= HISTORY
                same = club.rows[a][5] == club.rows[b][5]
                choices[pos, j] = key, (1, int(fresh), int(same), int(bool(club.house.near(club, a, b, now))))

        # At most 16 seats. Match as many people as possible before preferring
        # new acquaintances, neighbours already in the room, then queue order.
        @lru_cache(None)
        def best(mask):
            if not mask:
                return (0, 0, 0, 0), ()
            i = (mask & -mask).bit_length() - 1
            rest = mask ^ (1 << i)
            result = best(rest)
            for j in reversed(range(i + 1, len(seats))):
                if not rest & (1 << j) or (i, j) not in choices:
                    continue
                sub, pairs = best(rest ^ (1 << j))
                score = tuple(x + y for x, y in zip(sub, choices[i, j][1]))
                if score >= result[0]:
                    result = score, ((i, j),) + pairs
            return result

        _, pairs = best((1 << len(seats)) - 1)
        best.cache_clear()
        for i, j in pairs:
            a, b = seats[i], seats[j]
            key = choices[i, j][0]
            self.drop(a)
            self.drop(b)
            self.pairs[a] = self.pairs[b] = Pair((a, b), key, key not in self.met)

    def answer(self, club, seat, action, real_day, now, *, spot=None):
        today = real_day.toordinal()
        if today != self.day:
            self.day = today
            self.waiting.clear()
            self.pairs.clear()
            self.skip.clear()
        previous = self.partner(seat)
        self._clean(club, now)
        if not self._live(club, seat, now):
            return EMPTY
        owner = self._key(club.house.people[seat])
        pair = self.pairs.get(seat)
        if action == LEAVE:
            self.drop(seat)
        elif action in (JOIN, NEXT):
            if pair and action == NEXT:
                self.drop(seat)
                self.skip[seat] = pair.key
            if seat not in self.pairs and seat not in self.waiting:
                if not self.waiting:
                    self.next_batch = now + BATCH
                self.waiting[seat] = now
        elif action in (WAVE, STAMP):
            if pair and club.house.near(club, *pair.seats, now):
                if action == WAVE and seat not in pair.waves:
                    pair.waves.add(seat)
                    if len(pair.waves) == 2:
                        self._save(meeting=pair.key)
                elif (action == STAMP and len(pair.waves) == 2
                      and self._there(club, pair.seats, real_day, spot)
                      and self._save(meeting=pair.key, owner=owner)):
                    pair.stamps.add(seat)
            elif (not pair and not previous and action == STAMP
                  and self._there(club, (seat,), real_day, spot) and self._save(owner=owner)):
                self.drop(seat)
        self._match(club, now)
        count = sum(not club.house.apart(seat, n) for n in self.waiting)
        pair = self.pairs.get(seat)
        if not pair:
            done = self.done.get(owner) == self.day
            phase = QUEUED if seat in self.waiting else SOLO if done else IDLE
            return REPLY.pack(0, phase, 4 if done else 0, min(count, 16), 0)
        peer = pair.other(seat)
        flags = (int(seat in pair.waves) | int(peer in pair.waves) << 1
                 | int(seat in pair.stamps) << 2 | int(peer in pair.stamps) << 3
                 | int(pair.first) << 4)
        phase = COMPLETE if len(pair.stamps) == 2 else WAVED if len(pair.waves) == 2 else PAIRED
        return REPLY.pack(peer, phase, flags, min(count, 16), 0)

    @staticmethod
    def _there(club, seats, real_day, spot):
        zone = destination(real_day)
        if not all(club.rows[n][5] == zone for n in seats):
            return False
        # The server's calendar can pinpoint an elevated station sharing the
        # street zone. An unsurveyed street request still requires a pavement.
        if spot is not None:
            return all(math.dist(club.rows[n][1:4], spot["target"]) <= spot["radius"] for n in seats)
        return zone != STREET or club.house.press_street(club, seats)
