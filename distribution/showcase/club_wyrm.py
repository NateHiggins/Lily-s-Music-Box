"""The Vantry WYRM-STACK cabinet, driven by the club's clock and lock."""

import math
import random
import secrets
import struct
import time

from club_house import ACTION, ARCADE, POSE_EPS

DIAL = 1 << 18
WYRM = 39
JOIN, WATCH, POLL, UP, RIGHT, DOWN, LEFT, PULSE, LEAVE = range(1, 10)
LOOK = 10  # Read the physical glass from the aisle, without reserving a place.
WAITING, COUNTDOWN, PLAYING, WIN, CRASH, OVERFLOW, ABANDONED = range(1, 8)
STEER, OPERATOR, AUDIENCE, THIRD, FOURTH = range(1, 6)
PLAYERS = (STEER, OPERATOR, THIRD, FOURTH)
JOIN3, JOIN4 = 11, 12
TEAM_SIZE = {JOIN: 2, JOIN3: 3, JOIN4: 4}
# Generation, phase, role, score, slams, seconds, paid, heading, audience,
# completed steps and the 32 x 12 face. No account or seat identifiers.
REPLY = struct.Struct("<I8BI384s")
OFF = bytes(REPLY.size)
COLS, ROWS, WELL_LAST = 32, 12, 10
STEP, DRIFT = .24, .65
HEARTBEAT = 1.5
VECTORS = {UP: (0, -1), RIGHT: (1, 0), DOWN: (0, 1), LEFT: (-1, 0)}
SHAPES = (
    ((0, 0), (1, 0), (0, 1), (1, 1)),
    ((0, -1), (0, 0), (0, 1), (1, 0)),
    ((0, -1), (0, 0), (0, 1), (0, 2)),
    ((0, -1), (0, 0), (0, 1), (1, 1)),
)


def reached(row):
    # The physical screen is in the west bank. MARKS[0] is passage-local.
    return (
        row[5] == ARCADE and not row[6] & 12
        and -.35 - POSE_EPS <= row[2] <= .65 + POSE_EPS
        and row[1] >= 12.38 - POSE_EPS
        and math.hypot(row[1] - 12.38, row[3] - 41.685) <= 3.4 + POSE_EPS
    )


