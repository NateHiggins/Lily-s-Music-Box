"""Orison music server, private unless --open-house is selected. Python 3.10+, standard library only."""

from collections import Counter
from itertools import combinations
import argparse
import hmac
import ipaddress
import math
import os
from pathlib import Path
import secrets
import socket
import socketserver
import struct
import threading
import time
from time import monotonic as network_clock

import club_desk
import club_open
import club_sets
import club_voice
import club_wyrm
import club_paper
import club_midway
import club_relevo
import club_orbit
import club_memory
import club_post
import club_lift
import club_calendar
import club_traffic
import club_avenue
import club_dreams
import club_walk
from club_pool import BAR, Table, CUE, EMPTY, IDLE
from club_house import (
    ACTION,
    ARRANGE,
    CARD_OFFERS,
    GATHER,
    NONE,
    CANCEL,
    RESTORE,
    House,
    FLAT,
    STREET,
    ARCADE,
    POSE_EPS,
    in_workshop,
    in_flat,
    PRESSING_OPS,
    songpost_at,
    SONGPOST_OPS,
    ENAMEL,
    PIN,
    BLOCK,
    FILE_REPORT,
    GIVE,
    HARMONY,
    SWAP,
    INVITE,
    PITCH,
    BELLS,
    FREIGHT,
    CONSERVATORY,
    LUGGAGE,
    BENCHES,
)

DIRECT = {*CARD_OFFERS, GATHER, GIVE, PITCH, BELLS, FREIGHT, *range(SWAP, INVITE + 1)}

PORT = 29442
ORBIT_QUERY = ACTION.pack(0, 0x4F, 0, 0)
LIVE_QUERY = ACTION.pack(0, 0x50, 0, 0)
ROAD_QUERY = ACTION.pack(0, 0x51, 0, 0)
AVENUE_QUERY = ACTION.pack(0, 0x52, 0, 0)
CARD_QUERY = ACTION.pack(0, 0x53, 0, 0)
MEMORY_QUERY = ACTION.pack(0, 0x54, 0, 0)
PARLOUR_QUERY = ACTION.pack(0, 0x55, 0, 0)
POST_QUERY = ACTION.pack(0, 0x56, 0, 0)
LIFT_QUERY = ACTION.pack(0, 0x57, 0, 0)
CALL_QUERY = ACTION.pack(0, 0x58, 0, 0)
ROW = struct.Struct("<IffffBBB5B")
# After the local record: radio slot, serial, origin, audience, leading
# venue, number of requests for it and the frozen on-air arrangement.
HEADER = struct.Struct("<IBBBBIdd32sIIBBBB32s")
# After billiards, before any nearby poses. Song indices follow Calendar.ORDER.
TICKET = struct.Struct("<BBHI")  # action, song, reserved, generation
SHOW = struct.Struct("<IBBBBd")  # generation, song, phase, enrolled, count, downbeat
OBSERVE = bytes(TICKET.size)
NO_SHOW = bytes(SHOW.size)
OBSERVING, JOIN, ACTIVE, READY, LEAVE = range(5)
BOARDING, STAGING, PLAYING = range(1, 4)
# Subtracting a long-running host clock can put a decimal cutoff a few ns late.
CLOCK_EPS = 1e-8
MATINEE = 1 << 31  # Generation namespace only. No additional ticket bytes.
# Calendar.ORDER, January through December, in seconds of recorded music.
SONG_LENGTHS = (
    30.8,
    30.8,
    28.4,
    30.8,
    30.8,
    30.8,
    30.8,
    30.8,
    30.8,
    30.8,
    29.4,
    182.13733333333334,
)
SLOT = 32
TUNED = 1 << 31
REQUEST = 1 << 30
ROOM = 1 << 29
# A no-op with the 4B marker requests the six furniture stops. Keep the
# legacy room, private turntable, voice and Open House frame sizes intact.
FITTING_QUERY = ACTION.pack(0, 0x4B, 0, 0)
BOWER = 1 << 28  # Exact opt-in dial, never combined with a radio request.
# StreetBoundaries is the front door frame, independent of Harukiya's
# offset. Each pitch links a Bower bell with its answering pipe.
KEYS = tuple(((112, -0.02, 38 + i * 2), (88.4, -0.02, 35 + i * 3)) for i in range(5))
TEND = 1 << 27
WORKSHOP = 1 << 26
SONGPOST = 1 << 25  # Exact prefix + uint16 page. ROOM | SONGPOST reads only 4B.
SHELL = 1 << 24  # Listen at North Court. Only the low bit requests a performance.
SHELL_CARD = struct.Struct("<Id20x")
SHELL_THEME = 2765103
STUDIO = 1 << 23  # Prefix + low 21 slot bits + 0 monitor, 1 cue or 2 cancel.
STUDIO_SLOT = (1 << 21) - 1
PRESSINGS = 1 << 22  # ROOM | PRESSINGS reads a private 4B record collection.
TOWER = 1 << 21  # Exact dial, never a bit test inside a studio or WORN slot.
FLORIST = 1 << 20  # A separate exact dial. ROOM | FLORIST opts into 4B flowers.
BATHS = 1 << 19  # Exact opt-in. Do not interpret a station or record slot as a bath.
TURN = 36
CUT = 35
ECHO = 34  # Notes 0..3, then an explicit SEND on 4.
JINGLE = 254  # WORN source for listeners who advertise TUNED | ROOM.
PINNED = 1 << 10
RAIL = struct.Struct("<II")  # Session seat and design, never an account key.
LIMIT = 16
HIDDEN = 255
SILENCE = bytes(32)
# Client and server must agree on the Casting Room indices.
MAX_LOOK = (45, 8, 7, 6, 6)


def proof(code, challenge, role):
    protocol = club_open.CODE.encode() if code == club_open.CODE else b"club25"
    return hmac.digest(code.encode(), challenge + protocol + role, "sha256")


def read_exact(sock, size, deadline=None):
    buf = bytearray()
    while len(buf) < size:
        if deadline is not None:
            # Network budgets measure elapsed time even during accelerated world tests.
            remaining = deadline - network_clock()
            if remaining <= 0:
                raise TimeoutError("incomplete club packet")
            sock.settimeout(remaining)
        part = sock.recv(size - len(buf))
        if not part:
            raise EOFError
        buf.extend(part)
    return bytes(buf)


# Telephone positions from tenement.gd. Only an explicit invitation or
# current call sends these coordinates. Never install them in the roster.
PHONES = ((1, -3), (3, -3), (1, 3), (4, 3), (2, 3), (5, 3))
RECEIVER = 253


def at_phone(raw, case):
    dial, x, y, z, yaw, zone, flags, *_ = ROW.unpack(raw)
    if case >= len(PHONES) or zone != RECEIVER or dial or flags or not math.isfinite(yaw):
        return False
    floor, centre = PHONES[case]
    return (
        abs(x - centre) < 2.65 - POSE_EPS
        and abs(y + 84 - floor * 3.4) < 1.5 - POSE_EPS
        and -7.55 + POSE_EPS < z < -2.1 - POSE_EPS
    )


def normalize(raw, seat):
    _, x, y, z, yaw, zone, flags, score, *look = ROW.unpack(raw)
    if zone == HIDDEN:
        return (seat, 0, 0, 0, 0, HIDDEN, 4, 0, 255, 0, 0, 0, 0)
    if (
        (zone > LUGGAGE and zone != FLAT)
        or (
            zone in (CONSERVATORY, LUGGAGE)
            and (abs(x) > 3.8 or abs(y + 127) > 2.5 or abs(z) > 4.65)
        )
        or flags > 63
        or not math.isfinite(yaw)
        or not x * x + y * y + z * z < 4096**2
    ):
        raise ValueError("pose")
    if look[0] == 255:
        look = [255, 0, 0, 0, 0]
    if any(v >= limit for v, limit in zip(look, MAX_LOOK)) and look[0] != 255:
        raise ValueError("costume")
    if flags & 4:
        flags = (flags & 48) | 4
    elif zone in (CONSERVATORY, LUGGAGE):
        flags &= ~8  # Live instruments only in these shared workrooms.
    return (seat, x, y, z, yaw, zone, flags, score, *look)


def north_court(row):
    return (
        row[5] == STREET
        and not row[6] & 4
        and abs(row[2]) < 1.1
        and math.hypot(row[1] - 49, row[3] + 139) <= 15
    )


def bower_key(row):
    x, y, z = row[1:4]
    if abs(y + 0.02) < 0.29:
        for i, pair in enumerate(KEYS):
            for cx, _, cz in pair:
                if abs(x - cx) < 0.92 and abs(z - cz) < 0.54:
                    return i
    return None


def earshot(row, key):
    return any(math.dist(row[1:4], centre) < 12 for centre in KEYS[key])


class Garden:
    """One visitor's view. A private block cannot reset another player's beds."""

    def __init__(self):
        self.beds = {}  # gardener -> {bed bit: expiry}
        self.bloom = ()
        self.until = 0
        self.last = -math.inf
        self.held = 0

    def prune(self, club, viewer, now):
        apart = club.house.apart
        for other, marks in list(self.beds.items()):
            if other not in club.garden or apart(viewer, other):
                del self.beds[other]
                continue
            for bit in list(marks):
                if marks[bit] <= now:
                    del marks[bit]
            if not marks:
                del self.beds[other]
        if self.bloom and (
            now >= self.until
            or any(p not in club.garden for p in self.bloom)
            or any(apart(a, b) for a, b in combinations((*self.bloom, viewer), 2))
        ):
            self.bloom = ()

    def tend(self, actor, bit, now, apart):
        if self.bloom:
            return
        self.beds.setdefault(actor, {})[bit] = now + 18
        # Only a new step can finish the round. A pair can divide all three
        # jobs, or each of three neighbours can take one. Check every pair
        # even when the spectator can see all of them individually.
        masks = {p: sum(marks) for p, marks in self.beds.items()}
        helpers = [p for p in masks if p != actor and not apart(p, actor)]
        for size in (1, 2):
            for others in combinations(helpers, size):
                if size == 2 and apart(*others):
                    continue
                combined = masks[actor]
                for p in others:
                    combined |= masks[p]
                if combined == 7:
                    self.bloom = (actor, *others)
                    self.until = now + 12
                    self.beds.clear()
                    return

    def status(self):
        if self.bloom:
            return 15
        mask = 0
        for marks in self.beds.values():
            mask |= sum(marks)
        return mask


