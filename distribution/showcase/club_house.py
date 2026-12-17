"""Persistent, server-owned 4B collections. The club lock serializes commands."""

from array import array
from concurrent.futures import Future
from contextlib import closing
from itertools import combinations
from typing import NamedTuple
import hashlib
import hmac
import math
import secrets
import sqlite3
import struct
import threading
import time

import club_desk

# op, item, expected personal revision, target seat or exact offer id
ACTION = struct.Struct("<BBII")
# revision, wallet, owned, installed, stamp mask, result, direction, item, peer, offer
HOME = struct.Struct("<IBBBBBBBII")
NONE = ACTION.pack(0, 0, 0, 0)
BUY, PLACE, PACK, GIVE, ACCEPT, CANCEL = range(1, 7)


SWAP, INVITE, VISIT = 7, 13, 14
BLOCK, RESTORE = 15, 16
FILE_REPORT = 37
ARRANGE = 45
CARD_GIVE, CARD_SWAP, CARD_SHOW = 60, 61, 66
CARD_OFFERS = range(CARD_GIVE, CARD_SHOW)
GATHER = 67
PARTY, WAITING = 0x80, 0x08  # Only INVITE/VISIT items, low bits count the host too.
# X/Z centres of the six 4B rails in the same order as souvenir.gd.
# The four metre reach includes the travel from either end to the centre.
FITTINGS = (
    (3., -6.95), (.75, -7.08), (3., -7.025),
    (4.78, -4.02), (1.49, -4.72), (5.49, -3.975),
)
DEFAULT_LAYOUT = 0x777777  # Six four-bit stops, centred on 7.
RECENT_SECONDS = 90.0
PITCH, PRESS, ALTERNATE, PRINT = 17, 18, 19, 20
STREET, ARCADE, BAR = 1, 3, 4
ISSUES = (5, 6, 9, 10)
FLAT = 254
PUNCH, HARMONY = 21, 22
BELLS, RING = 23, 24
FREIGHT, DISPATCH = 25, 26
ENAMEL, PIN = 27, 28
CONSIGN, WITHDRAW, COLLECT = SONGPOST_OPS = (29, 30, 31)
PLAY_SIDE, LIFT_NEEDLE = PRESSING_OPS = (32, 33)
SONGPOSTS = ((-33, -0.18, 43), (-161, -2, 175))
SONG_CARD = struct.Struct("<8I")
# Filter before counting or paging. Seat caches cannot cover an offline maker.
CATALOGUE = """
    FROM songpost s WHERE seller != :me
    AND NOT EXISTS (SELECT 1 FROM separation WHERE owner=:me AND other=s.seller)
    AND NOT EXISTS (SELECT 1 FROM separation WHERE owner=s.seller AND other=:me)
"""
# Rendering an unfamiliar room can delay the next heartbeat. Keep the job
# reserved briefly, but don't transact against a stale partner's position.
FREIGHT_GRACE = 5.0
FREIGHT_LIVE = 1.5
CONSERVATORY, LUGGAGE = 7, 8
BENCHES = ((-2.78, 1.32), (-2.78, -1.15), (2.78, -1.15))
FREIGHT_STAMP = 1 << 7  # Only venues 0..6 cut records.
CHANGES = (0x55, 0x99, 0x93, 0x65, 0xA3, 0xC9)
MECHANISM = 1 << 5
BLANK = bytes(16)
DETAIL = struct.Struct("<BBBB")


# Poses cross the wire as float32. Preserve exact decimal edges after rounding.
POSE_EPS = 1e-5
# Round the limits once to the same float32 as the wire so exact door,
# floor and ceiling edges stay outside 4B, as they do in Bandstand.update.
FLAT_X0, FLAT_X1, FLAT_Y0, FLAT_Y1, FLAT_Z0, FLAT_Z1 = array(
    "f", [0.15, 5.9, -75.3, -72.3, -7.55, -1.9]
)


def in_flat(row):
    # Same open bounds as Bandstand.update, expressed in wire coordinates.
    # HIDDEN deliberately has no position and can never operate the player.
    x, y, z = row[1:4]
    return (
        row[5] == FLAT
        and not row[6] & 4
        and FLAT_X0 < x < FLAT_X1
        and FLAT_Y0 < y < FLAT_Y1
        and FLAT_Z0 < z < FLAT_Z1
    )


def songpost_at(row):
    if row[5] == STREET and not row[6] & 4:
        for booth, (x, y, z) in enumerate(SONGPOSTS, 1):
            if (
                abs(row[2] - y) <= 0.9 + POSE_EPS
                and math.hypot(row[1] - x, row[3] - z) <= 3.4 + POSE_EPS
            ):
                return booth
    return 0


def in_workshop(row):
    x, y, z = row[1:4]
    return (
        row[5] == ARCADE
        and not row[6] & 4
        and 10.25 - POSE_EPS <= x <= 18.10 + POSE_EPS
        and -0.35 - POSE_EPS <= y <= 0.65 + POSE_EPS
        and 51.12 - POSE_EPS <= z <= 55.2 + POSE_EPS
    )


class Waybill(NamedTuple):
    porter: int
    orders: tuple[int, ...]
    tickets: tuple[int, ...]  # Invitation and six single-use counter actions.


class Offer(NamedTuple):
    sender: int
    receiver: int
    item: int
    ticket: int
    expires: float
    kind: int
    freight: Waybill | None = None