class Board:
    """Port of wyrm_stack_board.gd. Club play opens with a piece already in play."""

    def __init__(self):
        self.random = random.Random(1929)
        self.wyrm = [(16, 6), (15, 6), (14, 6)]
        self.heading = self.turn = RIGHT
        self.stack = set()
        self.grow = self.score = self.slams = self.loss = 0
        self.pellet = (20, 6)
        self.piece = [(30, 6), (31, 6), (30, 7), (31, 7)]

    def place_pellet(self):
        self.pellet = None
        for _ in range(64):
            cell = self.random.randint(WELL_LAST + 2, COLS - 3), self.random.randint(1, ROWS - 2)
            if cell not in self.stack and cell not in self.wyrm and cell not in self.piece:
                self.pellet = cell
                return

    def spawn_piece(self):
        shape = self.random.choice(SHAPES)
        y = self.random.randint(2, ROWS - 3)
        cells = [(COLS - 2 + dx, y + dy) for dx, dy in shape]
        self.piece = [p for p in cells if p not in self.wyrm]

    def step(self):
        self.heading = self.turn
        x, y = self.wyrm[0]
        dx, dy = VECTORS[self.heading]
        head = (x + dx, y + dy)
        leaving = None if self.grow else self.wyrm[-1]
        if (not 0 <= head[0] < COLS or not 0 <= head[1] < ROWS or head in self.stack
                or (head in self.wyrm and head != leaving)):
            self.loss = CRASH
            return
        if head in self.piece:
            self.piece.remove(head)
            self.score += 1
            self.grow += 1
        if head == self.pellet:
            self.score += 1
            self.grow += 1
            if not self.piece:
                self.spawn_piece()
            self.place_pellet()
        self.wyrm.insert(0, head)
        if self.grow:
            self.grow -= 1
        else:
            self.wyrm.pop()

    def lock(self):
        self.stack.update(self.piece)
        if any(x > WELL_LAST for x, _ in self.piece):
            self.loss = OVERFLOW
        self.piece = []
        column = 0
        while column < COLS:
            if not all((column, y) in self.stack for y in range(ROWS)):
                column += 1
                continue
            self.stack = {(x - int(x > column), y) for x, y in self.stack if x != column}
            self.score += 3
            del self.wyrm[max(2, len(self.wyrm) - 2):]

    def drift(self):
        if any(x == 0 or (x - 1, y) in self.stack for x, y in self.piece):
            self.lock()
            return
        moved = [(x - 1, y) for x, y in self.piece]
        self.piece = [p for p in moved if p not in self.wyrm]
        carved = len(moved) - len(self.piece)
        self.score += carved
        self.grow += carved

    def fits(self, cells):
        return all(
            0 <= x < COLS and 0 <= y < ROWS
            and (x, y) not in self.stack and (x, y) not in self.wyrm
            for x, y in cells
        )

    def operate(self, kind):
        if not self.piece:
            return
        if kind in (UP, DOWN):
            moved = [(x, y + VECTORS[kind][1]) for x, y in self.piece]
            if self.fits(moved):
                self.piece = moved
        elif kind == PULSE:
            px, py = self.piece[min(1, len(self.piece) - 1)]
            turned = [(px - (y - py), py + (x - px)) for x, y in self.piece]
            if self.fits(turned):
                self.piece = turned
            while all(x > 0 and (x - 1, y) not in self.stack for x, y in self.piece):
                self.piece = [(x - 1, y) for x, y in self.piece]
            self.lock()
            self.slams += 1

    def face(self):
        cells = bytearray(COLS * ROWS)
        for value, points in ((1, self.stack), (2, self.piece), (4, self.wyrm)):
            for x, y in points:
                cells[y * COLS + x] = value
        if self.pellet:
            x, y = self.pellet
            cells[y * COLS + x] = 3
        x, y = self.wyrm[0]
        cells[y * COLS + x] = 5
        return cells


