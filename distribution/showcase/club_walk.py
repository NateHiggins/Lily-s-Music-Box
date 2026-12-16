"""Club-hosted neighbourhood walk. Only the six visit bits survive a session."""

import math
import struct

OP = 42
REPLY = struct.Struct("<BBBB6f4I")
OFF = REPLY.pack(0, 0, 0, 0, *([-1.0] * 6), 0, 0, 0, 0)
STALE = 1.25
STREET, ARCADE = 1, 3
# afterglow.gd in world space, including the passage's offset from the street.
SITES = (
    (-12.0, .004, 45.88),
    (.83, -.012, 44.14),
    (17.59, 0.0, 41.035),
    (-12.0, .004, 38.63),
    (-12.0, .004, 49.37),
    (17.59, 0.0, 30.505),
)
ZONE = (STREET, STREET, ARCADE, STREET, STREET, ARCADE)
RANGE = (2.65, 2.3, 1.95, 1.76, 1.76, 1.95)
WAIT = (4.0, 1.35, 1.25, 1.5, 1.5, 1.45)
AUDIENCE = 6.0
ROSTER = 58.0


class Walker:
    def __init__(self, owner, visits):
        self.owner = owner
        self.visits = visits
        self.near = [None] * 6
        self.trigger = [None] * 6
        self.phase = [None] * 6
        self.quiet = None

    def sample(self, row, cases, now):
        self.last = now
        self.point = row[1:4]
        for i, site in enumerate(SITES):
            gap = math.dist(self.point, site) if i < cases and row[5] == ZONE[i] else math.inf
            if gap > AUDIENCE:
                self.near[i] = None
            elif self.near[i] is None:
                self.near[i] = now
            if gap > RANGE[i]:
                self.trigger[i] = None
                self.phase[i] = None
                if i == 0:
                    self.quiet = None
                continue
            if i == 0:
                # Compare against the start of the hold, not the last packet.
                # Otherwise sufficiently small walking steps look like stillness.
                moved = self.quiet is not None and math.dist(self.quiet, self.point) >= .13
                if self.quiet is None or moved:
                    self.quiet = self.point
                if moved or row[6] & 1:
                    self.trigger[i] = None
                    continue
            if self.trigger[i] is None:
                self.trigger[i] = now


class Walk:
    """Called under Club.lock. A household has at most one connected seat."""

    def __init__(self, house):
        self.active = {}
        self.benches = [0] * 4  # Sunday left/right, Mender's left/right
        with house.db:
            house.db.execute(
                "CREATE TABLE IF NOT EXISTS walk_visit("
                "owner BLOB PRIMARY KEY, visits INTEGER NOT NULL CHECK(visits BETWEEN 0 AND 63))"
            )

    def leave(self, seat):
        if self.active.pop(seat, None) and seat in self.benches:
            self.benches[self.benches.index(seat)] = 0

    def prune(self, club, now):
        for seat, visitor in list(self.active.items()):
            if now - visitor.last >= STALE or club.house.people.get(seat) != visitor.owner:
                self.leave(seat)

    def sit(self, seat, visitor, demand):
        if demand and visitor.trigger[demand] is None:
            demand = 0
        if seat in self.benches:
            previous = self.benches.index(seat)
            if demand == 3 + previous // 2:
                return 0
            self.benches[previous] = 0
        # Both benches face +X. The sitting pose moves back towards the
        # slats, so the front-of-bench check only applies on first arrival.
        if not demand or visitor.point[0] < SITES[demand][0] + .21:
            return 0
        left = 2 * (demand - 3)
        for slot in (left, left + 1):
            if not self.benches[slot]:
                self.benches[slot] = seat
                return 0
        return 1

    def answer(self, club, seat, row, command, now):
        self.prune(club, now)
        house = club.house
        if (
            seat not in house.people or not row or len(row) != 13 or row[0] != seat
            or row[5] not in (STREET, ARCADE) or row[6] & 4
            or not all(math.isfinite(v) for v in row[1:5])
            or not command or len(command) != 10 or command[0] != OP
            or command[1] > 6 or command[2] not in (0, 3, 4) or any(command[3:])
        ):
            self.leave(seat)
            return OFF

        cases, demand = command[1:3]
        visitor = self.active.get(seat)
        if visitor is None:
            owner = house.people[seat]
            record = house.db.execute(
                "SELECT visits FROM walk_visit WHERE owner=?", (owner,)
            ).fetchone()
            visitor = self.active[seat] = Walker(owner, record[0] if record else 0)
        visitor.sample(row, cases, now)
        full = self.sit(seat, visitor, demand)
        nearby = {
            n: w for n, w in self.active.items()
            if not house.apart(seat, n) and math.dist(visitor.point, w.point) < ROSTER
        }
        occupants = [
            n if n in nearby and row[5] == STREET and cases > 3 + slot // 2 else 0
            for slot, n in enumerate(self.benches)
        ]
        # Joining an active scene shows its current phase immediately.
        # Arriving at the last beat never awards an instant discovery.
        echoes = [-1.0] * 6
        found = 0
        for i in range(cases):
            if visitor.near[i] is None:
                continue
            sources = [w for w in nearby.values() if w.trigger[i] is not None]
            if not sources:
                continue
            start = min(w.trigger[i] for w in sources)
            playback = start
            if i != 0:
                # A second hand on the radio carries the tune when the first
                # leaves. Preserve only the playback phase, never the credit
                # interval. Do not relay a blocked neighbour's start time.
                phase = min(
                    (w.phase[i] for w in sources
                     if w.phase[i] and not house.apart(seat, w.phase[i][1])),
                    default=(now, seat),
                )
                if visitor.trigger[i] is not None and visitor.phase[i] is None:
                    visitor.phase[i] = phase
                playback = min(start, phase[0])
            echoes[i] = min(86400.0, now - playback)
            if now - max(start, visitor.near[i]) >= WAIT[i]:
                found |= 1 << i
        if found & ~visitor.visits:
            with house.db:
                house.db.execute(
                    "INSERT INTO walk_visit(owner,visits) VALUES(?,?) "
                    "ON CONFLICT(owner) DO UPDATE SET visits=visits|excluded.visits",
                    (visitor.owner, found),
                )
            visitor.visits |= found
        mask = visitor.visits & ((1 << cases) - 1)
        return REPLY.pack(mask, full, 0, 0, *echoes, *occupants)