class House:
    def __init__(self, path):
        self.database = path / "house.sqlite"
        self._admissions = threading.Condition()
        self._arrivals = {}
        self._saving = False
        self.db = sqlite3.connect(self.database, check_same_thread=False)
        # Local records only. The game connection must keep reading while a
        # newcomer commits on a separate socket worker.
        self.db.execute("PRAGMA journal_mode=WAL").fetchone()
        self.db.execute("PRAGMA synchronous=FULL")
        self.db.executescript("""
            CREATE TABLE IF NOT EXISTS club(id INTEGER PRIMARY KEY, salt BLOB);
            CREATE TABLE IF NOT EXISTS last_exchange(
                owner BLOB PRIMARY KEY, slip INTEGER NOT NULL CHECK(slip BETWEEN 101 AND 184));
            CREATE TABLE IF NOT EXISTS midway_honor(
                owner BLOB PRIMARY KEY, flags INTEGER NOT NULL CHECK(flags BETWEEN 1 AND 31));
            CREATE TABLE IF NOT EXISTS midway_card(
                owner BLOB PRIMARY KEY,
                wyrm INTEGER NOT NULL CHECK(wyrm BETWEEN 0 AND 99),
                paper INTEGER NOT NULL CHECK(paper BETWEEN 0 AND 99),
                midway INTEGER NOT NULL CHECK(midway BETWEEN 0 AND 99),
                relevo INTEGER NOT NULL CHECK(relevo BETWEEN 0 AND 99),
                orbit INTEGER NOT NULL CHECK(orbit BETWEEN 0 AND 99),
                display INTEGER NOT NULL DEFAULT 0 CHECK(display BETWEEN 0 AND 5),
                CHECK(CASE display WHEN 1 THEN wyrm WHEN 2 THEN paper WHEN 3 THEN midway
                    WHEN 4 THEN relevo WHEN 5 THEN orbit ELSE 1 END > 0));
            -- A zero-count row is a receipt. Never recreate a card given away.
            INSERT OR IGNORE INTO midway_card(owner,wyrm,paper,midway,relevo,orbit)
                SELECT owner,flags & 1,(flags >> 1) & 1,(flags >> 2) & 1,
                       (flags >> 3) & 1,(flags >> 4) & 1 FROM midway_honor;
            CREATE TABLE IF NOT EXISTS freight_shift(
                owner BLOB PRIMARY KEY, shifts INTEGER NOT NULL, paid REAL NOT NULL);
            CREATE TABLE IF NOT EXISTS bath_shift(
                owner BLOB PRIMARY KEY, shifts INTEGER NOT NULL, paid REAL);
            CREATE TABLE IF NOT EXISTS florist(
                owner BLOB PRIMARY KEY, bouquet INTEGER NOT NULL CHECK(bouquet BETWEEN 13 AND 39),
                requested INTEGER NOT NULL CHECK(requested BETWEEN 0 AND 5), paid REAL);
            CREATE TABLE IF NOT EXISTS tower_shift(
                owner BLOB PRIMARY KEY, paid REAL NOT NULL);
            CREATE TABLE IF NOT EXISTS bell_shift(
                owner BLOB PRIMARY KEY, shifts INTEGER NOT NULL, paid REAL NOT NULL);
            CREATE TABLE IF NOT EXISTS edition(
                owner BLOB PRIMARY KEY, story INTEGER NOT NULL, paid REAL NOT NULL);
            CREATE TABLE IF NOT EXISTS back_issue(
                owner BLOB NOT NULL, story INTEGER NOT NULL, PRIMARY KEY(owner,story));
            INSERT OR IGNORE INTO back_issue SELECT owner,story FROM edition;
            CREATE TABLE IF NOT EXISTS separation(
                receipt INTEGER PRIMARY KEY AUTOINCREMENT,
                owner BLOB NOT NULL, other BLOB NOT NULL, UNIQUE(owner,other));
            CREATE TABLE IF NOT EXISTS enamel(
                owner BLOB PRIMARY KEY, design INTEGER NOT NULL CHECK(design BETWEEN 1 AND 512));
            CREATE TABLE IF NOT EXISTS songpost(
                listing INTEGER PRIMARY KEY AUTOINCREMENT, seller BLOB NOT NULL UNIQUE,
                tune INTEGER NOT NULL CHECK(tune BETWEEN 1 AND 16777215));
            CREATE TABLE IF NOT EXISTS keepsake(
                owner BLOB PRIMARY KEY, tune INTEGER NOT NULL CHECK(tune BETWEEN 1 AND 16777215));
            CREATE TABLE IF NOT EXISTS music_roll(
                owner BLOB PRIMARY KEY, score BLOB NOT NULL CHECK(length(score)=16));
            CREATE TABLE IF NOT EXISTS household_layout(
                owner BLOB NOT NULL, item INTEGER NOT NULL CHECK(item BETWEEN 0 AND 5),
                stop INTEGER NOT NULL CHECK(stop BETWEEN 0 AND 14), PRIMARY KEY(owner,item));
            CREATE TABLE IF NOT EXISTS pressing(
                owner BLOB NOT NULL, venue INTEGER NOT NULL CHECK(venue BETWEEN 0 AND 6),
                serial INTEGER NOT NULL, tracks BLOB NOT NULL CHECK(length(tracks)=32),
                PRIMARY KEY(owner,venue));
            CREATE TABLE IF NOT EXISTS needle(
                owner BLOB PRIMARY KEY, venue INTEGER NOT NULL CHECK(venue BETWEEN 0 AND 6));
            CREATE TABLE IF NOT EXISTS resident(
                id BLOB PRIMARY KEY, secret BLOB NOT NULL, rev INTEGER DEFAULT 0,
                pennies INTEGER DEFAULT 4 CHECK(pennies>=0), owned INTEGER DEFAULT 0,
                placed INTEGER DEFAULT 0 CHECK((placed & owned)=placed), stamps INTEGER DEFAULT 0);
        """)
        with self.db:
            self.db.execute(
                "INSERT OR IGNORE INTO club VALUES(1,?)", (secrets.token_bytes(16),)
            )
        with self.db:
            club_desk.install(self.db)
        self.recent = {}
        self.salt = self.db.execute("SELECT salt FROM club WHERE id=1").fetchone()[0]
        self.people = {}
        self.pending = {}
        self._next_ticket = secrets.randbelow(0xFFFFFFFF)
        self.copies = {}
        self.archives = {}
        self.paid = set()
        self.ringing = {}
        self.wages = set()
        self.freight_paid = set()
        self.arrived = set()
        self.harmony = set()
        self.blocks = {}

    def key(self, identity):
        row = self.db.execute(
            "SELECT secret FROM resident WHERE id=?", (identity,)
        ).fetchone()
        return row[0] if row else None

    @staticmethod
    def _insert(db, identity, answer):
        row = db.execute(
            "INSERT INTO resident(id,secret) VALUES(?,?) ON CONFLICT(id) DO NOTHING",
            (identity, answer),
        )
        return row.rowcount == 1

    def _save_arrivals(self, batch, timeout):
        # This writer is independent of both the game connection and club
        # lock. Keep FULL durability but pay one disk flush per waiting group.
        uri = self.database.resolve().as_uri() + "?mode=rw"
        with closing(sqlite3.connect(uri, uri=True, timeout=timeout)) as writer:
            writer.execute("PRAGMA synchronous=FULL")
            with writer:
                return [self._insert(writer, ident, key) for ident, key in batch.values()]

    def enrol(self, identity, answer):
        if not hmac.compare_digest(hashlib.sha256(answer).digest(), identity):
            raise ValueError("registration")
        deadline = time.monotonic() + 5.
        result = Future()
        with self._admissions:
            self._arrivals[result] = identity, answer
            # While one worker commits, the others form the next group.
            # Any waiter can serve it. Every request gets its own outcome.
            if not self._admissions.wait_for(lambda: result.done() or not self._saving, 5.):
                self._arrivals.pop(result, None)
                raise ValueError("registration unavailable")
            if not result.done():
                self._saving = True
                batch, self._arrivals = self._arrivals, {}
            else:
                batch = None
        if batch:
            outcomes = [None] * len(batch)
            try:
                outcomes = self._save_arrivals(batch, max(0., deadline - time.monotonic()))
            except (sqlite3.Error, OSError):
                # No entrant receives a success before the entire commit.
                pass
            finally:
                with self._admissions:
                    for request, saved in zip(batch, outcomes):
                        request.set_result(saved)
                    self._saving = False
                    self._admissions.notify_all()
        if result.result() is None:
            raise ValueError("registration unavailable")
        if not result.result():
            raise ValueError("already registered")

    def register(self, seat, identity, answer, nonce, *, created=False):
        key = self.key(identity)
        if identity in self.people.values():
            raise ValueError("already seated")
        if created:
            if key is None or not hmac.compare_digest(key, answer):
                raise ValueError("registration")
        elif key is None:
            if not hmac.compare_digest(hashlib.sha256(answer).digest(), identity):
                raise ValueError("registration")
            with self.db:
                if not self._insert(self.db, identity, answer):
                    raise ValueError("already registered")
        elif not hmac.compare_digest(hmac.digest(key, nonce, "sha256"), answer):
            raise ValueError("return")
        if club_desk.suspended(self.db, identity):
            raise ValueError("admission declined")
        self.people[seat] = identity
        copy = self.db.execute(
            "SELECT story FROM edition WHERE owner=?", (identity,)
        ).fetchone()
        self.copies[identity] = copy[0] if copy else 0
        self.archives[seat] = sum(
            1 << ISSUES.index(story)
            for (story,) in self.db.execute(
                "SELECT story FROM back_issue WHERE owner=?", (identity,)
            )
            if story in ISSUES
        )
        self.blocks[seat] = dict(
            self.db.execute(
                "SELECT other,receipt FROM separation WHERE owner=? ORDER BY receipt",
                (identity,),
            )
        )

    def apart(self, a, b):
        return self.people.get(b) in self.blocks.get(a, {}) or self.people.get(
            a
        ) in self.blocks.get(b, {})

    def latest_block(self, seat):
        return next(reversed(self.blocks[seat].values()), 0)

    def separate(self, club, seat, op, target):
        owner = self.people[seat]
        if op == RESTORE:
            if not target or target != self.latest_block(seat):
                return 11
            self.db.execute(
                "DELETE FROM separation WHERE owner=? AND receipt=?", (owner, target)
            )
            self.blocks[seat].popitem()
            return 10
        if target == seat or target not in self.people or self.apart(seat, target):
            return 12
        self.protect(club, seat, self.people[target])
        return 9

    def protect(self, club, seat, other):
        # A departed seat may already have rejoined under another number.
        # Match the same household even if it blocked the reporter first.
        owner = self.people[seat]
        target = next((n for n, who in self.people.items() if who == other), None)
        if other not in self.blocks[seat]:
            receipt = self.db.execute(
                "INSERT INTO separation(owner,other) VALUES(?,?)", (owner, other)
            ).lastrowid
            self.blocks[seat][other] = receipt
        if target is None:
            return
        left, right = self.pending.get(seat), self.pending.get(target)
        if self.party(left) and self.party(right) and left.sender == right.sender:
            # Decline an outstanding addition first. For two accepted guests
            # the blocker leaves. A host can remove a single guest.
            if left.kind == INVITE or right.kind == INVITE:
                self.decline_pending(left.sender)
            else:
                self.cancel(target if seat == left.sender else seat)
        elif left and left == right:
            self.cancel(seat)
        club.billiards.separate(seat, target)
        for a, b in ((target, seat), (seat, target)):
            if a in club.bower:
                club.bower[a][1].pop(b, None)
        if seat in club.baths.active and target in club.baths.active[seat].team:
            club.baths.leave(seat)

    def remember(self, seat, target, zone, now):
        # Only a row actually selected for this viewer counts. No raw poses,
        # no inferred neighbours from admission, aggregate totals or broadcasts.
        if seat == target or seat not in self.people or target not in self.people:
            return
        seen = self.recent.setdefault(seat, {})
        seen.pop(target, None)
        seen[target] = (self.people[target], zone, now)
        while len(seen) > 64:
            del seen[next(iter(seen))]

    def forget_old(self, seat, now):
        seen = self.recent.get(seat)
        while seen:
            first = next(iter(seen))
            if now - seen[first][2] < RECENT_SECONDS:
                break
            del seen[first]

    def file_report(self, club, seat, reason, rev, target, now):
        if not 1 <= reason <= 4 or rev or not target or seat == target:
            return 34
        snapshot = self.recent.get(seat, {}).get(target)
        if not snapshot or not 0 <= now - snapshot[2] < RECENT_SECONDS:
            return 33
        other, zone, _ = snapshot
        owner = self.people[seat]
        if other == owner:
            return 34
        outcome = club_desk.submit(self.db, owner, other, seat, target, reason, zone)
        # A full inbox or earlier report must never prevent personal protection.
        self.protect(club, seat, other)
        return {"filed": 30, "duplicate": 31, "limit": 32}[outcome]

    def stats(self, seat):
        return self.db.execute(
            "SELECT rev,pennies,owned,placed,stamps FROM resident WHERE id=?",
            (self.people[seat],),
        ).fetchone()

    def honors(self, seat):
        # Never infer participation from an old team payout. A returning
        # identity earns its first pin on a newly completed round.
        row = self.db.execute(
            "SELECT flags FROM midway_honor WHERE owner=?", (self.people.get(seat),)
        ).fetchone()
        return row[0] if row else 0

    def add_honor(self, seats, flag):
        """Called inside the cabinet's settlement transaction, under the club lock."""
        owners = [self.people[n] for n in dict.fromkeys(seats)]
        self.db.executemany(
            "INSERT INTO midway_honor(owner,flags) VALUES(?,?) ON CONFLICT(owner) DO UPDATE "
            "SET flags=midway_honor.flags | excluded.flags "
            "WHERE (midway_honor.flags & excluded.flags)=0",
            ((owner, flag) for owner in owners),
        )
        # Each eligible play earns another copy, independent of money and
        # of whether the permanent pin was already earned. No wallet edit.
        award = tuple((flag >> i) & 1 for i in range(5))
        self.db.executemany(
            "INSERT INTO midway_card(owner,wyrm,paper,midway,relevo,orbit) VALUES(?,?,?,?,?,?) "
            "ON CONFLICT(owner) DO UPDATE SET wyrm=min(99,wyrm+excluded.wyrm),"
            "paper=min(99,paper+excluded.paper),midway=min(99,midway+excluded.midway),"
            "relevo=min(99,relevo+excluded.relevo),orbit=min(99,orbit+excluded.orbit)",
            ((owner, *award) for owner in owners),
        )

    def cards(self, seat):
        row = self.db.execute(
            "SELECT wyrm,paper,midway,relevo,orbit,display FROM midway_card WHERE owner=?",
            (self.people.get(seat),),
        ).fetchone()
        return bytes(row) if row else bytes(6)

    @staticmethod
    def card_pair(club, sender, receiver):
        return (not club.open_house and sender in club.card_seats
                and receiver in club.card_seats)

    def display_card(self, club, seat, item, target, in_room, pending):
        row = club.rows[seat]
        # A solo 4B reports HIDDEN, normalized to a blank pose with flag 4.
        # Only check bounds and pause for an actual, visible FLAT pose.
        if (seat not in club.card_seats or item > 5 or target or not in_room
                or (row[5] != 255 and not in_flat(row))):
            return 2
        if pending and (pending.kind != VISIT or pending.sender != seat):
            return 7
        stock = self.cards(seat)
        display = 0 if item == 5 else item + 1
        if display == stock[5] or (display and not stock[item]):
            return 2
        owner = self.people[seat]
        self.db.execute("UPDATE midway_card SET display=? WHERE owner=?", (display, owner))
        self.db.execute("UPDATE resident SET rev=rev+1 WHERE id=?", (owner,))
        return 1

    def _write_slips(self, offer):
        # Only the most recent completed exchange. No partner, time or ticket.
        # Write both views inside the same transaction as the inventories.
        cards = offer.kind in CARD_OFFERS
        base, width = (149, 6) if cards else (100, 7)
        give = offer.item + 1
        take = 0 if offer.kind in (GIVE, CARD_GIVE) else offer.kind - (CARD_SWAP if cards else SWAP) + 1
        self.db.executemany(
            "INSERT INTO last_exchange(owner,slip) VALUES(?,?) "
            "ON CONFLICT(owner) DO UPDATE SET slip=excluded.slip",
            [(self.people[offer.sender], base + give * width + take),
             (self.people[offer.receiver], base + take * width + give)],
        )

    def card_trade(self, sender, receiver, item, kind, *, settle=False):
        # Validate again on consent, not just at the proposal. A card kept
        # on display remains there even when the owner gives away a spare.
        a, b = bytearray(self.cards(sender)), bytearray(self.cards(receiver))
        if item >= 5 or a[item] <= int(a[5] == item + 1):
            return 2
        if b[item] >= 99:
            return 5
        if kind != CARD_GIVE:
            want = kind - CARD_SWAP
            if want == item or b[want] <= int(b[5] == want + 1):
                return 8
            if a[want] >= 99:
                return 5
            a[want] += 1
            b[want] -= 1
        if settle:
            a[item] -= 1
            b[item] += 1
            for seat, cards in ((sender, a), (receiver, b)):
                owner = self.people[seat]
                self.db.execute(
                    "INSERT INTO midway_card VALUES(?,?,?,?,?,?,?) "
                    "ON CONFLICT(owner) DO UPDATE SET wyrm=excluded.wyrm,paper=excluded.paper,"
                    "midway=excluded.midway,relevo=excluded.relevo,orbit=excluded.orbit",
                    (owner, *cards),
                )
                self.db.execute("UPDATE resident SET rev=rev+1 WHERE id=?", (owner,))
        return 0

    def royalty(self, group, zone, disc=None):
        # The household earns once per venue. Each new take still changes the
        # sleeve and revision, so an order for a previous take cannot play it.
        with self.db:
            for seat in group:
                if seat not in self.people:
                    continue
                owner = self.people[seat]
                if disc is not None:
                    self.db.execute(
                        "INSERT INTO pressing VALUES(?,?,?,?) ON CONFLICT(owner,venue) "
                        "DO UPDATE SET serial=excluded.serial, tracks=excluded.tracks",
                        (owner, zone, *disc),
                    )
                self.db.execute(
                    "UPDATE resident SET pennies=pennies+CASE WHEN stamps&:bit THEN 0 ELSE 2 END,"
                    " stamps=stamps|:bit, rev=rev+1 WHERE id=:owner AND (:cut OR (stamps&:bit)=0)",
                    {"owner": owner, "bit": 1 << zone, "cut": disc is not None},
                )

    def turntable(self, seat, op, venue, rev, target, pending):
        if pending and pending.kind != VISIT:
            return 3
        if pending and seat != pending.sender:
            return 7
        if target or venue > 6 or (op == LIFT_NEEDLE and venue):
            return 2
        if not self.db.in_transaction:
            self.db.execute("BEGIN IMMEDIATE")
        if rev != self.stats(seat)[0]:
            return 2
        owner = self.people[seat]
        if op == PLAY_SIDE:
            change = self.db.execute(
                "INSERT INTO needle SELECT owner,venue FROM pressing WHERE owner=? AND venue=? "
                "ON CONFLICT(owner) DO UPDATE SET venue=excluded.venue "
                "WHERE needle.venue<>excluded.venue",
                (owner, venue),
            )
        else:
            change = self.db.execute("DELETE FROM needle WHERE owner=?", (owner,))
        if not change.rowcount:
            return 2
        self.db.execute("UPDATE resident SET rev=rev+1 WHERE id=?", (owner,))
        return 1

    def pressings(self, club, seat, now):
        # A visitor gets no host payload during approach, pause or a stall.
        # Never route these bytes via the venue disc, WORN or another flat.
        visit = self.visit(seat)
        if visit and seat == visit.receiver:
            host = visit.sender
            if (
                now >= visit.expires
                or not self.in_room(club, seat, now)
                or not {host, seat} <= self.arrived
                or self.apart(seat, host)
                or now - club.last[host] >= 1.5
                or not in_flat(club.rows[host])
            ):
                return 0, BLANK * 2
            seat = host
        # 7 sleeve bits, 3 for the selected venue + 1, 16 serial bits.
        # Bit 30 distinguishes a valid empty shelf from an unavailable player.
        bits, tracks = 1 << 30, BLANK * 2
        for venue, serial, score, playing in self.db.execute(
            "SELECT p.venue,p.serial,p.tracks,p.venue=n.venue FROM pressing p "
            "LEFT JOIN needle n ON n.owner=p.owner WHERE p.owner=?",
            (self.people[seat],),
        ):
            bits |= 1 << venue
            if playing:
                bits |= ((venue + 1) << 7) | ((serial & 0xFFFF) << 10)
                tracks = score
        return bits, tracks

    @staticmethod
    def party(offer):
        return bool(offer and offer.kind in (INVITE, VISIT) and offer.item & PARTY)

    def members(self, visit):
        # A guest's copy points back to the owner. Never treat an unanswered
        # invitation as a member, even if it has the same sender.
        if not visit or visit.kind != VISIT:
            return frozenset()
        return frozenset(
            seat for seat, active in self.pending.items()
            if active.kind == VISIT and active.sender == visit.sender
            and active.ticket == visit.ticket
        )

    def in_room(self, club, seat, now):
        """Seats this viewer can see in an occupied, live private room."""
        visit = self.visit(seat)
        if not visit or club.open_house or now >= visit.expires:
            return frozenset()
        members = self.members(visit)
        if self.party(visit) and not members <= club.parlour:
            return frozenset()
        present = frozenset(
            n for n in members if n in self.arrived and n in self.people
            and now - club.last[n] < 1.5 and in_flat(club.rows[n])
        )
        if (seat not in present or visit.sender not in present or len(present) < 2
                or any(self.apart(a, b) for a, b in combinations(members, 2))):
            return frozenset()
        return present

    def _ticket(self):
        # A late Y/N must never act on the next invitation, or on the room
        # itself. One sequence for both, independent of the residents' wallets.
        self._next_ticket = self._next_ticket % 0xFFFFFFFF + 1
        return self._next_ticket

    def _invitation(self, host):
        return next((offer for offer in self.pending.values()
                     if offer.sender == host and offer.kind == INVITE
                     and self.party(offer)), None)

    def _refresh_party(self, host):
        # Only the prospective guest holds the additional INVITE. The host
        # and all accepted guests keep their stable room id and expiry.
        visit = self.visit(host)
        guests = [n for n, offer in self.pending.items()
                  if n != host and offer.sender == host and offer.kind == VISIT]
        item = PARTY | (1 + len(guests)) | (WAITING if self._invitation(host) else 0)
        for n in [host, *guests]:
            self.pending[n] = visit._replace(item=item, receiver=guests[0] if n == host else n)

    def decline_pending(self, host):
        invite = self._invitation(host)
        if invite:
            self.cancel(invite.receiver)

    def _leave_party(self, seat, offer):
        host = offer.sender
        # A size change invalidates an unanswered invitation. A guest leaving
        # must not end the evening for the other guests.
        removed = {seat}
        invite = self._invitation(host)
        if invite:
            removed.add(invite.receiver)
        members = self.members(self.visit(host))
        if seat == host or len(members - removed) < 2:
            removed.update(members)
            removed.add(host)
        for n in removed:
            self.pending.pop(n, None)
        self.harmony.difference_update(removed)
        self.arrived.difference_update(removed)
        if host not in removed:
            self._refresh_party(host)

    def _can_invite(self, club, host, target, now):
        if (club.open_house or host == target or target not in self.people
                or host in club.billiards.players or target in club.billiards.players
                or target in self.freight_paid or not self.near(club, host, target, now)):
            return False
        members = self.members(self.visit(host)) or {host}
        group = members | {target}
        return (
            len(group) <= 4 and group <= club.parlour and not self.arrived & group
            and all(club.rows[n][5] < FLAT for n in group)
            and not any(self.apart(a, b) for a, b in combinations(group, 2))
        )

    def _gather(self, club, host, target, now):
        existing = self.pending.get(host)
        if existing and (not self.party(existing) or existing.kind != VISIT
                         or existing.sender != host or existing.item & WAITING):
            return 3
        if target in self.pending or not self._can_invite(club, host, target, now):
            return 4
        count = len(self.members(existing)) + 1 if existing else 2
        invite = Offer(host, target, PARTY | count, self._ticket(), now + 20, INVITE)
        self.pending[target] = invite
        if existing:
            self._refresh_party(host)
        else:
            self.pending[host] = invite
        return 1

    def _admit(self, club, seat, invite, item, ticket, now):
        if (invite.kind != INVITE or seat != invite.receiver
                or invite.ticket != ticket or invite.item != item):
            return 2
        host = invite.sender
        visit = self.visit(host)
        if (now >= invite.expires or not self._can_invite(club, host, seat, now)
                or self._invitation(host) != invite):
            self.cancel(seat)
            return 4
        if visit:
            self.pending[seat] = visit._replace(receiver=seat)
            self._refresh_party(host)
        else:
            active = invite._replace(kind=VISIT, ticket=self._ticket(), expires=now + 1200)
            self.pending[host] = self.pending[seat] = active
        return 1

    def _update_party(self, club, seat, offer, now):
        host = offer.sender
        visit = self.visit(host)
        if visit and now >= visit.expires:
            self.cancel(host)
            return
        if offer.kind == VISIT:
            if club.rows[seat][5] == FLAT:
                self.arrived.add(seat)
            elif seat in self.arrived:
                self.cancel(seat)
                return
        invite = self._invitation(host)
        if invite and (now >= invite.expires
                       or not self._can_invite(club, host, invite.receiver, now)):
            self.cancel(invite.receiver)

    def cancel(self, seat):
        gift = self.pending.get(seat)
        if self.party(gift):
            self._leave_party(seat, gift)
            return
        self.pending.pop(seat, None)
        if gift:
            self.ringing.pop(gift.sender, None)
            self.pending.pop(
                gift.receiver if gift.sender == seat else gift.sender, None
            )
            self.harmony.difference_update((gift.sender, gift.receiver))
            self.arrived.difference_update((gift.sender, gift.receiver))

    @staticmethod
    def near(club, a, b, now):
        left, right = club.rows.get(a), club.rows.get(b)
        return (
            left
            and right
            and not club.house.apart(a, b)
            and left[5] == right[5]
            and left[5] < FLAT
            and not ((left[6] | right[6]) & 4)
            and max(now - club.last[a], now - club.last[b]) < 1.0
            and math.dist(left[1:4], right[1:4]) <= 4.0
        )

    @staticmethod
    def press_street(club, pair):
        # STREET also reports the Ink Local below ground and the elevated
        # station. Allow sloping pavements and Harukiya's lower landing (-2.8).
        # This is additional to near(), never a restriction on ordinary visits.
        return all(
            club.rows[n][5] == STREET and -4.0 <= club.rows[n][2] <= 4.0 for n in pair
        )

    def visit(self, seat):
        offer = self.pending.get(seat)
        return offer if offer and offer.kind == VISIT else None

    def score(self, seat):
        saved = self.db.execute(
            "SELECT score FROM music_roll WHERE owner=?", (self.people[seat],)
        ).fetchone()
        return saved[0] if saved else BLANK

    def plate(self, seat):
        row = self.db.execute(
            "SELECT design FROM enamel WHERE owner=?", (self.people.get(seat),)
        ).fetchone()
        return row[0] if row else 0

    def enamel(self, seat, row, op, item, rev, target, workshop, pending):
        # A withdrawal never depends on a current wallet, ticket or design.
        if item:
            return 2
        if not workshop:
            return 23
        if op == PIN and target == 0:
            return 1
        if not in_workshop(row):
            return 23
        if pending:
            return 3
        version, pennies, *_ = self.stats(seat)
        if rev != version or not 1 <= target <= 512:
            return 2
        current = self.plate(seat)
        if op == PIN:
            return 1 if target == current else 24
        if math.hypot(row[1] - 10.75, row[3] - 53.21) > 2.8 + POSE_EPS:
            return 23
        if current == target:
            return 5
        if pennies < 1:
            return 6
        owner = self.people[seat]
        # Guard the debit at the write too. A different process sharing this
        # database cannot sell the same revision twice.
        debit = self.db.execute(
            "UPDATE resident SET pennies=pennies-1,rev=rev+1 "
            "WHERE id=? AND rev=? AND pennies>=1",
            (owner, rev),
        )
        if debit.rowcount != 1:
            return 2
        self.db.execute(
            "INSERT INTO enamel VALUES(?,?) ON CONFLICT(owner) "
            "DO UPDATE SET design=excluded.design",
            (owner, target),
        )
        return 1

    def keepsake(self, owner):
        row = self.db.execute(
            "SELECT tune FROM keepsake WHERE owner=?", (owner,)
        ).fetchone()
        return row[0] if row else 0

    def catalogue(self, owner, page):
        count = self.db.execute(
            "SELECT COUNT(*) " + CATALOGUE, {"me": owner}
        ).fetchone()[0]
        pages = max(1, (count + 1) // 2)
        if page >= pages:
            page = 0
        samples = self.db.execute(
            "SELECT listing, tune "
            + CATALOGUE
            + " ORDER BY listing LIMIT 2 OFFSET :skip",
            {"me": owner, "skip": page * 2},
        ).fetchall()
        return pages, page, samples

    def song_card(self, seat, booth, page):
        owner = self.people[seat]
        last = self.keepsake(owner)
        if booth == 3:
            # Private 4B display, never a feed or a change to the punched roll.
            return 3, SONG_CARD.pack(0, 0, last, 0, 0, 0, 0, 0)
        own = self.db.execute(
            "SELECT listing,tune FROM songpost WHERE seller=?", (owner,)
        ).fetchone()
        pages, page, offers = self.catalogue(owner, page)
        pairs = offers + [(0, 0)] * (2 - len(offers))
        return booth | (pages << 8), SONG_CARD.pack(
            *(own or (0, 0)), last, page, *pairs[0], *pairs[1]
        )

    def song_trade(self, seat, op, item, rev, target, booth, page, pending):
        if item:
            return 2
        if (
            not booth
            or (op == CONSIGN and booth != 1)
            or (op == COLLECT and booth != 2)
        ):
            return 25
        if pending:
            return 3
        # Start the write transaction before the recheck, including if another
        # process opens the same club. House.command commits all changes together.
        if not self.db.in_transaction:
            self.db.execute("BEGIN IMMEDIATE")
        owner = self.people[seat]
        version, pennies, *_ = self.stats(seat)
        if rev != version:
            return 2
        if op == CONSIGN:
            if (
                target >= 1 << 24
                or sum(bool((target >> shift) & 7) for shift in range(0, 24, 3)) < 2
            ):
                return 26
            if self.db.execute(
                "SELECT 1 FROM songpost WHERE seller=?", (owner,)
            ).fetchone():
                return 27
            # Never reuse an old withdrawal ticket or overflow the wire/page index.
            if (
                self.db.execute(
                    "SELECT 1 FROM sqlite_sequence WHERE name='songpost' AND seq>=4294967295"
                ).fetchone()
                or self.db.execute("SELECT COUNT(*) FROM songpost").fetchone()[0]
                >= 2 * 65536
            ):
                return 28
            self.db.execute(
                "INSERT INTO songpost(seller,tune) VALUES(?,?)", (owner, target)
            )
        elif op == WITHDRAW:
            if (
                self.db.execute(
                    "DELETE FROM songpost WHERE listing=? AND seller=?", (target, owner)
                ).rowcount
                != 1
            ):
                return 28
        else:
            # Use the same visibility and pagination as the postcard. A stale
            # click can't silently substitute the next item on the shelf.
            _, _, samples = self.catalogue(owner, page)
            tune = dict(samples).get(target)
            if not tune:
                return 28
            if self.keepsake(owner) == tune:
                return 29
            if not pennies:
                return 6
            # Leave 14 cents for any venue royalties still to come.
            credit = self.db.execute(
                "UPDATE resident SET pennies=pennies+1,rev=rev+1 "
                "WHERE id=(SELECT seller FROM songpost WHERE listing=?) AND pennies<240",
                (target,),
            )
            if credit.rowcount != 1:
                return 14
            self.db.execute("DELETE FROM songpost WHERE listing=?", (target,))
            self.db.execute(
                "INSERT INTO keepsake VALUES(?,?) ON CONFLICT(owner) "
                "DO UPDATE SET tune=excluded.tune",
                (owner, tune),
            )
        self.db.execute(
            "UPDATE resident SET pennies=pennies-?,rev=rev+1 WHERE id=?",
            (int(op == COLLECT), owner),
        )
        return 1

    def sharing(self, club, visit, now, seat=None):
        # A paused or out-of-bounds pair follows the same privacy rules
        # as a parlour. Keep consent so a live visit can resume.
        viewer = visit.receiver if seat is None else seat
        return visit.kind == VISIT and self.visit(viewer) == visit and bool(
            self.in_room(club, viewer, now)
        )

    def arrange(self, seat, row, item, rev, stop, pending):
        if item >= len(FITTINGS) or stop > 14 or not in_flat(row):
            return 2
        if pending and (pending.kind != VISIT or pending.sender != seat):
            return 7
        x, z = FITTINGS[item]
        if math.hypot(row[1] - x, row[3] - z) > 4.0 + POSE_EPS:
            return 2
        # Compare and spend the revision in the same transaction as the
        # placement. Replaying a release after reconnect cannot move it again.
        owner = self.people[seat]
        changed = self.db.execute(
            "UPDATE resident SET rev=rev+1 WHERE id=? AND rev=? AND (placed & ?) != 0",
            (owner, rev, 1 << item),
        )
        if not changed.rowcount:
            return 2
        self.db.execute(
            "INSERT INTO household_layout(owner,item,stop) VALUES(?,?,?) "
            "ON CONFLICT(owner,item) DO UPDATE SET stop=excluded.stop",
            (owner, item, stop),
        )
        return 1

    def layout_card(self, club, seat, now):
        # HIDDEN (255) can read its own positions without publishing a pose.
        # Only live visits inside the flat share the host's layout.
        row = club.rows.get(seat)
        if seat not in self.people or not row or (row[5] != 255 and not in_flat(row)):
            return DEFAULT_LAYOUT.to_bytes(4, "little")
        visit = self.visit(seat)
        if visit and visit.receiver == seat:
            host = visit.sender
            if (
                now < visit.expires
                and (self.party(visit) or self.visit(host) == visit)
                and host in self.people
                and not self.apart(seat, host)
                and in_flat(row)
                and in_flat(club.rows[host])
                and self.sharing(club, visit, now)
            ):
                seat = host
        # The household remembers a packed piece's rail, but neither that
        # position nor the previous owner's setting accompanies a trade.
        card = DEFAULT_LAYOUT
        for item, stop in self.db.execute(
            "SELECT item,stop FROM household_layout JOIN resident ON owner=id "
            "WHERE owner=? AND (placed & (1 << item)) != 0",
            (self.people[seat],),
        ):
            card += (stop - 7) << (4 * item)
        return card.to_bytes(4, "little")

    def room_music(self, club, seat, now, flowers=False):
        # Private return channel only. The second roll needs two live consents.
        visit = self.visit(seat)
        flags = 4
        owner = seat
        if visit and self.sharing(club, visit, now, seat):
            owner = visit.sender
            if not self.party(visit):
                flags |= int(owner in self.harmony) | (
                    int(visit.receiver in self.harmony) << 1
                )
        # Keep the three consent bits independent of the displayed plate.
        # Until both residents arrive the caller sees only their own room.
        plate = self.plate(owner) << 3
        if flowers:
            plate |= self.flower_order(owner)[0] << 13
        if not self.stats(owner)[3] & MECHANISM:
            return 4 | plate, BLANK * 2
        return flags | plate, self.score(owner) + (
            self.score(visit.receiver) if flags == 7 else BLANK
        )

    def flower_order(self, seat):
        row = self.db.execute(
            "SELECT bouquet,requested,paid FROM florist WHERE owner=?", (self.people[seat],)
        ).fetchone()
        if not row:
            return 0, 0, 0
        saved, order, paid = row
        wait = max(0, min(300, math.ceil(paid + 300 - time.time()))) if paid is not None else 0
        return saved, order, wait

    def wrap_flowers(self, seat, bouquet, wishes):
        with self.db:
            if not self.db.in_transaction:
                self.db.execute("BEGIN IMMEDIATE")
            owner = self.people[seat]
            _, order, wait = self.flower_order(seat)
            match = bouquet == wishes[order]
            paid = match and not wait and self.stats(seat)[1] < 240
            if match:
                order = (order + 1) % len(wishes)
            self.db.execute(
                "INSERT INTO florist VALUES(?,?,?,?) ON CONFLICT(owner) DO UPDATE SET "
                "bouquet=excluded.bouquet, requested=excluded.requested, "
                "paid=COALESCE(excluded.paid,florist.paid)",
                (owner, bouquet, order, time.time() if paid else None),
            )
            self.db.execute(
                "UPDATE resident SET rev=rev+1,pennies=pennies+? WHERE id=?",
                (int(paid), owner),
            )
            return paid

    def bath_status(self, seat):
        row = self.db.execute(
            "SELECT shifts,paid FROM bath_shift WHERE owner=?", (self.people[seat],)
        ).fetchone()
        if row is None:
            return 0, 0
        count, paid = row
        return count, min(300, max(0, math.ceil(paid + 300 - time.time()))) if paid is not None else 0

    def finish_bath(self, team):
        # Settle the whole performance once, with independent purse limits.
        earned = set()
        with self.db:
            if not self.db.in_transaction:
                self.db.execute("BEGIN IMMEDIATE")
            for seat in team:
                owner = self.people[seat]
                count, wait = self.bath_status(seat)
                paid = not wait and self.stats(seat)[1] < 240
                self.db.execute(
                    "INSERT INTO bath_shift VALUES(?,?,?) ON CONFLICT(owner) DO UPDATE SET "
                    "shifts=excluded.shifts, paid=COALESCE(excluded.paid,bath_shift.paid)",
                    (owner, (count + 1) % 1000000002, time.time() if paid else None),
                )
                if paid:
                    earned.add(seat)
                    self.db.execute(
                        "UPDATE resident SET pennies=pennies+1,rev=rev+1 WHERE id=?", (owner,)
                    )
        return earned

    def tower_wait(self, seat):
        last = self.db.execute(
            "SELECT paid FROM tower_shift WHERE owner=?", (self.people[seat],)
        ).fetchone()
        if not last:
            return 0
        return min(300, max(0, math.ceil(last[0] + 300 - time.time())))

    def tower_pay(self, seat):
        # Keep room in the purse for royalties. An unpaid take can still air.
        with self.db:
            if not self.db.in_transaction:
                self.db.execute("BEGIN IMMEDIATE")
            if self.tower_wait(seat) or self.stats(seat)[1] >= 240:
                return False
            owner = self.people[seat]
            self.db.execute(
                "INSERT OR REPLACE INTO tower_shift VALUES(?,?)", (owner, time.time())
            )
            self.db.execute(
                "UPDATE resident SET pennies=pennies+1,rev=rev+1 WHERE id=?", (owner,)
            )
            return True

    def bell_open(self, pair):
        for n in pair:
            paid = self.db.execute(
                "SELECT paid FROM bell_shift WHERE owner=?", (self.people[n],)
            ).fetchone()
            if paid and time.time() < paid[0] + 300:
                return 18
            if self.stats(n)[1] > 239:
                return 14
        return 0

    @staticmethod
    def part(job, seat):
        mask = CHANGES[(job.ticket + job.item) % len(CHANGES)]
        return mask if seat == job.sender else mask ^ 255

    def listen(self, club, job, now):
        # Eight 250 ms steps. Both live parts must hold for one whole loop.
        pair = job.sender, job.receiver
        if any(
            club.rows[n][7] != self.part(job, n) or club.rows[n][6] >> 4 for n in pair
        ):
            self.ringing.pop(job.sender, None)
            return 0
        start = self.ringing.setdefault(job.sender, now)
        if now - start < 2:
            return 0
        if not job.item:
            self.ringing.pop(job.sender, None)
            self.pending[job.sender] = self.pending[job.receiver] = job._replace(item=1)
            return 0
        error = self.bell_open(pair)
        if error:
            self.cancel(job.sender)
            return error
        stamp = time.time()
        with self.db:
            for n in pair:
                identity = self.people[n]
                self.db.execute(
                    "INSERT INTO bell_shift VALUES(?,1,?) ON CONFLICT(owner) "
                    "DO UPDATE SET shifts=shifts+1,paid=excluded.paid",
                    (identity, stamp),
                )
                self.db.execute(
                    "UPDATE resident SET pennies=pennies+2,rev=rev+1 WHERE id=?",
                    (identity,),
                )
        self.wages.update(pair)
        self.cancel(job.sender)
        return 0

    def check_freight(self, club, now):
        # Inspect the new pose with the *previous* heartbeat. A stalled
        # connection cannot revive a lapsed ticket by sending a late move.
        for seat, job in list(self.pending.items()):
            if seat != job.sender or not job.freight:
                continue
            pair = job.sender, job.receiver
            invalid = (
                now >= job.expires
                or self.apart(*pair)
                or any(
                    not club.rows.get(n)
                    or now - club.last.get(n, -math.inf) >= FREIGHT_GRACE
                    or club.rows[n][6] & 4
                    or club.rows[n][5] not in (CONSERVATORY, LUGGAGE, STREET)
                    for n in pair
                )
            )
            if not invalid and job.kind == FREIGHT:
                hall = LUGGAGE if job.freight.porter == seat else CONSERVATORY
                left, right = (club.rows[n] for n in pair)
                invalid = (
                    left[5] != hall or right[5] != hall
                    or math.dist(left[1:4], right[1:4]) > 4.0
                )
            if invalid:
                self.cancel(seat)

    @staticmethod
    def at_work(club, job, now):
        return job.kind == DISPATCH and all(
            now - club.last[n] < FREIGHT_LIVE
            and club.rows[n][5] == (LUGGAGE if n == job.freight.porter else CONSERVATORY)
            for n in (job.sender, job.receiver)
        )

    def freight_open(self, pair, stamp):
        for n in pair:
            paid = self.db.execute(
                "SELECT paid FROM freight_shift WHERE owner=?", (self.people[n],)
            ).fetchone()
            if paid and stamp < paid[0] + 300:
                return 21
            if self.stats(n)[1] > 239:
                return 14
        return 0

    @staticmethod
    def reaches_counter(row, counter):
        x, y, z, yaw = row[1:5]
        distances = [math.dist((x, z), bench) for bench in BENCHES]
        if abs(y + 127) > 0.6 or distances[counter] > 2.5:
            return False
        nearest = distances.index(min(distances))
        if nearest == counter:
            return True

        # The western counters are only 2.47 m apart. A player between them
        # can deliberately face the farther one, as in ward_calls.gd.
        def facing(i):
            bx, bz = BENCHES[i]
            return ((x - bx) * math.sin(yaw) + (z - bz) * math.cos(yaw)) / distances[i]

        return distances[nearest] > 0.25 and facing(counter) > max(
            0.43, facing(nearest)
        )

    def dispatch(self, club, seat, job, op, counter, target, now):
        if target != job.ticket:
            return 2
        pair = job.sender, job.receiver
        bill = job.freight
        if (
            job.kind == FREIGHT
            and op == ACCEPT
            and seat == job.receiver
            and now - club.last[job.sender] < FREIGHT_LIVE
            and not counter
        ):
            error = self.freight_open(pair, time.time())
            if error:
                self.cancel(seat)
                return error
            self.pending[job.sender] = self.pending[seat] = job._replace(
                kind=DISPATCH, ticket=bill.tickets[1], expires=now + 180
            )
            return 1
        if (
            op != DISPATCH
            or not self.at_work(club, job, now)
            or (seat == bill.porter) != bool(job.item % 2)
            or counter != bill.orders[job.item // 2]
        ):
            return 22
        if not self.reaches_counter(club.rows[seat], counter):
            return 22
        if job.item < 5:
            self.pending[job.sender] = self.pending[job.receiver] = job._replace(
                item=job.item + 1, ticket=bill.tickets[job.item + 2]
            )
            return 1
        # Both persistent receipts and both wallets share command's transaction.
        # Keep the final ticket live until it commits, including on write failure.
        stamp = time.time()
        error = self.freight_open(pair, stamp)
        if error:
            self.cancel(seat)
            return error
        for n in pair:
            identity = self.people[n]
            self.db.execute(
                "INSERT INTO freight_shift VALUES(?,1,?) ON CONFLICT(owner) "
                "DO UPDATE SET shifts=shifts+1,paid=excluded.paid",
                (identity, stamp),
            )
            self.db.execute(
                "UPDATE resident SET pennies=pennies+2,stamps=stamps|?,rev=rev+1 WHERE id=?",
                (FREIGHT_STAMP, identity),
            )
        return 1

    def command(
        self,
        club,
        seat,
        raw,
        now,
        in_room=False,
        workshop=False,
        booth=0,
        page=0,
        pressings=None,
        *,
        layout=False,
    ):
        op, i, rev, target = ACTION.unpack(raw)
        if seat not in self.people:
            empty = HOME.pack(0, 0, 0, 0, 0, 2 if op else 0, 0, 0, 0, 0)
            return empty + bytes(DETAIL.size)
        gift = self.pending.get(seat)
        zone = club.rows[seat][5]
        if self.party(gift):
            self._update_party(club, seat, gift, now)
            gift = self.pending.get(seat)
        elif gift:
            if gift.kind == VISIT:
                if zone == FLAT:
                    self.arrived.add(seat)
                elif seat in self.arrived:
                    self.cancel(seat)
            elif (
                not gift.freight
                and gift.kind != PRESS
                and (
                    not self.near(club, gift.sender, gift.receiver, now)
                    # Validate both ends of a pitch on each update, including ACCEPT.
                    or (
                        gift.kind == PITCH
                        and not self.press_street(club, (gift.sender, gift.receiver))
                    )
                    or (gift.kind in CARD_OFFERS
                        and not self.card_pair(club, gift.sender, gift.receiver))
                    or (gift.kind in (BELLS, RING) and zone != 0)
                )
            ):
                self.cancel(seat)
            if now >= gift.expires:
                self.cancel(seat)
        result = 0
        # Exact private read-only probe. No new bytes on older connections.
        if not club.open_house and raw == ACTION.pack(0, 0x59, 0, 0):
            slip = self.db.execute("SELECT slip FROM last_exchange WHERE owner=?",
                                   (self.people[seat],)).fetchone()
            result = slip[0] if slip else 100
        if op and op != FILE_REPORT and gift and gift.kind == RING:
            self.ringing.pop(gift.sender, None)
        if not op and gift and gift.kind == RING and seat in self.pending:
            result = self.listen(club, gift, now)
        if op:
            with self.db:
                # Lock before checking revisions and both stocks, including
                # when another server process shares this home database.
                settling = op == ACCEPT and gift and (
                    gift.kind in CARD_OFFERS or gift.kind == GIVE or SWAP <= gift.kind < INVITE
                )
                if op in CARD_OFFERS or op in (CARD_SHOW, GIVE) or SWAP <= op < INVITE or settling:
                    if not self.db.in_transaction:
                        self.db.execute("BEGIN IMMEDIATE")
                if op == FILE_REPORT:
                    result = self.file_report(club, seat, i, rev, target, now)
                elif op == CANCEL:
                    # Allow withdrawal even with the turntable open.
                    result = self.apply(club, seat, op, i, rev, target, now, in_room)
                elif op in PRESSING_OPS or (pressings is not None and op != BLOCK):
                    result = (
                        self.turntable(seat, op, i, rev, target, gift)
                        if pressings and op in PRESSING_OPS
                        else 2
                    )
                elif op == ARRANGE:
                    result = (
                        self.arrange(seat, club.rows[seat], i, rev, target, gift)
                        if layout and in_room
                        else 2
                    )
                elif op in SONGPOST_OPS:
                    result = self.song_trade(
                        seat, op, i, rev, target, booth, page, gift
                    )
                elif op in (ENAMEL, PIN):
                    result = self.enamel(
                        seat, club.rows[seat], op, i, rev, target, workshop, gift
                    )
                else:
                    result = self.apply(club, seat, op, i, rev, target, now, in_room)
                if result == 1 and settling:
                    self._write_slips(gift)
            # Posting is separate consent, never inherited by a replacement.
            if result == 1 and op in (ENAMEL, PIN):
                if op == PIN and target:
                    club.pins[seat] = target
                else:
                    club.pins.pop(seat, None)
            # Publish to both screens only after both account writes commit.
            if result == 1 and settling:
                self.cancel(seat)
            if result == 1 and op == DISPATCH and gift and gift.item == 5:
                self.freight_paid.update((gift.sender, gift.receiver))
                self.cancel(seat)
            if (
                result == 1
                and op == PRINT
                and gift
                and gift.kind == PRESS
                and zone == STREET
            ):
                for n in (gift.sender, gift.receiver):
                    self.copies[self.people[n]] = gift.item
                    self.archives[n] |= 1 << ISSUES.index(gift.item)
                    self.paid.add(n)
                self.cancel(seat)
        gift = self.pending.get(seat)
        if not gift:
            if seat in self.freight_paid:
                paid = 3
                self.freight_paid.remove(seat)
            elif seat in self.wages:
                paid = 2
                self.wages.remove(seat)
            else:
                paid = int(seat in self.paid)
                self.paid.discard(seat)
            return HOME.pack(
                *self.stats(seat), result, 0, 0, 0, self.latest_block(seat)
            ) + DETAIL.pack(
                0, 0, self.copies[self.people[seat]] | (self.archives[seat] << 4), paid
            )
        outgoing = seat == gift.sender
        peer = gift.receiver if outgoing else gift.sender
        shared = self.sharing(club, gift, now, seat)
        placed, stamps = self.stats(gift.sender)[3:] if shared else (0, 0)
        if gift.freight:
            shared = self.at_work(club, gift, now)
            placed = gift.freight.orders[gift.item // 2]
            stamps = int(gift.freight.porter == gift.sender)
        elif gift.kind == RING:
            placed = self.part(gift, seat)
            start = self.ringing.get(gift.sender)
            if start is not None:
                stamps = min(8, 1 + int((now - start) * 4))
        return HOME.pack(
            *self.stats(seat),
            result,
            1 if outgoing else 2,
            gift.item,
            peer,
            gift.ticket,
        ) + DETAIL.pack(gift.kind, shared, placed, stamps)

    def available(self, pair, stamp):
        for n in pair:
            paid = self.db.execute(
                "SELECT paid FROM edition WHERE owner=?", (self.people[n],)
            ).fetchone()
            if paid and stamp < paid[0] + 300:
                return 13
            # Leave room in the one-byte purse for every outstanding venue royalty.
            if self.stats(n)[1] > 239:
                return 14
        return 0

    def report(self, club, seat, gift, op, now):
        pair = (gift.sender, gift.receiver)
        zone, flags = club.rows[seat][5:7]
        if flags & 4:
            return 15
        # Low two bits select the arcade report, high two the bar review.
        shift = 0 if seat == gift.sender else 2
        if op != PRINT and zone == (ARCADE if not shift else BAR):
            if gift.item & (3 << shift):
                return 16
            story = gift.item | ((1 if op == PRESS else 2) << shift)
            self.pending[gift.sender] = self.pending[gift.receiver] = gift._replace(
                item=story
            )
            return 1
        if zone != STREET or op != PRINT or not (gift.item & 3 and gift.item >> 2):
            return 15
        if not self.near(club, *pair, now):
            return 4
        if not self.press_street(club, pair):
            return 15
        stamp = time.time()
        error = self.available(pair, stamp)
        if error:
            return error
        for n in pair:
            identity = self.people[n]
            self.db.execute(
                "INSERT OR IGNORE INTO back_issue VALUES(?,?)", (identity, gift.item)
            )
            self.db.execute(
                "INSERT OR REPLACE INTO edition VALUES(?,?,?)",
                (identity, gift.item, stamp),
            )
            self.db.execute(
                "UPDATE resident SET rev=rev+1,pennies=pennies+2 WHERE id=?",
                (identity,),
            )
        return 1

    def apply(self, club, seat, op, i, rev, target, now, in_room=False):
        if op in (BLOCK, RESTORE):
            return self.separate(club, seat, op, target)
        gift = self.pending.get(seat)
        # A royalty changes the balance but cannot revoke the right to leave.
        # The exact ticket protects a newer offer from a delayed withdrawal.
        if op == CANCEL:
            if not gift or target != gift.ticket:
                return 2
            self.cancel(seat)
            return 1
        version, coins, owned, placed, _ = self.stats(seat)
        if rev != version:
            return 2
        if op == GATHER:
            return self._gather(club, seat, target, now) if i < 6 else 2
        if self.party(gift):
            if op == ACCEPT:
                return self._admit(club, seat, gift, i, target, now)
            if op == HARMONY:
                return 2
            if op == BUY and gift.kind == VISIT and gift.sender != seat:
                return 7
        if gift and gift.freight:
            return self.dispatch(club, seat, gift, op, i, target, now)
        if op == DISPATCH:
            return 22
        if gift and gift.kind == PRESS:
            if target != gift.ticket:
                return 2
            if op in (PRESS, ALTERNATE, PRINT):
                return self.report(club, seat, gift, op, now)
            return 3
        if op == HARMONY:
            if (
                not gift
                or gift.kind != VISIT
                or target != gift.ticket
                or i > 1
                or not {gift.sender, gift.receiver} <= self.arrived
                or (i and not self.sharing(club, gift, now))
            ):
                return 2
            if i:
                if not all(
                    self.stats(n)[3] & MECHANISM for n in (gift.sender, gift.receiver)
                ):
                    return 17
                self.harmony.add(seat)
            else:
                self.harmony.discard(seat)
            self.db.execute(
                "UPDATE resident SET rev=rev+1 WHERE id=?", (self.people[seat],)
            )
            return 1
        if op == CARD_SHOW:
            return self.display_card(club, seat, i, target, in_room, gift)
        if op == PUNCH:
            if not in_room or i >= 16 or target > 63 or not placed & MECHANISM:
                return 2
            if gift and (gift.kind != VISIT or gift.sender != seat):
                return 7
            score = bytearray(self.score(seat))
            score[i] = target
            self.db.execute(
                "INSERT OR REPLACE INTO music_roll VALUES(?,?)",
                (self.people[seat], score),
            )
            self.db.execute(
                "UPDATE resident SET rev=rev+1 WHERE id=?", (self.people[seat],)
            )
            return 1
        if i >= 6:
            return 2
        if op in (PLACE, PACK):
            if club.rows[seat][5] not in (255, FLAT):
                return 2
            if gift and gift.kind == VISIT and gift.receiver == seat:
                return 7
        bit = 1 << i
        identity = self.people[seat]
        if (
            op == ACCEPT
            and gift
            and gift.receiver == seat
            and gift.item == i
            and gift.ticket == target
            and gift.kind not in (VISIT, RING)
        ):
            sender = gift.sender
            if gift.kind in CARD_OFFERS:
                error = self.card_trade(sender, seat, i, gift.kind, settle=True)
                if error:
                    self.cancel(seat)
                    return error
                return 1
            if gift.kind == BELLS:
                job = gift._replace(kind=RING, expires=now + 180)
                self.pending[sender] = self.pending[seat] = job
                return 1
            if gift.kind == PITCH:
                # A royalty can fill either purse while the invitation is open.
                error = self.available((sender, seat), time.time())
                if error:
                    self.cancel(seat)
                    return error
                job = gift._replace(kind=PRESS, expires=now + 600)
                self.pending[sender] = self.pending[seat] = job
                return 1
            if gift.kind == INVITE:
                active = gift._replace(kind=VISIT, expires=now + 1200)
                self.pending[sender] = self.pending[seat] = active
                return 1
            _, _, stock, installed, _ = self.stats(sender)
            if owned & bit or not stock & bit or installed & bit:
                return 2
            payment = 0 if gift.kind == GIVE else 1 << (gift.kind - SWAP)
            if payment and (not owned & payment or payment & (placed | stock)):
                return 8
            # Both changes commit in the command's single SQLite transaction.
            self.db.execute(
                "UPDATE resident SET owned=owned-?+?,rev=rev+1 WHERE id=?",
                (bit, payment, self.people[sender]),
            )
            self.db.execute(
                "UPDATE resident SET owned=owned+?-?,rev=rev+1 WHERE id=?",
                (bit, payment, identity),
            )
            return 1
        elif gift and (gift.kind != VISIT or op not in (BUY, PLACE, PACK)):
            return 3
        elif op in (GIVE, PITCH, BELLS, FREIGHT) or SWAP <= op <= INVITE or op in CARD_OFFERS:
            if (
                seat == target
                or target not in self.people
                or target in self.pending
                or target in self.freight_paid
                or not self.near(club, seat, target, now)
            ):
                return 20 if op == FREIGHT else 4
            bill = None
            if op in CARD_OFFERS:
                if not self.card_pair(club, seat, target):
                    return 4
                error = self.card_trade(seat, target, i, op)
                if error:
                    return error
            elif op == FREIGHT:
                hall = club.rows[seat][5]
                if hall not in (CONSERVATORY, LUGGAGE):
                    return 20
                error = self.freight_open((seat, target), time.time())
                if error:
                    return error
                rng = secrets.SystemRandom()
                bill = Waybill(
                    seat if hall == LUGGAGE else target,
                    tuple(rng.sample(range(3), 3)),
                    tuple(rng.sample(range(1, 2**32), 7)),
                )
                i = 0
            elif op == BELLS:
                if club.rows[seat][5] != 0:
                    return 19
                error = self.bell_open((seat, target))
                if error:
                    return error
                i = 0
            elif op == PITCH:
                if not self.press_street(club, (seat, target)):
                    return 15
                error = self.available((seat, target), time.time())
                if error:
                    return error
                i = 0
            elif op != INVITE:
                if not owned & bit or placed & bit:
                    return 2
                _, _, stock, installed, _ = self.stats(target)
                if stock & bit:
                    return 5
                if op != GIVE:
                    payment = 1 << (op - SWAP)
                    if owned & payment or not stock & payment or installed & payment:
                        return 8
            self.pending[seat] = self.pending[target] = Offer(
                seat,
                target,
                i,
                bill.tickets[0] if bill else secrets.randbelow(2**32 - 1) + 1,
                now + 20,
                op,
                bill,
            )
        elif op == BUY and not owned & bit:
            if coins < 2:
                return 6
            self.db.execute(
                "UPDATE resident SET pennies=pennies-2,owned=owned|? WHERE id=?",
                (bit, identity),
            )
        elif op == PLACE and owned & bit and not placed & bit:
            self.db.execute(
                "UPDATE resident SET placed=placed|? WHERE id=?", (bit, identity)
            )
        elif op == PACK and placed & bit:
            if bit == MECHANISM and gift:
                self.harmony.difference_update((gift.sender, gift.receiver))
            self.db.execute(
                "UPDATE resident SET placed=placed-? WHERE id=?", (bit, identity)
            )
        else:
            return 2
        self.db.execute("UPDATE resident SET rev=rev+1 WHERE id=?", (identity,))
        return 1