class SharedCabinet:
    """Shared waiting list, spectator exclusions, heartbeat and prize transaction."""

    abandoned = ABANDONED
    wait_seconds = 20.
    flexible = False

    def __init__(self, house):
        if self.ledger is not None:  # Free exhibitions have no claim or wallet table.
            with house.db:
                house.db.execute(
                    f"CREATE TABLE IF NOT EXISTS {self.ledger}("
                    "owner BLOB PRIMARY KEY, paid REAL NOT NULL)"
                )
        self.generation = secrets.randbits(32)
        self.roles = {}
        self.touched = {}
        self.sequence = {}
        self.paid = set()
        self.phase = 0
        self.capacity = 2

    def attendance(self, public=False):
        # Low nibble remains the original private audience count. The high
        # nibble advertises a trio (4 + players) or quartet (8 + players).
        watchers = sum(role == AUDIENCE for role in self.roles.values())
        occupied = len(self.roles) - watchers
        group = 0 if self.capacity == 2 else 4 * (self.capacity - 2) + occupied
        return group << 4 | (0 if public else watchers)

    def finish(self, phase, now):
        self.phase = phase
        self.deadline = now + 6.

    def leave(self, seat, now=None):
        role = self.roles.pop(seat, None)
        if not role:
            return
        self.touched.pop(seat)
        self.sequence.pop(seat)
        if not self.roles:
            self.phase = 0
        elif role != AUDIENCE and self.phase <= PLAYING:
            # A departing last volunteer leaves a free control. Keep the
            # original deadline. Never renumber hands or transfer the lead.
            if (self.flexible and self.phase == WAITING and role != STEER
                    and not any(r != AUDIENCE and r > role for r in self.roles.values())):
                return
            self.finish(self.abandoned, time.monotonic() if now is None else now)

    def prune(self, club, now):
        if not self.phase:
            return
        if self.phase >= WIN and now >= self.deadline:
            self.roles.clear()
            self.touched.clear()
            self.sequence.clear()
            self.phase = 0
            return
        for seat in tuple(self.roles):
            row = club.rows.get(seat)
            if (
                not row or not self.reached(row)
                or seat not in club.house.people or seat in club.house.pending
                or seat in club.billiards.players
                or now - min(self.touched[seat], club.last[seat]) >= HEARTBEAT
            ):
                self.leave(seat, now)

        # At closing time count only live players after pruning. No observer
        # becomes a player, and a private invitation keeps its exact size.
        if self.phase == WAITING and now >= self.deadline:
            players = sum(role != AUDIENCE for role in self.roles.values())
            if self.flexible and players >= 2:
                self.capacity = players
                # Rebuild team-dependent pieces (lift routes, turn order,
                # runner obstacles) before controls unlock. Keep seat IDs,
                # roles, generation and input sequence numbers unchanged.
                self.new_game()
                self.count_down(now)
            else:
                self.finish(self.abandoned, now)

    def count_down(self, now):
        self.phase = COUNTDOWN
        self.start = self.deadline = now + 3.

    def join(self, house, seat, kind, now):
        # Plain JOIN fills any open control. An explicit trio or quartet
        # request cannot resize another player's lobby or steal a control.
        if self.phase and kind in (JOIN3, JOIN4) and self.capacity != TEAM_SIZE[kind]:
            return False
        if seat in self.roles:
            return (self.roles[seat] == AUDIENCE) == (kind == WATCH)
        if kind == WATCH:
            if self.phase not in (WAITING, COUNTDOWN, PLAYING):
                return False
            if any(house.apart(seat, member) for member in self.roles):
                return False
            role = AUDIENCE
        elif not self.phase:
            self.capacity = TEAM_SIZE[kind]
            self.generation = (self.generation + 1) & 0xffffffff or 1
            self.ticks = 0
            self.new_game()
            self.paid.clear()
            self.phase = WAITING
            self.deadline = now + self.wait_seconds
            role = STEER
        elif self.phase == WAITING:
            excluded = [other for other in self.roles if house.apart(seat, other)]
            if any(self.roles[other] != AUDIENCE for other in excluded):
                return False
            # A spectator cannot prevent a valid player from joining.
            for other in excluded:
                self.leave(other, now)
            occupied = sum(r != AUDIENCE for r in self.roles.values())
            role = PLAYERS[occupied]
            if occupied + 1 == self.capacity:
                self.count_down(now)
        else:
            return False
        self.roles[seat] = role
        self.touched[seat] = now
        self.sequence[seat] = 0
        return True

    def answer(self, club, seat, command, now):
        # Club.lock is held and prune() checked the previous heartbeat.
        op, kind, generation, seq = ACTION.unpack(command)
        if op != self.action:
            return self.off
        if kind == LOOK:
            # A passer-by cannot advance play, renew a lease, or learn the
            # turn token, prize status, audience count or player identities.
            if generation or seq or not self.phase or seat in self.roles:
                return self.off
            if any(club.house.apart(seat, member) for member in self.roles):
                return self.off
            return self.snapshot(now)
        if kind == WATCH or kind in TEAM_SIZE:
            if generation or seq or not self.join(club.house, seat, kind, now):
                return self.off
        elif generation != self.generation or seat not in self.roles:
            return self.off
        elif kind in (POLL, LEAVE):
            if seq:
                return self.off
            if kind == LEAVE:
                self.leave(seat, now)
                return self.off
        elif not seq or self.roles[seat] == AUDIENCE or not self.allowed(self.roles[seat], kind):
            return self.off
        self.touched[seat] = now
        role = self.roles[seat]
        if role != AUDIENCE:
            # Finish elapsed motion before applying a new press. Even an
            # early tap consumes its serial, so replay cannot fire it later.
            self.advance(club.house, now)
            if seq > self.sequence[seat]:
                self.sequence[seat] = seq
                if self.phase == PLAYING:
                    self.press(role, kind, club.house, now)
        return self.snapshot(now, seat)

    def stamp(self, house, active_roles):
        # Only a participating player still in this generation can earn a
        # pin. Audience seats never qualify, even on a winning team.
        seats = (seat for seat, role in self.roles.items()
                 if role in PLAYERS and role in active_roles)
        house.add_honor(seats, self.honor)

    def settle(self, house, active_roles):
        # All purses and cooldowns live in one transaction. Rematches
        # remain playable while individual households wait to earn again.
        paid = set()
        stamp = time.time()
        with house.db:
            if not house.db.in_transaction:
                house.db.execute("BEGIN IMMEDIATE")
            for seat, role in self.roles.items():
                if role == AUDIENCE or house.stats(seat)[1] >= 240:
                    continue
                owner = house.people[seat]
                allowed = house.db.execute(
                    f"INSERT INTO {self.ledger} VALUES(?,?) ON CONFLICT(owner) DO UPDATE SET "
                    f"paid=excluded.paid WHERE {self.ledger}.paid <= excluded.paid-300",
                    (owner, stamp),
                ).rowcount
                if allowed:
                    house.db.execute(
                        "UPDATE resident SET pennies=pennies+1,rev=rev+1 WHERE id=?",
                        (owner,),
                    )
                    paid.add(seat)
            # Independent of the payout cap and five-minute cooldown.
            self.stamp(house, active_roles)
        self.paid = paid