def matinee(now):
    """Public programme on the club clock, independent of seats or bookings."""
    cycle, local = divmod(now, 1230)
    month = 0 if local < 240 else 1 + int((local - 240) // 90)
    ordinal = int(cycle) * 12 + month
    opening = cycle * 1230 + (0 if month == 0 else 240 + (month - 1) * 90)
    return MATINEE | (ordinal + 1), (ordinal + 11) % 12, opening + 45


class Show:
    """One voluntary walk-on. Called only while Club.lock is held."""

    def __init__(self, song, now, scheduled=0.0):
        self.song = song
        self.state = BOARDING
        self.scheduled = scheduled
        self.deadline = scheduled + SONG_LENGTHS[song] + 4 if scheduled else now + 5
        self.downbeat = 0.0
        self.members = {}
        self.ready = set()
        if scheduled:
            self.advance(now)  # Late admission still gets the original downbeat.

    def leave(self, seat):
        self.members.pop(seat, None)
        self.ready.discard(seat)

    def advance(self, now):
        timeout = 1.5 if self.state == BOARDING and not self.scheduled else 5
        for seat, stamp in list(self.members.items()):
            if now - stamp >= timeout:
                self.leave(seat)
        if self.scheduled:
            if now + CLOCK_EPS >= self.deadline:
                self.members.clear()
            elif now >= self.scheduled - 22:
                self.state = PLAYING
                self.downbeat = self.scheduled
            return
        if self.state == BOARDING and now >= self.deadline:
            if len(self.members) < 2:
                self.members.clear()
                return
            self.state = STAGING
            self.deadline = now + 35
        if self.state == STAGING:
            if now >= self.deadline:
                for seat in self.members.keys() - self.ready:
                    self.leave(seat)
            if self.members and len(self.ready) == len(self.members):
                # One immutable audible start, in the same seconds as HEADER.
                self.state = PLAYING
                self.downbeat = now + 2
                self.deadline = self.downbeat + 900
        elif self.state == PLAYING and now >= self.deadline:
            self.members.clear()

    def visible(self, club, row):
        # Public programme information never doubles as a private invitation.
        return (
            not self.scheduled
            and self.state == BOARDING
            and all(
                not club.house.apart(row[0], other)
                and math.dist(row[1:4], club.rows[other][1:4]) < 58
                for other in self.members
            )
        )


class Studio:
    """One anonymous four-second station ID. Called under the club lock."""

    def __init__(self):
        self.monitors = {}  # seat -> (contact time, listing read on a neutral poll)
        self.queued = None  # (slot, seat, (listing, tune))
        self.live = None
        self.rest = None  # (air slot, household), independent of reconnects

    @staticmethod
    def at_console(row):
        x, y, z = row[1:4]
        return (
            row[5] == ARCADE
            and not row[6] & 4
            and 17.4 - POSE_EPS <= x <= 22.65 + POSE_EPS
            and -0.35 - POSE_EPS <= y <= 0.65 + POSE_EPS
            and 40.42 - POSE_EPS <= z <= 43.82 + POSE_EPS
        )

    @staticmethod
    def listing(house, seat):
        return house.db.execute(
            "SELECT listing,tune FROM songpost WHERE seller=?", (house.people[seat],)
        ).fetchone()

    def leave(self, seat):
        self.monitors.pop(seat, None)
        if self.queued and self.queued[1] == seat:
            self.queued = None
        if self.live and self.live[1] == seat:
            self.live = None

    def exchange(self, club, seat, dial, now, radio, console, allow_cue):
        slot, house = radio[0], club.house
        elapsed = now - club.start - slot * SLOT
        op = dial & 3
        seen = (dial >> 2) & STUDIO_SLOT
        current = seen == slot & STUDIO_SLOT
        card = self.listing(house, seat) if console else None
        stamp, preview = self.monitors.pop(seat, (-math.inf, None))
        fresh = now - stamp < 1.5
        if console:
            self.monitors[seat] = now, card if op == 0 else None
        # A late heartbeat must not bring an expired reservation back to life.
        # A sale or recall also ends consent, even for a newly identical tune.
        if self.queued:
            due, maker, booked = self.queued
            if maker == seat:
                cancel = op == 2 and seen == (due - 1) & STUDIO_SLOT
                present = console and fresh and not cancel
            else:
                present = now - self.monitors[maker][0] < 1.5
            if not present or due < slot or self.listing(house, maker) != booked:
                self.queued = None
            elif due == slot:
                self.live, self.queued = self.queued, None
                self.rest = slot, house.people[maker]
        if self.live:
            air, maker, booked = self.live
            if air != slot or elapsed >= 4 or self.listing(house, maker) != booked:
                self.live = None
            elif (
                (console or (dial & TUNED and dial & ROOM and seat in club.listeners))
                and seat in house.people
                and not house.apart(seat, maker)
            ):
                # Substitute only this listener's copy. Keep the station's
                # selected disc and every listener's vote intact.
                radio = (slot, booked[1], JINGLE, *radio[3:6], SILENCE)
        if not card:
            return 0, radio
        if self.live and self.live[1] == seat:
            state = 4
        elif self.rest == (slot, house.people[seat]):
            state = 5
        elif self.queued:
            state = 2 if self.queued[1] == seat else 3
        elif op == 1 and current and allow_cue and fresh and preview == card:
            self.queued = slot + 1, seat, card
            state = 2
        else:
            state = 1
        return (state << 24) | card[1], radio


class Baths:
    """Separate boards until two keepers ring the same bell. A move invalidates
    both views of the old board. No consent or open valve survives a departure.
    """

    CARD = struct.Struct("<8BHHdIII")
    ORDERS = ((7, 3, 6), (2, 5, 1), (5, 1, 7), (3, 8, 2), (8, 4, 1), (1, 6, 3))

    class Pool:
        def __init__(self, owner, order):
            self.team = [owner]
            self.order = order
            self.level = 4
            self.solved = self.serial = self.last = 0
            self.offer = self.finale = 0
            self.paid = set()

    def __init__(self):
        self.active = {}
        self.tickets = {}
        self.counter = secrets.randbits(32)

    def refresh(self, pool):
        for seat in pool.team:
            self.counter = (self.counter + 1) & 0xffffffff or 1
            self.tickets[seat] = self.counter
            self.active[seat] = pool

    @staticmethod
    def reached(row):
        # Only from the promenade, at floor height, facing side of the pool.
        return (
            row[5] == 5 and not row[6] & 12 and 148.98 <= row[1] <= 151.28
            and 20.64 <= row[2] <= 21.92 and abs(row[3] - 102.6) <= 2.22
        )

    def leave(self, seat):
        board = self.active.get(seat)
        if board:
            for player in board.team:
                self.active.pop(player, None)
                self.tickets.pop(player, None)

    def prune(self, club, now):
        for player in tuple(self.active):
            if (now - club.last[player] >= 1.5 or player in club.house.pending
                    or player in club.billiards.players):
                self.leave(player)

    def ring(self, club, seat, pool, now):
        if len(pool.team) > 1 or pool.offer:
            return 7
        for other, candidate in self.active.items():
            if other == seat or candidate.offer <= now or club.house.apart(seat, other):
                continue
            # The waiting keeper takes cold, the answering keeper hot.
            joined = self.Pool(other, candidate.order)
            joined.team.append(seat)
            self.refresh(joined)
            return 5
        pool.offer = now + 20
        return 4

    def turn(self, club, seat, pool, key, now):
        if key == 3:
            self.leave(seat)
            return 6
        if pool.finale or club.rows[seat][2] > 21.52:
            return 9
        if key == 2:
            return self.ring(club, seat, pool, now)
        if key not in (0, 1) or pool.offer:
            return 7
        if len(pool.team) == 2 and seat != pool.team[key]:
            return 8
        level = max(0, min(8, pool.level + (-2 if key == 0 else 3)))
        if level == pool.level:
            return 7
        pool.serial = (pool.serial + 1) & 65535
        pool.last = key + 1
        pool.level = level
        if level != self.ORDERS[pool.order][pool.solved]:
            return key + 1
        pool.solved += 1
        if pool.solved == 3:
            pool.paid = club.house.finish_bath(pool.team)
            pool.finale = now + 4
        return 3

    def answer(self, club, seat, command, now):
        op, key, version, ticket = ACTION.unpack(command)
        house = club.house
        pool = self.active.get(seat)
        if pool and pool.finale and pool.finale <= now:
            self.leave(seat)
            pool = None
        if not pool:
            if op:
                return 0, SILENCE
            pool = self.Pool(seat, house.bath_status(seat)[0] % len(self.ORDERS))
            self.refresh(pool)
        if pool.offer and pool.offer <= now:
            pool.offer = 0
            self.refresh(pool)
        result = 0
        if op:
            result = 7
            if ticket == self.tickets[seat] and (key == 3 or version == house.stats(seat)[0]):
                result = self.turn(club, seat, pool, key, now)
                if seat not in self.active:
                    return 0, SILENCE
                pool = self.active[seat]
                self.refresh(pool)
        total, wait = house.bath_status(seat)
        pair = len(pool.team) == 2
        role = 2 + pool.team.index(seat) if pair else int(bool(pool.offer))
        return self.tickets[seat], self.CARD.pack(
            pool.level, pool.order, pool.solved, role, result,
            max(0, math.ceil(pool.offer - now)), pool.last, int(seat in pool.paid),
            wait, pool.serial, pool.finale - club.start if pool.finale else 0,
            pool.team[3 - role] if pair else 0, total, 0
        )


class Florist:
    """A draft remains on this roof until its owner presses WRAP at the desk."""

    CARD = struct.Struct("<BBBBHBB24x")
    POSITIONS = ((14, -8.8), (16.5, -8.8), (19, -8.8), (20.7, -5.5))
    WISHES = (18, 20, 24, 28, 32, 34)

    def __init__(self):
        self.drafts = {}
        self.counter = secrets.randbits(32)

    class Draft:
        def __init__(self, ticket):
            self.ticket = ticket
            self.stems = 0
            self.until = 0
            self.trades = 0

    def nonce(self):
        self.counter = (self.counter + 1) & 0xFFFFFFFF or 1
        return self.counter

    @staticmethod
    def on_roof(row):
        x, y, z = row[3] - 129, row[2] - 16.68, 145.668 - row[1]
        return (
            row[5] == 5
            and not row[6] & (4 | 8)
            and 10.38 <= x <= 22.4
            and -12 <= z <= -1.5
            and -0.48 <= y <= 0.83  # A normal jump must not destroy a draft.
        )

    def close(self, row, index):
        x, z = self.POSITIONS[index]
        dx = row[3] - 129 - x
        dz = 145.668 - row[1] - z
        return abs(row[2] - 16.68) <= 0.48 and 0.45 <= dz <= 2.78 and math.hypot(dx, dz) <= 2.83

    @staticmethod
    def middle(code):
        return (code - 13) // 3 % 3

    def trade(self, club, seat, draft, now):
        if draft.until > now:
            return 5
        # Both gardeners explicitly open their completed drafts to a trade.
        # Only a provisional middle flower moves. Neither home is modified.
        for member, other in self.drafts.items():
            if (
                member == seat
                or other.until <= now
                or now - club.last[member] >= 1.5
                or member in club.house.pending
                or member in club.billiards.players
                or club.house.apart(seat, member)
                or not self.close(club.rows[member], 3)
            ):
                continue
            change = 3 * (self.middle(other.stems) - self.middle(draft.stems))
            if change:
                draft.stems += change
                other.stems -= change
                for arrangement in (draft, other):
                    arrangement.until = 0
                    arrangement.trades = (arrangement.trades + 1) & 255
                # A WRAP in flight for the old draft must never file this one.
                other.ticket = self.nonce()
                return 7
        draft.until = now + 15
        return 5

    def press(self, club, seat, key, draft, now):
        row = club.rows[seat]
        if key < 3 and draft.stems < 13 and self.close(row, key):
            draft.stems = draft.stems * 3 + key + 1
            return 1
        if key == 6:  # Withdrawal is idempotent even after the 15-second timeout.
            draft.until = 0
            return 6
        if key == 3 and draft.stems:
            draft.stems = (draft.stems - 1) // 3
            draft.until = 0
            return 2
        if draft.stems >= 13 and self.close(row, 3):
            if key == 4:
                paid = club.house.wrap_flowers(seat, draft.stems, self.WISHES)
                draft.stems = draft.until = 0
                return 4 if paid else 3
            if key == 5:
                return self.trade(club, seat, draft, now)
        return 8

    def answer(self, club, seat, command, now):
        house = club.house
        op, key, version, ticket = ACTION.unpack(command)
        draft = self.drafts.get(seat)
        if draft is None:
            if op:
                return 0, SILENCE
            draft = self.drafts[seat] = self.Draft(self.nonce())
        if not self.close(club.rows[seat], 3):
            draft.until = 0
        result = 0
        if op:
            result = 9
            if ticket == draft.ticket and (key == 6 or version == house.stats(seat)[0]):
                draft.ticket = self.nonce()
                result = self.press(club, seat, key, draft, now)
        saved, order, wait = house.flower_order(seat)
        return draft.ticket, self.CARD.pack(
            draft.stems, self.WISHES[order], saved, result, wait,
            max(0, math.ceil(draft.until - now)), draft.trades,
        )


class Tower:
    """One four-note answer per operator and one anonymous WORN break."""

    CARD = struct.Struct("<4sBBHdI12x")
    CALLS = (
        bytes([0, 1, 2, 0]),
        bytes([3, 2, 1, 0]),
        bytes([1, 0, 2, 3]),
        bytes([2, 3, 1, 2]),
        bytes([0, 2, 3, 1]),
        bytes([3, 0, 1, 2]),
    )

    def __init__(self):
        self.attempts = {}  # Seat -> single-use ticket, four notes, number answered
        self.counter = secrets.randbits(32)
        self.booking = None  # Start on the club clock, seat, packed Songpost tune

    def next_ticket(self):
        self.counter = (self.counter + 1) & 0xFFFFFFFF or 1
        return self.counter

    @staticmethod
    def at_desk(row):
        # Overlook deck origin (145.668, 16.68, 129), facing world +X.
        x, y, z = row[1:4]
        return (
            row[5] == 5
            and not row[6] & (4 | 8)
            and 152.80 - POSE_EPS <= x <= 155.95 + POSE_EPS
            and 16.4 - POSE_EPS <= y <= 17.13 + POSE_EPS
            and 126.4 - POSE_EPS <= z <= 131.6 + POSE_EPS
        )

    def leave(self, seat):
        self.attempts.pop(seat, None)
        if self.booking and self.booking[1] == seat:
            self.booking = None

    def reserve(self, house, seat, phrase, elapsed):
        start = 4 * math.ceil((elapsed + 0.35) / 4)
        if start % SLOT == 0:  # The arcade studio owns the opening bar.
            start += 4
        tune = sum((2 * pitch + 1) << (6 * i) for i, pitch in enumerate(phrase))
        paid = house.tower_pay(seat)
        self.booking = start, seat, tune
        return 3 if paid else 4

    def answer(self, house, seat, action, elapsed, ready):
        if not ready or seat not in house.people or seat in house.pending:
            self.attempts.pop(seat, None)
            return 0, self.CARD.pack(b"", 0, 6, 0, 0, 0)
        op, key, rev, target = ACTION.unpack(action)
        result = 0
        if seat not in self.attempts:
            # A neutral poll has to deal the call before we accept a key.
            if op:
                return 0, self.CARD.pack(b"", 0, 6, 0, 0, 0)
            self.attempts[seat] = self.next_ticket(), secrets.choice(self.CALLS), 0
        ticket, phrase, progress = self.attempts[seat]
        if op:
            result = 6
            if target == ticket and rev == house.stats(seat)[0]:
                ticket = self.next_ticket()
                if key < 4 and progress < 4:
                    if key == phrase[progress]:
                        result, progress = 1, progress + 1
                    else:
                        result, progress = 2, 0
                elif key == progress == 4:
                    if self.booking:
                        result = 5
                    else:
                        result = self.reserve(house, seat, phrase, elapsed)
                        phrase = secrets.choice([p for p in self.CALLS if p != phrase])
                        progress = 0
                self.attempts[seat] = ticket, phrase, progress
        start = tune = 0
        if self.booking and not house.apart(seat, self.booking[1]):
            start, _, tune = self.booking
        return ticket, self.CARD.pack(
            phrase, progress, result, house.tower_wait(seat), start, tune
        )

    def transmit(self, club, seat, elapsed, dial, radio):
        if self.booking:
            start, maker, tune = self.booking
            if elapsed >= start + 4:
                self.booking = None
            elif (
                elapsed >= start
                and dial & TUNED
                and dial & ROOM
                and seat in club.listeners
                and seat in club.house.people
                and not club.house.apart(seat, maker)
            ):
                return (radio[0], tune, JINGLE, *radio[3:6], SILENCE)
        return radio


class Display:
    """Transient show-and-tell for one invitation. Never an ownership record."""

    def __init__(self, visit):
        self.visit = visit
        self.toys = self.note = self.event = 0
        self.sequences = {}
        self.updated = self.rung = -math.inf

    def poll(self, club, seat, value, now):
        host = self.visit.sender
        if seat == host and value <= 0xfff:
            self.toys, self.updated = value, now
            if self.note and not self.has(self.note):
                self.note = 0
        fresh = now - self.updated < 1.5
        if seat != host and value and not value & 0xfff:
            # Consume an attempt even on a miss. Later movement or unpacking
            # the toy must never replay a rejected tap.
            sequence, which = value >> 16, (value >> 12) & 15
            if sequence > self.sequences.get(seat, 0):
                self.sequences[seat] = sequence
                row = club.rows[seat]
                if (
                    fresh and self.has(which) and now - self.rung >= .75
                    and math.hypot(row[1] - 4.84, row[3] + 2.13) <= 3.
                ):
                    self.event = (self.event + 1) % 8
                    self.rung, self.note = now, which
        word = (0x4E if seat == host else 0x4D) << 24
        word |= club.house.honors(host) << 12
        if fresh:
            word |= self.toys
            if self.note and now - self.rung < .75:
                word |= (self.note << 17) | (self.event << 21)
        return word

    def has(self, note):
        return 1 <= note <= 12 and self.toys & (1 << (note - 1))


class Club:
    """The clock and seats are transient. Homes and venue records persist."""

    def __init__(self, path, *, open_house=False):
        self.open_house = open_house
        self.chorus = club_open.StreetChorus() if open_house else None
        self.sets = club_sets.Sessions() if open_house else None
        self.path = club_open.directory(Path(path)) if open_house else Path(path)
        self.path.mkdir(parents=True, exist_ok=True)
        self.lock = threading.RLock()  # Local desk removals use the same leave path.
        self.code = club_open.CODE if open_house else f"{secrets.randbelow(100000000):08d}"
        self.house = House(self.path)
        self.displays = {}
        self.fleets = {}
        self.avenues = {}
        self.viewers = {}
        self.calendar = club_calendar.Almanac(self)
        self.connections = {}
        self.lines = club_voice.Lines()
        self.wyrm = club_wyrm.Cabinet(self.house)
        self.paper = club_paper.Cabinet(self.house)
        self.midway = club_midway.Cabinet(self.house)
        self.relevo = club_relevo.Cabinet(self.house)
        self.orbit = club_orbit.Cabinet(self.house)
        self.memory = club_memory.Cabinet(self.house)
        self.post_sort = club_post.Cabinet(self.house)
        self.lift = club_lift.Cabinet(self.house)
        self.dreams = club_dreams.Switchboard(self.house)
        self.walk = club_walk.Walk(self.house)
        self.cabinets = {
            club_wyrm.WYRM: self.wyrm,
            club_paper.PAPER: self.paper,
            club_midway.MIDWAY: self.midway,
            club_relevo.RELEVO: self.relevo,
            club_orbit.ORBIT: self.orbit,
            club_memory.MEMORY: self.memory,
            club_post.POST: self.post_sort,
            club_lift.LIFT: self.lift,
        }
        if open_house:
            for machine in self.cabinets.values():
                machine.wait_seconds = 90.
                machine.flexible = True
        self.rows = {}
        self.card_seats = set()
        self.parlour = set()
        self.billiards = Table()
        self.shows = {}
        self.garden = {}
        self.pins = {}  # A voluntary, live display. Never restored from SQLite.
        self.next_id = 1
        self.offers = {}
        self.spent = set()
        self.last = {}
        self.start = time.monotonic()
        self.listeners = {}
        self.studio = Studio()
        self.tower = Tower()
        self.florist = Florist()
        self.baths = Baths()
        self.bower = {}  # Seat -> (held key, latest pending strike per neighbour)
        self.struck = {}
        self.sky_mail = {}
        self.last_show = {}
        self.last_view = {}
        self.recital = None  # (seat, eight notes, club-relative downbeat)
        self.slot = -1
        self.on_air = (HIDDEN, 0, SILENCE)
        self.discs = {}
        for zone in range(7):
            file = self.file(zone)
            self.discs[zone] = self.read_disc(file) if file.exists() else (0, SILENCE)

    @staticmethod
    def read_disc(file):
        raw = file.read_bytes()
        if len(raw) == 12:
            raw += bytes(24)  # Legacy bell-only records.
        return struct.unpack("<I32s", raw)

    def file(self, zone):
        return self.path / f"venue-{zone}.wax"

    def join(self):
        with self.lock:
            if len(self.rows) >= LIMIT:
                raise ValueError("full")
            # Keep standing positions distinct even as seat ids grow across visits.
            occupied = {n % LIMIT for n in self.rows}
            while self.next_id % LIMIT in occupied:
                self.next_id += 1
            seat = self.next_id
            self.next_id += 1
            self.rows[seat] = None
            return seat

    def leave(self, seat):
        with self.lock:
            if seat not in self.rows:
                return
            self.calendar.drop(seat)
            self.viewers.pop(seat, None)
            self.trim_fleets(time.monotonic())
            if self.chorus:
                self.chorus.leave(seat)
                self.sets.leave(seat, lost_at=time.monotonic())
            self.lines.hang_up(seat)
            for cabinet in self.cabinets.values():
                cabinet.leave(seat)
            self.dreams.leave(seat)
            self.walk.leave(seat)
            self.billiards.disconnect(seat)
            for number, show in list(self.shows.items()):
                show.leave(seat)
                if not show.members:
                    del self.shows[number]
            visit = self.house.visit(seat)
            self.house.cancel(seat)
            self.parlour.discard(seat)
            if visit and not self.house.visit(visit.sender):
                self.displays.pop(visit.sender, None)
            self.house.blocks.pop(seat, None)
            self.house.recent.pop(seat, None)
            self.connections.pop(seat, None)
            self.house.paid.discard(seat)
            self.house.wages.discard(seat)
            self.house.freight_paid.discard(seat)
            self.house.archives.pop(seat, None)
            self.house.copies.pop(self.house.people.pop(seat, None), None)
            self.card_seats.discard(seat)
            self.rows.pop(seat, None)
            self.offers.pop(seat, None)
            self.spent.discard(seat)
            self.last.pop(seat, None)
            self.listeners.pop(seat, None)
            self.studio.leave(seat)
            self.tower.leave(seat)
            self.baths.leave(seat)
            self.florist.drafts.pop(seat, None)
            self.leave_bower(seat)
            self.struck.pop(seat, None)
            self.sky_mail.pop(seat, None)
            self.last_show.pop(seat, None)
            self.last_view.pop(seat, None)
            for viewer, event in list(self.sky_mail.items()):
                if event[0] == seat:
                    self.sky_mail.pop(viewer)
            self.garden.pop(seat, None)
            self.pins.pop(seat, None)
            if self.recital and self.recital[0] == seat:
                self.recital = None

    def band_shell(self, row, dial, listening, now):
        """Expire against the previous heartbeat, even on a returning soloist's poll."""
        seat = row[0]
        if self.recital:
            maker, _, downbeat = self.recital
            if (
                now >= self.last[maker] + 0.85
                or now >= self.start + (downbeat + 16 * 0.24)
                or (seat == maker and not listening)
            ):
                self.recital = None
        if (
            listening
            and dial == SHELL | 1
            and not self.recital
            and 47.65 <= row[1] <= 50.98
            and abs(row[3] + 139) < 3.25
        ):
            # Only a purchased keepsake or the house tune. Neither the
            # public jam pattern nor the seller's live listing can substitute.
            tune = self.house.keepsake(self.house.people[seat]) or SHELL_THEME
            self.recital = (seat, tune, now - self.start + 0.38)

    def rail(self, seat):
        design = self.house.plate(seat)
        if seat in self.pins:
            design |= PINNED
        # Show the four most recent visible pins. Filtering before limiting
        # keeps blocked makers from even taking a slot on this viewer's rail.
        samples = bytearray(32)
        offset = 0
        for other in reversed(self.pins):
            if other == seat or self.house.apart(seat, other):
                continue
            RAIL.pack_into(samples, offset, other, self.pins[other])
            offset += RAIL.size
            if offset == len(samples):
                break
        return design, bytes(samples)

    def leave_bower(self, seat):
        if self.bower.pop(seat, None):
            for _, notes in self.bower.values():
                notes.pop(seat, None)

    def footsteps(self, row, dial, now):
        """Return one-shot accents for this listener's next visible street rows."""
        seat = row[0]
        if dial != BOWER or row[5] != STREET or row[6] & 4:
            self.leave_bower(seat)
            return {}
        # Arm silently on join or resume. Only a subsequent footfall plays.
        key = bower_key(row)
        previous, heard = self.bower.get(seat, (key, {}))
        self.bower[seat] = key, {}
        if (
            key is not None
            and key != previous
            and now - self.struck.get(seat, -math.inf) >= 0.12
        ):
            self.struck[seat] = now
            for other, (_, notes) in self.bower.items():
                if (
                    other != seat
                    and now - self.last[other] < 0.65
                    and not self.house.apart(seat, other)
                    and earshot(self.rows[other], key)
                ):
                    notes[seat] = key, now
        # Consume even when out of range or blocked. Never play a backlog.
        return {
            sender: key
            for sender, (key, at) in heard.items()
            if now - at < 0.4 and earshot(row, key)
        }

    def tend_garden(self, row, dial, now):
        seat, x, y, z, _, zone, flags = row[:7]
        if zone != CONSERVATORY or flags & 4:
            self.garden.pop(seat, None)
            return 0
        for p in list(self.garden):
            if now - self.last[p] >= 1.5:
                del self.garden[p]
        apart = self.house.apart
        for p, visitor in self.garden.items():
            visitor.prune(self, p, now)
        if seat not in self.garden:
            view = self.garden[seat] = Garden()
            # New arrivals see the open flowers with the original deadline.
            # Copy only a visible gardener's own outstanding work.
            for p, visitor in self.garden.items():
                if p in visitor.beds and not apart(seat, p):
                    view.beds[p] = visitor.beds[p].copy()
                if visitor.bloom and not any(apart(seat, q) for q in visitor.bloom):
                    view.bloom, view.until = visitor.bloom, visitor.until
                    view.beds.clear()
                    break
        view = self.garden[seat]
        previous, view.held = view.held, dial
        if (
            dial != previous
            and TEND < dial <= TEND + 3
            and now - view.last >= 0.2
            and abs(y + 127) <= 0.6
        ):
            index = dial - TEND - 1
            if math.dist((x, z), BENCHES[index]) <= 2.5:
                view.last = now
                for p, visitor in self.garden.items():
                    if not apart(seat, p):
                        visitor.tend(seat, 1 << index, now, apart)
        return view.status()

    def cut(self, row, now):
        seat, zone = row[0], row[5]
        if zone not in self.discs or not row[6] & 8 or not row[7]:
            self.spent.discard(seat)
            self.offers.pop(seat, None)
            return
        if seat in self.spent:
            return
        offer = (zone, (row[6] >> 4, row[7]))
        if self.offers.get(seat, ())[:2] != offer:
            self.offers[seat] = (*offer, now)
        members = [seat] if now - self.offers[seat][2] >= 2 else []
        if not members:
            return
        for other, (where, mask, since) in self.offers.items():
            if (
                other != seat
                and where == zone
                and not any(self.house.apart(other, n) for n in members)
                and now - since >= 2
                and now - self.last[other] < 0.65
                and math.dist(self.rows[other][1:4], row[1:4]) < 14
            ):
                members.append(other)
        if seat not in members or len(members) < 2:
            return
        tracks = bytearray(32)
        for number in members:
            tracks[8 * (self.rows[number][6] >> 4) + (number - 1) % 8] |= self.rows[
                number
            ][7]
        serial = self.discs[zone][0] + 1
        file = self.file(zone)
        temp = file.with_suffix(".tmp")
        temp.write_bytes(struct.pack("<I32s", serial, tracks))
        os.replace(temp, file)
        self.discs[zone] = (serial, bytes(tracks))
        self.house.royalty(members, zone, self.discs[zone])
        for number in members:
            self.spent.add(number)
            del self.offers[number]

    def ranking(self, now):
        # One choice per listener. Break ties in rotation order after the
        # current record. A request never exposes a player or a private room.
        start = (self.on_air[0] + 1) % 7 if self.on_air[0] != HIDDEN else 0
        choices = [(start + i) % 7 for i in range(7)]
        eligible = [z for z in choices if self.discs[z][0] and any(self.discs[z][1])]
        active = [
            choice for stamp, choice in self.listeners.values() if now - stamp < 1.5
        ]
        votes = Counter(active)
        top = max(eligible, key=votes.__getitem__, default=HIDDEN)
        return len(active), top, votes[top] if top != HIDDEN else 0

    def broadcast(self, seat, row, dial, now, console):
        slot = int(max(0, now - self.start) // SLOT)
        if slot != self.slot:
            if slot != self.slot + 1:
                self.listeners.clear()
            _, origin, _ = self.ranking(now)
            self.on_air = (origin, *self.discs.get(origin, (0, SILENCE)))
            self.slot = slot
            self.listeners = {
                n: (stamp, HIDDEN)
                for n, (stamp, _) in self.listeners.items()
                if now - stamp < 1.5
            }
        # The outbound row's seat field is otherwise unused. The server
        # supplies the actual seat, so the radio controls never reach peers.
        zone = row[5]
        if console:
            self.listeners[seat] = (now, HIDDEN)
        elif dial & TUNED and zone < 7 and not row[6] & 4:
            requested = dial & REQUEST and dial & (ROOM - 1) == slot
            self.listeners[seat] = (
                now,
                zone if requested and self.discs[zone][0] else HIDDEN,
            )
        else:
            self.listeners.pop(seat, None)
        audience, top, votes = self.ranking(now)
        origin, serial, score = self.on_air
        return slot, serial, origin, audience, top, votes, score

    def concert(self, row, ticket, now, available):
        """Only open invitations are visible outside the enrolled group."""
        action, song, _, generation = ticket
        seat, zone = row[0], row[5]
        on_floor = available and zone == BAR and not row[6] & 4
        booking = 0
        current = 0
        for number, show in list(self.shows.items()):
            if seat in show.members:
                # Directed shots hide the pose. They never grant admission.
                attending = (
                    on_floor
                    or (available and show.state != BOARDING and zone in (BAR, HIDDEN))
                    or (show.scheduled and available and zone == BAR)
                )
                if (
                    not attending
                    or action == OBSERVING
                    or (action == LEAVE and number == generation)
                    or (
                        not show.scheduled
                        and any(self.house.apart(seat, n) for n in show.members)
                    )
                ):
                    show.leave(seat)
            # A doubles match can have been accepted by the other player
            # since our last packet. Never pull either player off a live table.
            for player in self.billiards.players:
                show.leave(player)
            show.advance(now)
            if not show.members:
                del self.shows[number]
                continue
            if seat in show.members:
                current = number
                if (
                    number == generation
                    and song == show.song
                    and action in (ACTIVE, READY)
                ):
                    show.members[seat] = now
                    if action == READY and show.state == STAGING:
                        show.ready.add(seat)
                        show.advance(now)
            elif on_floor and not booking and show.visible(self, row):
                booking = number

        if not current and on_floor and action == JOIN:
            if generation & MATINEE:
                event, selection, start = matinee(now)
                if (
                    generation == event
                    and song == selection
                    and now + CLOCK_EPS < start + SONG_LENGTHS[selection] - 8
                ):
                    if event not in self.shows:
                        self.shows[event] = Show(selection, now, start)
                    current = event
            elif generation == booking:
                if not booking:
                    booking = secrets.randbelow(MATINEE - 1) + 1
                    while booking in self.shows:
                        booking = secrets.randbelow(MATINEE - 1) + 1
                    self.shows[booking] = Show(song, now)
                if song == self.shows[booking].song:
                    current = booking
            if current:
                self.shows[current].members[seat] = now
        number = current or booking
        if not number:
            return NO_SHOW
        show = self.shows[number]
        # Separation hides both attendance and poses without giving a blocked
        # seat a veto over anyone else's admission to a public performance.
        count = len(show.members)
        if show.scheduled:
            count = sum(not self.house.apart(seat, other) for other in show.members)
        return SHOW.pack(
            number,
            show.song,
            show.state,
            int(bool(current)),
            count,
            show.downbeat,
        )

    def quiet_offers(self, groups, seat, command, cue):
        # Resolve the audience before any acceptance on the walk-on tick.
        # Only unaccepted offers expire. An assigned press story survives.
        for listener in groups:
            self.house.decline_pending(listener)
            gift = self.house.pending.get(listener)
            if gift and gift.kind in DIRECT:
                self.house.cancel(listener)
        for sender, (_, target) in list(self.billiards.offers.items()):
            if sender in groups or target in groups:
                self.billiards.leave(sender)
        if command is not None and command[0] in DIRECT:
            op, item, rev, target = ACTION.unpack(command)
            if seat in groups or target in groups:
                # Respond just as for an unavailable seat. Do not identify the show.
                command = ACTION.pack(op, item, rev, 0)
        if cue is not None and (seat in groups or CUE.unpack(cue)[1] in groups):
            cue = IDLE
        return command, cue

    def sky_prizes(self, row, command, groups, now):
        """A cosmetic only. Never send inventory, move money or replay old shows."""
        seat, zone = row[0], row[5]
        pending = self.sky_mail.pop(seat, None)
        if zone not in (0, STREET) or row[6] & 4 or (zone == STREET and row[2] < -.85):
            return b""

        def together(other):
            peer = self.rows.get(other)
            return (
                peer and peer[5] == zone and not peer[6] & 4
                and groups.get(seat) == groups.get(other)
                and now - self.last[other] < .55
                and math.dist(row[1:4], peer[1:4]) < 48
                and not self.house.apart(seat, other)
                and (zone != STREET or peer[2] >= -.85)
            )

        if (command and not command[0] and 0x61 <= command[1] <= 0x7f and command[1] & 3
                and now - self.last_show.get(seat, -math.inf) >= 3.):
            # Only an existing sky pattern above its owner and at the
            # game's own size. Reject distant, ground-level or giant effects.
            x, y, z, shape = struct.unpack_from("<hhhH", command, 2)
            centre = x / 100., y / 100., z / 100.
            radius = (shape & 63) * .2
            distance = math.dist(row[1:4], centre)
            if (row[2] + .5 < centre[1] and 2. < distance <= 52.
                    and .2 <= radius <= 12.2 and abs(distance * .29 - radius) < 2.5):
                self.last_show[seat] = now
                for other in self.rows:
                    if (other != seat and together(other)
                            and now - self.last_view.get(other, -math.inf) >= 2.):
                        pattern = bytes([0x60 | (command[1] & 3)]) + command[2:]
                        at = now - ((command[1] >> 2) & 7) / 16.
                        self.sky_mail[other] = seat, zone, at, pattern, centre, radius
        if pending:
            sender, stage, at, packet, centre, radius = pending
            if (zone == stage and now - at < .60 and together(sender)
                    and math.dist(row[1:4], centre) > max(3., radius * 1.6)):
                self.last_view[seat] = now
                return struct.pack("<I9sH", sender, packet, int((now - at) * 1000))
        return b""

    def street_fleet(self, seat, groups, now, avenue, minute):
        """Run each shared set of drivers once. No passenger IDs or positions on this channel."""
        # The ordinary street keeps its queues as people arrive and leave.
        # A block or a separate audience gets an independent view with no
        # contributions from that viewer's excluded players.
        if self.rows[seat][5] != STREET or self.rows[seat][6] & 4:
            return bytes(64 + (292 if avenue else 0))
        group = groups.get(seat)
        excluded = frozenset(n for n in self.rows if self.house.apart(seat, n))
        key = group, excluded
        previous, seen = self.viewers.get(seat, (None, 0.))
        split = previous is not None and previous[0] == group and now - seen < .55
        if key not in self.fleets:
            if split and previous in self.fleets:
                self.fleets[key] = self.fleets[previous].fork()
            else:
                self.fleets[key] = club_traffic.Fleet()
        if avenue and key not in self.avenues:
            if split and previous in self.avenues:
                self.avenues[key] = self.avenues[previous].fork()
            else:
                self.avenues[key] = club_avenue.Avenue()
        self.viewers[seat] = (key, now)
        self.trim_fleets(now)
        # StreetBoundaries is registered at the world threshold. Shops,
        # underground callers, departed and paused seats don't hold a lane.
        walkers = [
            row[1:4] for n, row in self.rows.items()
            if row and row[5] == STREET and not row[6] & 4
            and n not in excluded and groups.get(n) == group
            and now - self.last[n] < .55 and abs(row[2]) <= 2.2
            and row[1] ** 2 + row[3] ** 2 < 250. ** 2
        ]
        outer = self.fleets[key].sample(now - self.start, walkers)
        if not avenue:
            return outer
        # STREET_ORISON_01 uses the same frame as the street poses.
        surface = [p for p in walkers if -.85 <= p[1] <= 1.2]
        return outer + self.avenues[key].sample(now - self.start, surface, minute)

    def trim_fleets(self, now):
        used = {key for key, at in self.viewers.values() if now - at < 1.5}
        for key in self.fleets.keys() - used:
            del self.fleets[key]
            self.avenues.pop(key, None)

    def card_book(self, seat, now):
        # Only the visitor can see the host's framed card. Stocks stay private.
        visit = self.house.visit(seat)
        shown = 0
        if visit and seat == visit.receiver and self.together_in_flat(visit, now, seat):
            shown = self.house.cards(visit.sender)[5]
        return self.house.cards(seat) + bytes([shown])

    def together_in_flat(self, visit, now, seat):
        if self.house.party(visit):
            return bool(self.house.in_room(self, seat, now))
        return (
            visit and not self.open_house
            and now < visit.expires and not self.house.apart(visit.sender, visit.receiver)
            and all(
                self.house.visit(n) == visit and n in self.house.people
                and self.rows.get(n) and in_flat(self.rows[n])
                for n in (visit.sender, visit.receiver)
            )
            and self.house.sharing(self, visit, now)
        )

    def gallery(self, seat, query, now):
        _, _, value, key = ACTION.unpack(query)
        visit = self.house.visit(seat)
        if key and visit and key == visit.ticket and self.together_in_flat(visit, now, seat):
            wall = self.displays.get(visit.sender)
            if not wall or wall.visit.ticket != visit.ticket:
                wall = self.displays[visit.sender] = Display(visit)
            return wall.poll(self, seat, value, now)
        return (0x4C << 24) | (self.house.honors(seat) << 12)

    def exchange(self, seat, raw, command=None, cue=None, ticket=None, pcm=b"", social=0,
                 daily=None, roads=False, avenue=False, cards=False, memory=False, post=False, lift=False,
                 directory=False):
        # Bit 7 asks for a Sit In insert after this reply's 32-byte bill.
        # Only the exact no-op query gets a capability bit. Orbit-aware
        # clients can then request a fifth opening inside the same 32 bytes.
        # .56 and .57 reuse the .55 capabilities. Each also opts into
        # one further opening on the public bill after negotiation.
        parlour_query = command in (PARLOUR_QUERY, POST_QUERY, LIFT_QUERY) or (
            self.open_house and command == CALL_QUERY)
        memory_query = parlour_query or command == MEMORY_QUERY
        card_query = memory_query or command == CARD_QUERY
        avenue_query = card_query or command == AVENUE_QUERY
        road_query = avenue_query or command == ROAD_QUERY
        street_reply = roads and raw[20] == STREET
        orbit_query = road_query or command in (ORBIT_QUERY, LIVE_QUERY)
        civil = daily is not None or road_query or command == LIVE_QUERY
        orbit_board = self.open_house and 192 <= social <= 223
        extended = orbit_board or (self.open_house and 128 <= social <= 159)
        session_action = 0
        if extended:
            session_action, social = divmod(social & 31, 8)
        if self.open_house:
            if (social not in range(5) or (session_action and social)
                    or pcm or (command and command[0] == club_voice.VOICE)):
                raise ValueError("unsupported Open House input")
            if command and command[0] in club_open.RESTRICTED:
                # Unknown item and operation: normal refusal, never create an
                # offer. Keep the rest of the reply framed for this player.
                command = ACTION.pack(255, 255, 0, 0)
        walk = None
        if command and command[0] == club_walk.OP:
            # A visit can accompany the usual street footsteps. It cannot
            # book a show, operate a machine or buy something in the same turn.
            dial = int.from_bytes(raw[:4], "little")
            walking = (
                dial in (0, BOWER) and raw[20] in (STREET, ARCADE)
                and (not dial or raw[20] == STREET)
                and cue in (None, IDLE) and ticket in (None, OBSERVE)
            )
            walk, command = command, NONE
            if not walking:
                raw = bytes(4) + raw[4:]
                if cue is not None:
                    cue = IDLE
                if ticket is not None:
                    ticket = OBSERVE
        dream = None
        if command and command[0] == club_dreams.OP:
            authorised = (
                at_phone(raw, command[1] & 7) and cue in (None, IDLE)
                and ticket in (None, OBSERVE)
            )
            dream, command = command, NONE
            # Mixed requests cannot operate other systems, even on rejection.
            raw = ROW.pack(0, 0, 0, 0, 0, HIDDEN, 4, 0, 255, 0, 0, 0, 0)
            if cue is not None:
                cue = IDLE
            if ticket is not None:
                ticket = OBSERVE
        row = normalize(raw, seat)
        voice = None
        machine = None
        selected = self.cabinets.get(command[0]) if command else None
        if selected:
            machine, command = command, NONE
        if command and command[0] == club_voice.VOICE:
            voice = ACTION.unpack(command)
            club_voice.validate(pcm)
            command = NONE
        elif pcm:
            raise ValueError("voice frame without a channel")
        request = TICKET.unpack(ticket if ticket is not None else OBSERVE)
        action, song, reserved, _ = request
        if reserved or song >= 12 or action > LEAVE:
            raise ValueError("concert ticket")
        dial = int.from_bytes(raw[:4], "little")
        at_glass = (
            machine is not None
            and dial == club_wyrm.DIAL
            and cue in (None, IDLE)
            and ticket in (None, OBSERVE)
            and selected.reached(row)
        )
        tuned = bool(dial & TUNED)
        baths = dial == BATHS
        turn = command is not None and command[0] == TURN
        working = (
            baths
            and self.baths.reached(row)
            and command is not None
            and (not command[0] or turn)
            and cue in (None, IDLE)
            and ticket in (None, OBSERVE)
        )
        florist = dial == FLORIST
        cut = command is not None and command[0] == CUT
        gardening = (
            florist
            and self.florist.on_roof(row)
            and command is not None
            and (not command[0] or cut)
            and cue in (None, IDLE)
            and ticket in (None, OBSERVE)
        )
        tower = dial == TOWER
        echo = command is not None and command[0] == ECHO
        at_desk = (
            tower
            and self.tower.at_desk(row)
            and command is not None
            and (not command[0] or echo)
            and cue in (None, IDLE)
            and ticket in (None, OBSERVE)
        )
        workshop = dial == WORKSHOP and in_workshop(row)
        browsing = dial & ~0xFFFF == SONGPOST
        booth = songpost_at(row) if browsing else 0
        page = dial & 0xFFFF
        postcard = dial == ROOM | SONGPOST
        shell = dial in (SHELL, SHELL | 1)
        studio = dial & ~(STUDIO - 1) == STUDIO
        # Studio and radio slots may use bit 22 as data. Other combinations
        # reserve the turntable but cannot return records or operate furniture.
        pressings = None
        alternate = (studio or tuned) and row[5] not in (FLAT, HIDDEN)
        if (dial & PRESSINGS and not alternate) or (
            command is not None and command[0] in PRESSING_OPS
        ):
            pressings = (
                dial == ROOM | PRESSINGS
                and in_flat(row)
                and not row[6] & 8
                and cue in (None, IDLE)
                and ticket in (None, OBSERVE)
                and (command is None or not command[0] or command[0] in PRESSING_OPS)
            )
        if (
            tuned
            or action != OBSERVING
            or machine is not None
            or tower
            or baths
            or turn
            or florist
            or cut
            or echo
            or pressings is not None
            or dial & SONGPOST
            or shell
            or studio
            or (command is not None and command[0] in SONGPOST_OPS)
        ):
            # Radio, performances and Songpost must not leak into a jam.
            row = (*row[:6], row[6] & ~8, 0, *row[8:])
        elif dial == WORKSHOP or (command is not None and command[0] in (ENAMEL, PIN)):
            # A press stroke must never opt the maker into cutting a record.
            row = (*row[:6], row[6] & ~8, *row[7:])
        with self.lock:
            now = time.monotonic()
            if seat not in self.rows:
                raise ValueError("admission declined")
            if parlour_query and not self.open_house:
                self.parlour.add(seat)
            if card_query:
                self.card_seats.add(seat)
            if self.lines.ends:
                self.lines.trim(self, now)
                if not voice:
                    self.lines.hang_up(seat)
            for cabinet in self.cabinets.values():
                cabinet.prune(self, now)
                if not at_glass or cabinet is not selected:
                    cabinet.leave(seat, now)
            if self.dreams.active:
                self.dreams.prune(self, now)
                if dream is None:
                    self.dreams.leave(seat)
            self.house.forget_old(seat, now)
            gap = now - self.last.get(seat, now)
            if daily is not None and (row[5] >= FLAT or row[6] & 4 or gap >= (
                club_calendar.outings.TRAVEL_GRACE if self.calendar.book.partner(seat)
                else club_calendar.outings.STALE
            )):
                self.calendar.drop(seat)
            if gap > 0.65:
                self.offers.pop(seat, None)
                self.leave_bower(seat)
                if seat in self.house.pending:
                    self.house.ringing.pop(self.house.pending[seat].sender, None)
            # Check the returning player's *previous* heartbeat before
            # this packet can refresh it and accept a lapsed invitation.
            # Freight has its own cross-district grace period.
            if gap >= 1.0:
                self.house.decline_pending(seat)
                offer = self.house.pending.get(seat)
                if offer and offer.kind in DIRECT and not offer.freight:
                    self.house.cancel(seat)
            # Leaving, pausing and blocking invalidate only the operator’s
            # own answer. Other seats cannot reset their neighbour’s controls.
            if self.baths.active:
                self.baths.prune(self, now)
                if not working:
                    self.baths.leave(seat)
            if not gardening or gap >= 1.5:
                self.florist.drafts.pop(seat, None)
            if not at_desk or gap >= 1.5:
                self.tower.attempts.pop(seat, None)
            if gap >= 1.5:
                self.garden.pop(seat, None)
                visit = self.house.visit(seat)
                if visit:
                    self.house.harmony.difference_update((visit.sender, visit.receiver))
                    # Reject a queued opt-in with the usual invalid-ticket
                    # response. A withdrawal can still take effect.
                    if command and command[0] == HARMONY and command[1]:
                        command = ACTION.pack(HARMONY, 1, 0, 0)
            # Expire against the previous heartbeat, including on the
            # maker's first packet after a stall. Reposting needs a new PIN.
            if self.pins:
                for maker in tuple(self.pins):
                    if now - self.last[maker] >= 1.5 or (
                        maker == seat and not workshop
                    ):
                        del self.pins[maker]
            listening = shell and seat in self.house.people and north_court(row)
            if self.recital or listening:
                self.band_shell(row, dial, listening, now)
            console = (
                studio
                and dial & 3 != 3
                and seat in self.house.people
                and self.studio.at_console(row)
            )
            radio = self.broadcast(seat, row, dial, now, console)
            self.rows[seat] = row
            if self.house.pending:
                self.house.check_freight(self, now)
            private_card = (
                postcard
                and row[5] in (HIDDEN, FLAT)
                and not self.house.visit(seat)
                and (command is None or not command[0])
            )
            self.last[seat] = now
            # A block takes precedence over a recording on the same tick.
            blocking = command is not None and command[0] in (BLOCK, FILE_REPORT)
            if self.sets and (session_action or seat in self.sets.members()):
                # Playing a part never counts as consent to cut a public record.
                self.spent.discard(seat)
                self.offers.pop(seat, None)
            elif not blocking:
                self.cut(row, now)
            zone = row[5]
            # A solo flat still sends a hidden pose. Visitors already use FLAT.
            in_room = zone in (HIDDEN, FLAT) and dial in (ROOM, ROOM | FLORIST)
            gallery_query = command if command and command[:2] == b"\x00\x4c" else None
            layout = (
                in_room and dial == ROOM | FLORIST
                and command is not None and (gallery_query or command == FITTING_QUERY or command[0] == ARRANGE)
                and cue in (None, IDLE) and ticket in (None, OBSERVE)
                and not row[6] & 8
            )
            extra = b""
            if blocking:
                extra = self.house.command(self, seat, command, now, in_room)
                self.offers.pop(seat, None)
            available = not (in_room or tuned or seat in self.billiards.players)
            status = self.concert(row, request, now - self.start, available)
            # A walkable verse is a private audience in the same physical bar.
            # Directed shots still send HIDDEN and cannot expose coordinates.
            groups = {
                member: number
                for number, show in self.shows.items()
                if show.state != BOARDING
                for member in show.members
            }
            # A visit offer must not pull either hand off a live cabinet.
            busy = set(groups).union(self.dreams.active, *(c.roles for c in self.cabinets.values()))
            if self.sets:
                if dial not in (0, 1, BOWER) or machine is not None:
                    self.sets.leave(seat)
                    session_action = 0
                busy.update(self.sets.members())
            if busy:
                command, cue = self.quiet_offers(busy, seat, command, cue)
            # The shared cabinet owns this turn. Credit both partners
            # before building the wallet bytes for this same snapshot.
            glass = b""
            if walk is not None and walking and seat in self.house.people and seat not in groups:
                glass = self.walk.answer(self, seat, row, walk, now)
            else:
                self.walk.leave(seat)
                if walk is not None:
                    glass = club_walk.OFF
            if dream is not None:
                if (
                    authorised and seat in self.house.people
                    and seat not in self.house.pending and seat not in groups
                    and seat not in self.billiards.players
                ):
                    glass = self.dreams.answer(self, seat, dream, now, directory)
                else:
                    self.dreams.leave(seat)
                    glass = club_dreams.OFF
            if machine is not None:
                if (
                    at_glass
                    and seat in self.house.people
                    and seat not in self.house.pending
                    and seat not in groups
                    and seat not in self.billiards.players
                ):
                    glass = selected.answer(self, seat, machine, now)
                else:
                    selected.leave(seat, now)
                    glass = selected.off
            bath_card = (0, SILENCE)
            if baths:
                if (
                    working
                    and seat in self.house.people
                    and seat not in groups
                    and seat not in self.billiards.players
                    and seat not in self.house.pending
                ):
                    bath_card = self.baths.answer(self, seat, command, now)
                else:
                    self.baths.leave(seat)
                if command and command[0] not in (BLOCK, RESTORE, CANCEL):
                    command = NONE
            elif turn:
                command = NONE
            flower_card = (0, SILENCE)
            if florist:
                if (
                    gardening
                    and seat in self.house.people
                    and seat not in self.house.pending
                    and seat not in groups
                    and seat not in self.billiards.players
                ):
                    flower_card = self.florist.answer(self, seat, command, now)
                else:
                    self.florist.drafts.pop(seat, None)
                if command and command[0] not in (BLOCK, RESTORE, CANCEL):
                    command = NONE
            elif cut:
                command = NONE
            if self.tower.booking:
                radio = self.tower.transmit(self, seat, now - self.start, dial, radio)
            if tower:
                tower_card = self.tower.answer(
                    self.house,
                    seat,
                    command,
                    now - self.start,
                    at_desk
                    and seat not in groups
                    and seat not in self.billiards.players,
                )
                # A single physical key cannot also purchase a miniature or
                # accept a gift. Cancellation and privacy controls always work.
                if command and command[0] not in (BLOCK, RESTORE, CANCEL):
                    command = NONE
            if command is not None and not blocking:
                extra = self.house.command(
                    self,
                    seat,
                    command,
                    now,
                    in_room,
                    workshop=(dial == WORKSHOP),
                    booth=booth,
                    page=page,
                    pressings=pressings,
                    layout=layout and seat not in busy and seat not in self.billiards.players,
                )
            # Expire a projection on interruption, even if the interruption
            # was sent on another dial. Keep its last input sequence until
            # cancellation, so a retransmission cannot ring after resume.
            for host, wall in tuple(self.displays.items()):
                current = self.house.visit(host)
                if not current or current.sender != host or current.ticket != wall.visit.ticket:
                    del self.displays[host]
                elif (seat == host or (not self.house.party(current) and seat == current.receiver)) and (
                    gap >= 1.5 or not in_flat(row)
                ):
                    wall.updated, wall.note = -math.inf, 0
            if self.baths.active and self.house.pending:
                for member in self.house.pending:
                    self.baths.leave(member)
            if self.florist.drafts and self.house.pending:
                for member in self.house.pending:
                    self.florist.drafts.pop(member, None)
            if self.tower.attempts and self.house.pending:
                for member in self.house.pending:
                    self.tower.attempts.pop(member, None)
            if cue is not None:
                extra += (
                    EMPTY
                    if seat in groups
                    else self.billiards.exchange(self, seat, cue, now)
                )
            if ticket is not None:
                extra += status
            visit = self.house.visit(seat)
            room = self.house.in_room(self, seat, now) if zone == FLAT else None
            # Older pairs expect their own pose while waiting for the host.
            if (zone == FLAT and not room and visit and not self.house.party(visit)
                    and now < visit.expires and in_flat(row)):
                room = {seat}
            heard = self.footsteps(row, dial, now)
            visible = []
            for number, other in self.rows.items():
                if (
                    other
                    and not self.house.apart(seat, number)
                    and zone != HIDDEN
                    and other[5] == zone
                    and groups.get(seat) == groups.get(number)
                    and (zone != FLAT or number in room)
                    and now - self.last[number] < 1.5
                    and math.dist(row[1:4], other[1:4]) < 58
                ):
                    if number in heard:
                        # Upper three zone bits are outbound only. Keep the
                        # visible row size and legacy listeners unchanged.
                        accent = (heard[number] + 1) << 5
                        other = (*other[:5], STREET | accent, *other[6:])
                    visible.append(ROW.pack(*other))
                    self.house.remember(seat, number, zone, now)
            serial, tracks = self.discs.get(zone, (0, SILENCE))
            flowers = self.tend_garden(row, dial, now)
            if (
                studio
                or self.studio.queued
                or self.studio.live
                or seat in self.studio.monitors
            ):
                # Apply sales and blocks first. A mixed packet may monitor
                # but an explicit cue is the only action that can put a card on air.
                alone = (
                    (command is None or not command[0])
                    and (cue is None or cue == IDLE)
                    and action == OBSERVING
                )
                studio_card, radio = self.studio.exchange(
                    self, seat, dial, now, radio, console, alone
                )
            if baths:
                serial, tracks = bath_card
            elif florist:
                serial, tracks = flower_card
            elif tower:
                serial, tracks = tower_card
            elif pressings is not None:
                serial, tracks = 0, SILENCE
                if pressings and seat in self.house.people:
                    serial, tracks = self.house.pressings(self, seat, now)
            elif studio:
                serial, tracks = studio_card, SILENCE
            elif shell:
                # Resolve visibility after any block or undo in this packet.
                serial, tracks = 0, SILENCE
                if listening and self.recital:
                    maker, tune, downbeat = self.recital
                    if not self.house.apart(seat, maker):
                        serial, tracks = maker, SHELL_CARD.pack(tune, downbeat)
            elif browsing or postcard:
                serial, tracks = 0, SILENCE
                if seat in self.house.people and (booth or private_card):
                    serial, tracks = self.house.song_card(seat, booth or 3, page)
            elif workshop:
                serial, tracks = self.rail(seat)
            elif zone == CONSERVATORY:
                serial = flowers
            elif in_room and command is not None:
                serial, tracks = self.house.room_music(
                    self, seat, now, flowers=dial == ROOM | FLORIST
                )
                if layout:
                    # Each note is six pitches. Use the two spare bits on
                    # the first 16 beats for 6 stops plus the 4B format tag.
                    positions = self.house.layout_card(self, seat, now)
                    word = int.from_bytes(positions, "little") | (0x4B << 24)
                    lead = bytes(
                        note | (((word >> (2 * i)) & 3) << 6)
                        for i, note in enumerate(tracks[:16])
                    )
                    tail = tracks[16:]
                    # Only opted-in receivers read the second half. The
                    # underlying harmony is still the same 16 six-bit chords.
                    if gallery_query and seat not in busy and seat not in self.billiards.players:
                        card = self.gallery(seat, gallery_query, now)
                        tail = bytes(
                            note | (((card >> (2 * i)) & 3) << 6)
                            for i, note in enumerate(tail)
                        )
                    tracks = lead + tail
            elapsed = now - self.start
            # Older receivers retain opening night. A live receiver follows the
            # venue's civil clock, even after a restart or a personal sky tour.
            minute = (1140 + elapsed) % 525600
            outing = b""
            if civil:
                local = self.calendar.local()
                minute = club_calendar.minute_at(local)
                if daily is not None:
                    outing = self.calendar.play(self, seat, daily, local.date(), now)
            board = b""
            if self.chorus:
                board = self.chorus.board(self, seat, social, now)
                insert = self.sets.board(self, seat, session_action, now)
                if extended:
                    flags = board[7] | (128 if seat in self.chorus.next else 0)
                    if orbit_board:
                        opening = club_open.opening(self.orbit, self, seat)
                        if opening:
                            capacity, filled = divmod(opening, 16)
                            flags |= ((capacity - 2) * 4 + filled) << 1
                    board = board[:7] + bytes([flags]) + board[8:] + insert
            book = self.card_book(seat, now) if cards else b""
            # The sixth opening follows the private book in opted-in public
            # sessions only. Keep the 32-byte bill intact for every reader.
            if memory and self.open_house:
                book += bytes([club_open.opening(self.memory, self, seat)])
                if post:
                    book += bytes([club_open.opening(self.post_sort, self, seat)])
                if lift:
                    book += bytes([club_open.opening(self.lift, self, seat)])
                if directory:
                    book += bytes([self.dreams.openings(self.house, seat, now)])
            spark = self.sky_prizes(row, command, groups, now) if avenue else b""
            header = HEADER.pack(
                seat,
                board[4] if board else len(self.rows),
                len(visible),
                zone,
                int(seat in self.spent) | (128 if orbit_query else 0)
                | (64 if road_query else 0) | (32 if avenue_query else 0)
                | (16 if spark else 0) | (8 if card_query else 0) | (4 if memory_query else 0)
                | (2 if parlour_query else 0),
                serial,
                elapsed,
                minute,
                tracks,
                *radio,
            )
            if self.lines.ends:
                self.lines.trim(self, now)
            audio = self.lines.route(self, seat, voice, pcm, now) if voice else b""
            traffic = self.street_fleet(seat, groups, now, avenue, minute) if street_reply else b""
            return header + extra + b"".join(visible) + audio + glass + board + outing + traffic + spark + book


class Player(socketserver.BaseRequestHandler):
    def handle(self):
        club = self.server.club
        conn = self.request
        seat = None
        try:
            conn.settimeout(5)
            conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            # Handshake in the bounded worker, never on the accept thread.
            if self.server.tls:
                conn = self.server.tls.wrap_socket(conn, server_side=True)
            deadline = network_clock() + 5. if club.open_house else None
            challenge = club.house.salt + secrets.token_bytes(24)
            conn.sendall(challenge)
            if not hmac.compare_digest(
                read_exact(conn, 32, deadline), proof(club.code, challenge, b"visitor")
            ):
                return
            if not club.open_house:
                seat = club.join()
            conn.sendall(proof(club.code, challenge, b"band"))
            identity = read_exact(conn, 32, deadline)
            with club.lock:
                fresh = club.house.key(identity) is None
            conn.sendall(bytes([int(fresh)]))
            answer = read_exact(conn, 32, deadline)
            if club.open_house:
                seat = club.join()
            if fresh:
                club.house.enrol(identity, answer)
            with club.lock:
                club.house.register(seat, identity, answer, challenge, created=fresh)
                if not fresh:
                    club.dreams.collect(club.house, seat)
                club.connections[seat] = conn
            conn.settimeout(12)
            live = roads = avenue = cards = memory = post = lift = directory = False
            while True:
                deadline = network_clock() + 12. if club.open_house else None
                packet = read_exact(conn, ROW.size, deadline)
                command = read_exact(conn, ACTION.size, deadline)
                if club.open_house and command[0] == club_voice.VOICE:
                    return
                cue = read_exact(conn, CUE.size, deadline)
                ticket = read_exact(conn, TICKET.size, deadline)
                pcm = (
                    club_voice.read_frame(conn, read_exact)
                    if command[0] == club_voice.VOICE else b""
                )
                social = read_exact(conn, 1, deadline)[0] if club.open_house else 0
                daily = read_exact(conn, 1, deadline)[0] if live else None
                conn.sendall(club.exchange(seat, packet, command, cue, ticket, pcm,
                                           social, daily, roads, avenue, cards, memory, post, lift, directory))
                # Change framing only after replying to the exact capability probe.
                directory = directory or (club.open_house and command == CALL_QUERY)
                lift = lift or directory or command == LIFT_QUERY
                post = post or lift or command == POST_QUERY
                memory = memory or post or command in (MEMORY_QUERY, PARLOUR_QUERY)
                cards = cards or memory or command == CARD_QUERY
                avenue = avenue or cards or command == AVENUE_QUERY
                roads = roads or avenue or command == ROAD_QUERY
                live = live or roads or command == LIVE_QUERY
                del pcm
                time.sleep(0.025)
        except (EOFError, OSError, ValueError):
            pass
        finally:
            if seat is not None:
                club.leave(seat)
            if conn is not self.request:
                conn.close()


class Server(socketserver.ThreadingTCPServer):
    daemon_threads = True
    request_queue_size = 24

    def service_actions(self):
        # The host desk edits the private database locally. Drop only the
        # matching household, even if its client stopped sending heartbeats.
        club = self.club
        closing = []
        with club.lock:
            for cabinet in club.cabinets.values():
                cabinet.prune(club, time.monotonic())
            if club.dreams.active:
                club.dreams.prune(club, time.monotonic())
            if club.walk.active:
                club.walk.prune(club, time.monotonic())
            if club.lines.ends:
                club.lines.trim(club, time.monotonic())
            for seat, conn in list(club.connections.items()):
                if club_desk.suspended(club.house.db, club.house.people[seat]):
                    # On Windows a blocked receive can outlive socket shutdown.
                    # Revoke the seat before waiting for any further input.
                    club.leave(seat)
                    closing.append(conn)
        for conn in closing:
            try:
                conn.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass  # The player already left.
            finally:
                conn.close()

    def process_request(self, request, client_address):
        # Admission runs before ThreadingTCPServer allocates a worker.
        if self.admission and not self.admission.reserve(client_address[0]):
            self.shutdown_request(request)
            return
        try:
            super().process_request(request, client_address)
        except Exception:
            if self.admission:
                self.admission.release(client_address[0])
            raise

    def process_request_thread(self, request, client_address):
        try:
            super().process_request_thread(request, client_address)
        finally:
            if self.admission:
                self.admission.release(client_address[0])

    def __init__(self, club, address="127.0.0.1", port=PORT, *, tls=None):
        ip = ipaddress.IPv4Address(address)
        if not ip.is_private or ip.is_unspecified or ip.is_multicast:
            raise ValueError("Choose the host's private LAN IPv4 address")
        if club.open_house:
            club_open.check_bind(ip, tls)
        elif tls is not None:
            raise ValueError("TLS options require --open-house")
        self.tls = tls
        self.admission = club_open.Admission() if club.open_house else None
        self.club = club
        super().__init__((address, port), Player)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bind", default="127.0.0.1", help="private LAN IPv4")
    parser.add_argument("--records", type=Path, default=Path.home() / "OrisonClub")
    parser.add_argument("--open-house", action="store_true",
                        help="invitation-free local club with separate records")
    parser.add_argument("--cert", type=Path, help="Open House TLS certificate chain")
    parser.add_argument("--key", type=Path, help="Open House TLS private key")
    args = parser.parse_args()
    if not args.open_house and (args.cert or args.key):
        parser.error("--cert and --key require --open-house")
    try:
        tls = club_open.context(args.cert, args.key)
        if args.open_house:
            club_open.check_bind(ipaddress.IPv4Address(args.bind), tls)
    except (ValueError, OSError) as exc:
        parser.error(str(exc))
    club = Club(args.records, open_house=args.open_house)
    with Server(club, args.bind, tls=tls) as server:
        label = "Open House" if club.open_house else f"invitation {club.code}"
        print(f"Orison  /  {args.bind}  /  {label}", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
