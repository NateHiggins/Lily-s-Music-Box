"""Dedicated Orison telephones. Only the two-person part of a dream is shared."""

import math
import secrets
import sqlite3
import struct

from club_house import ACTION

OP = 41
HELPER, HELD, STRIKE, PAUSE, JOIN = 8, 16, 32, 64, 128
# Generation, episode, readiness, lead, role, count, flags, paid, reserved,
# age, dial and progress. No addresses, other player IDs or personal replies.
REPLY = struct.Struct("<I8Bfff")
OFF = bytes(REPLY.size)
STALE, GRACE, PAUSED_GRACE = .6, 5., 60.
WAIT, RECEIPT = 20., 20.


class Dream:
    """Same six controls and timings as showcase/v4/duplex.gd, on club time."""

    def __init__(self, episode, seat, helper, generation, now):
        self.episode = episode
        self.seats = [seat]
        self.helpers = [helper]
        self.generation = generation
        self.previous = 0
        self.expiry = now + WAIT
        self.listed = False
        self.last = [now]
        self.sequence = [1]
        self.paused = [False]
        self.holds = [False, False]
        self.paid = [0, 0]
        self.lead = self.count = 0
        self.age = self.dial = self.progress = 0.
        self.done = False
        self.clock = now

    def pair(self, seat, helper, generation, now):
        self.seats.append(seat)
        self.helpers.append(helper)
        self.last.append(now)
        self.sequence.append(1)
        self.paused.append(False)
        self.previous, self.generation = self.generation, generation
        # The player who needs this call leads. Alternate when tied.
        self.lead = 1 if self.helpers[0] else (0 if helper else self.episode % 2)
        self.age = -1.25
        self.dial = .5 if self.episode == 4 else 0.
        self.clock = now

    def frozen(self, now):
        return any(self.paused) or now - min(self.last) >= STALE

    def freeze(self, now):
        self.holds[:] = False, False
        self.clock = now

    def reply(self, role, now):
        flags = (int(self.holds[0]) | int(self.holds[1]) << 1 | int(self.done) << 2
                 | int(not self.done and self.frozen(now)) << 3)
        return REPLY.pack(
            self.generation, self.episode, 1 if len(self.seats) == 1 else 3,
            self.lead, role, self.count, flags, self.paid[role], 0,
            self.age, self.dial, self.progress,
        )

    def gold(self):
        return .32 <= self.dial <= .68

    def strike(self, role):
        main = role == self.lead
        if self.episode == 0:
            if main and self.holds[1 - role] and self.count < 3 and self.age >= self.count * .84:
                self.count += 1
        elif self.episode == 1:
            if not main and self.progress <= 0.:
                self.progress = 1.
            elif main and .10 < self.progress < .92:
                self.count += 1
                self.progress = 0.
                self.done = self.count == 2
        elif self.episode == 3:
            if main and self.gold():
                self.count = 1
        elif self.episode == 4:
            if main and self.holds[1 - role] and self.gold() and self.progress >= .57:
                self.count += 1
                self.progress = 0.
                self.done = self.count == 3
        elif self.episode == 5:
            if not self.count:
                self.count = 1 << role
                self.progress = 1.
            elif not self.count & (1 << role):
                self.done = True

    def fill(self, amount):
        self.progress = min(1., max(0., self.progress + amount))
        self.done = self.progress >= 1.

    def advance(self, now):
        # A slow connection cannot jump clean over the gold tuning band.
        elapsed = min(STALE, max(0., now - self.clock))
        self.clock = now
        self.age += elapsed
        elapsed = min(elapsed, self.age)
        if elapsed <= 0.:
            return
        main, support = self.holds[self.lead], self.holds[1 - self.lead]
        if self.episode == 0:
            if self.count == 3:
                if main or support:
                    self.progress = 0.
                else:
                    self.fill(elapsed / 4.)
        elif self.episode == 1:
            self.progress = max(0., self.progress - elapsed / 1.65)
        elif self.episode == 2:
            steps = math.ceil(elapsed * 120.)
            dt = elapsed / steps
            for _ in range(steps):
                self.dial = min(1., max(0., self.dial + dt * (.36 if main else -.24)))
                if support:
                    self.fill(dt / 1.3 if self.gold() else -dt)
                    if self.done:
                        break
        elif self.episode == 3:
            if not self.count:
                self.dial = .5 - .5 * math.cos(self.age * 1.85)
            elif support:
                self.fill(elapsed / 2.)
        elif self.episode == 4:
            if not support:
                self.dial = .5 + .46 * math.sin(self.age * 2.2)
            self.progress = (self.progress + elapsed / 2.1) % 1.
        elif self.episode == 5:
            self.progress = max(0., self.progress - elapsed / .78)
            if not self.progress:
                self.count = 0

    def input(self, role, bits, now):
        was_frozen = self.frozen(now)
        self.paused[role] = bool(bits & PAUSE)
        self.last[role] = now
        if was_frozen or self.frozen(now):
            self.freeze(now)
            return
        if len(self.seats) != 2 or self.previous:
            return
        # Advance under the last confirmed holds, never backdating an edge.
        self.advance(now)
        if self.age < 0. or self.done:
            return
        edge = bool(bits & STRIKE) and not self.holds[role]
        # An old hold after an interruption cannot become a new press.
        self.holds[role] = bool(bits & HELD) and (self.holds[role] or edge)
        if edge:
            self.strike(role)