class Cabinet(SharedCabinet):
    action = WYRM
    honor = 1 << 0
    ledger = "wyrm_prize"
    reached = staticmethod(reached)
    off = OFF

    def new_game(self):
        self.board = Board()
        self.drifts = 0
        self.engaged = set()
        self.pilot = None

    def check(self, house, now):
        if self.board.loss:
            self.finish(self.board.loss, now)
        elif self.board.score >= 5 and self.board.slams:
            self.settle(house, self.engaged)
            self.finish(WIN, now)

    def advance(self, house, now):
        if self.phase == COUNTDOWN and now >= self.start:
            self.phase = PLAYING
            self.deadline = self.start + 120.
        # Resolve all earlier steps in chronological order before the new
        # input. Movement wins a tie with piece drift, as on the solo cabinet.
        while self.phase == PLAYING:
            step = (self.ticks + 1) * STEP
            drift = (self.drifts + 1) * DRIFT
            if min(step, drift) > min(now - self.start, 120.) + 1e-8:
                if now >= self.deadline:
                    self.finish(ABANDONED, now)
                break
            if step <= drift:
                self.ticks += 1
                if self.board.turn != self.board.heading:
                    self.engaged.add(self.pilot)
                self.board.step()
            else:
                self.drifts += 1
                self.board.drift()
            self.check(house, now)

    def allowed(self, role, kind):
        if role == STEER:
            return kind in ((UP, DOWN) if self.capacity == 4 else VECTORS)
        if role == OPERATOR and self.capacity == 4:
            return kind in (LEFT, RIGHT)
        if self.capacity == 2:
            return kind in (UP, DOWN, PULSE)
        if role == PLAYERS[self.capacity - 1]:
            return kind == PULSE
        return kind in (UP, DOWN)

    def press(self, role, kind, house, now):
        if role == STEER or (role == OPERATOR and self.capacity == 4):
            if abs(kind - self.board.heading) != 2:
                self.pilot = role
                self.board.turn = kind
        else:
            before = self.board.piece
            self.board.operate(kind)
            if self.board.piece != before:
                self.engaged.add(role)
            self.check(house, now)

    def snapshot(self, now, seat=None):
        public = seat is None
        return REPLY.pack(
            0 if public else self.generation, self.phase, self.roles.get(seat, 0),
            min(255, self.board.score), self.board.slams,
            max(0, math.ceil(self.deadline - now)), int(seat in self.paid), self.board.heading,
            self.attendance(public), self.ticks, self.board.face(),
        )