class Switchboard:
    """Matching and payments run under the club lock, like the arcade tables."""

    def __init__(self, house):
        self.active = {}
        with house.db:
            house.db.execute(
                "CREATE TABLE IF NOT EXISTS dream_prize("
                "owner BLOB NOT NULL, episode INTEGER NOT NULL CHECK(episode BETWEEN 0 AND 5),"
                "PRIMARY KEY(owner, episode))"
            )
            # An existing prize with no balance is fully paid. Older saves did
            # not record partial awards, so never infer a debt from a stamp.
            house.db.execute(
                "CREATE TABLE IF NOT EXISTS dream_balance("
                "owner BLOB NOT NULL, episode INTEGER NOT NULL CHECK(episode BETWEEN 0 AND 5),"
                "due INTEGER NOT NULL CHECK(due BETWEEN 1 AND 3), PRIMARY KEY(owner,episode),"
                "FOREIGN KEY(owner,episode) REFERENCES dream_prize(owner,episode))"
            )
            # One slot per resident and phone. Keep its high-water mark after
            # delivery so even an old ACK replayed across a restart is harmless.
            house.db.execute(
                "CREATE TABLE IF NOT EXISTS dream_delivery("
                "owner BLOB NOT NULL, episode INTEGER NOT NULL CHECK(episode BETWEEN 0 AND 5),"
                "generation INTEGER NOT NULL CHECK(generation BETWEEN 1 AND 4294967295),"
                "pending INTEGER NOT NULL CHECK(pending IN (0,1)), PRIMARY KEY(owner,episode))"
            )
            latest, = house.db.execute("SELECT MAX(generation) FROM dream_delivery").fetchone()
            self.generation = latest or secrets.randbits(31)

    def number(self):
        self.generation += 1
        return self.generation

    def leave(self, seat):
        line = self.active.pop(seat, None)
        # The first answer opens a private screen immediately. Keep the
        # partner's final frame available until they too leave the phone.
        if line and not line.done:
            for other in line.seats:
                self.active.pop(other, None)

    def prune(self, club, now):
        for seat, line in list(self.active.items()):
            if self.active.get(seat) is not line:
                continue
            if line.done:
                if now >= line.expiry or seat not in club.house.people:
                    self.leave(seat)
                continue
            role = line.seats.index(seat)
            if (seat not in club.house.people
                    or now - line.last[role] >= (PAUSED_GRACE if line.paused[role] else GRACE)
                    or (len(line.seats) == 1 and now >= line.expiry)
                    or (len(line.seats) == 2 and club.house.apart(*line.seats))):
                self.leave(seat)
            elif line.frozen(now):
                line.freeze(now)

    def openings(self, house, viewer, now):
        # Only the six apartment bits. Neither identity nor the number of
        # callers at a given phone is part of the public reply.
        result = 0
        for seat, line in self.active.items():
            if (line.listed and seat != viewer and len(line.seats) == 1
                    and now < line.expiry and not line.frozen(now)
                    and not house.apart(viewer, seat)):
                result |= 1 << line.episode
        return result

    def join(self, house, seat, episode, helper, now, directory=False):
        # A posted request takes priority on the public bill. Keep arrival
        # order within each category and preserve the old private queue.
        candidates = self.active.items()
        if directory:
            candidates = sorted(candidates, key=lambda pair: not pair[1].listed)
        for other, line in candidates:
            if (len(line.seats) == 1 and line.episode == episode
                    and not (helper and line.helpers[0]) and not line.frozen(now)
                    and not house.apart(seat, other)):
                line.pair(seat, helper, self.number(), now)
                return line
        return Dream(episode, seat, helper, self.number(), now)

    @staticmethod
    def _pay(house, seat, episode):
        # The caller holds the write transaction for both the wallet and debt.
        owner = house.people[seat]
        key = owner, episode
        row = house.db.execute(
            "SELECT due FROM dream_balance WHERE owner=? AND episode=?", key
        ).fetchone()
        if not row:
            return 0
        amount = min(row[0], 240 - house.stats(seat)[1])
        if amount <= 0:
            return 0
        house.db.execute(
            "UPDATE resident SET pennies=pennies+?,rev=rev+1 WHERE id=?", (amount, owner)
        )
        if amount == row[0]:
            house.db.execute("DELETE FROM dream_balance WHERE owner=? AND episode=?", key)
        else:
            house.db.execute(
                "UPDATE dream_balance SET due=due-? WHERE owner=? AND episode=?", (amount, *key)
            )
        return amount

    @classmethod
    def collect(cls, house, seat):
        # Called after authentication. No partner, question or story data is needed.
        try:
            episodes = house.db.execute(
                "SELECT episode FROM dream_balance WHERE owner=? ORDER BY episode",
                (house.people[seat],),
            ).fetchall()
            if not episodes or house.stats(seat)[1] >= 240:
                return 0
            with house.db:
                if not house.db.in_transaction:
                    house.db.execute("BEGIN IMMEDIATE")
                return sum(cls._pay(house, seat, episode) for episode, in episodes)
        except sqlite3.Error:
            # A failed deposit must not prevent sign-in. Retry on next return.
            return 0

    @classmethod
    def settle(cls, house, line, now):
        paid = [0, 0]
        with house.db:
            if not house.db.in_transaction:
                house.db.execute("BEGIN IMMEDIATE")
            for role, seat in enumerate(line.seats):
                owner = house.people[seat]
                # The private answer is owed even if the purse is full or the
                # one-time prize was claimed on a previous visit.
                if not line.helpers[role]:
                    house.db.execute(
                        "INSERT INTO dream_delivery(owner,episode,generation,pending) VALUES(?,?,?,1) "
                        "ON CONFLICT(owner,episode) DO UPDATE SET generation=excluded.generation,pending=1 "
                        "WHERE excluded.generation > dream_delivery.generation",
                        (owner, line.episode, line.generation),
                    )
                claim = house.db.execute(
                    "INSERT INTO dream_prize(owner,episode) VALUES(?,?) "
                    "ON CONFLICT(owner,episode) DO NOTHING", (owner, line.episode)
                )
                if claim.rowcount:
                    house.db.execute(
                        "INSERT INTO dream_balance(owner,episode,due) VALUES(?,?,3)",
                        (owner, line.episode),
                    )
                paid[role] = cls._pay(house, seat, line.episode)
        line.paid = paid
        line.holds[:] = False, False
        line.expiry = now + RECEIPT

    @staticmethod
    def delivery(house, seat, episode, generation):
        # Sequence zero is out of band. This never joins, plays, pays, or
        # touches a partner's line. Only a durable local save should ACK.
        key = house.people[seat], episode
        try:
            row = house.db.execute(
                "SELECT generation FROM dream_delivery WHERE owner=? AND episode=? AND pending=1", key
            ).fetchone()
        except sqlite3.Error as exc:
            # A failed read cannot truthfully report that nothing was owed.
            raise OSError("Unable to read telephone delivery") from exc
        if row is None:
            return OFF
        if generation == row[0]:
            try:
                with house.db:
                    house.db.execute(
                        "UPDATE dream_delivery SET pending=0 WHERE owner=? AND episode=? AND generation=?",
                        (*key, generation),
                    )
                return OFF
            except sqlite3.Error:
                # Commit failed. Leave the receipt visible for a retry.
                pass
        return REPLY.pack(row[0], episode, 3, 0, 0, 0, 4, 0, 1, 0., 0., 0.)

    def answer(self, club, seat, command, now, directory=False):
        self.prune(club, now)
        op, bits, generation, seq = ACTION.unpack(command)
        episode = bits & 7
        if op != OP or episode >= 6 or seat not in club.house.people:
            return OFF
        if not seq:
            if bits != (PAUSE | HELD | STRIKE | episode):
                return OFF
            return self.delivery(club.house, seat, episode, generation)
        line = self.active.get(seat)
        if bits & JOIN:
            # Never wrap into a generation an older client could still ACK.
            if (self.generation >= 0xffffffff or line or generation
                    or seq != 1 or bits & (HELD | STRIKE | PAUSE)):
                return OFF
            line = self.join(club.house, seat, episode, bool(bits & HELPER), now,
                             directory and club.open_house)
            self.active[seat] = line
            return line.reply(line.seats.index(seat), now)
        if not line or line.episode != episode or not generation:
            return OFF
        role = line.seats.index(seat)
        handover = role == 0 and generation == line.previous
        if generation != line.generation and not handover:
            return OFF
        if seq <= line.sequence[role] or line.done:
            return line.reply(role, now)
        line.sequence[role] = seq
        if role == 0 and line.previous:
            # A poll already in flight when the second person joined
            # learns the shared number but cannot make the first move.
            line.previous = 0
            line.clock = now
            bits &= ~(HELD | STRIKE)
        # Explicit second press while alone on a negotiated Open House line.
        # Only the caller who needs a partner can post. No repeated extensions.
        if (directory and club.open_house and len(line.seats) == 1 and not line.listed
                and not line.helpers[0] and bits == (episode | HELD | STRIKE)):
            line.listed = True
            line.expiry = now + 120.
        line.input(role, bits, now)
        if line.done:
            try:
                self.settle(club.house, line, now)
            except sqlite3.Error:
                # input marked both seats done before the transaction began.
                # Discard both final frames if either half failed to commit.
                line.done = False
                self.leave(seat)
                return OFF
        return line.reply(role, now)
