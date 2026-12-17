"""Sit In. Six public bandstands, scored on the club's live instrument rows.

All calls run under the club lock. Only a volunteer's original stage mark
is public. Never send a walking trail, individual scores or household keys.
"""

import math
import struct

from club_house import POSE_EPS

VENUES = range(6)
CARD = struct.Struct("<BBBBIfffBBBB")
EMPTY = bytes(CARD.size)
OBSERVE, HOST, JOIN, LEAVE = range(4)
GATHER, PLAY, CURTAIN = range(1, 4)
STALE = 1.5
INVITATION, COUNT_IN, SHOW, BOW = 100, 5, 120, 10
HOLD = 4
REFILL = 20
# Instrument and three eight-step masks, low bit first. Bass and brushes
# establish a pulse even in a duet. Clarinet and bell answer on the gaps.
# Larger bands add short pickups. Swap pairs for seats nine through sixteen
# because the plaza repeats a seat's pitch after the octave.
CHART = (
    (1, 0x11, 0x09, 0x51),
    (3, 0x44, 0x54, 0x24),
    (2, 0x22, 0xA0, 0x82),
    (0, 0x88, 0x02, 0x08),
    (1, 0x40, 0x20, 0x08),
    (3, 0x10, 0x02, 0x41),
    (2, 0x08, 0x40, 0x20),
    (0, 0x02, 0x08, 0x10),
    (2, 0x80, 0x10, 0x04),
    (0, 0x20, 0x01, 0x40),
    (1, 0x04, 0x80, 0x20),
    (3, 0x01, 0x08, 0x02),
    (2, 0x10, 0x04, 0x01),
    (0, 0x40, 0x20, 0x80),
    (1, 0x02, 0x40, 0x04),
    (3, 0x80, 0x01, 0x10),
)


def available(club, seat, now):
    row = club.rows.get(seat)
    return (
        row and row[5] in VENUES and not row[6] & 4
        and now - club.last[seat] < STALE and seat in club.house.people
        and seat not in club.house.pending and seat not in club.billiards.players
        and seat not in club.dreams.active and seat not in club.baths.active
        and seat not in club.florist.drafts and seat not in club.tower.attempts
        and seat not in club.listeners and seat not in club.studio.monitors
        and seat not in club.walk.benches
        and not (club.chorus.phase in (1, 2) and seat in club.chorus.scores)
        and seat not in club.chorus.next
        and all(seat not in machine.roles for machine in club.cabinets.values())
        and all(seat not in show.members for show in club.shows.values())
    )


class Band:
    def __init__(self, point, now):
        self.centre = point
        self.phase = GATHER
        self.end = now + INVITATION
        self.start = None
        self.seats = {}  # Insertion order gives the next leader if someone steps away.
        self.parts = {}
        self.vacancy = None
        self.verse = 0
        self.in_tune = 0
        self.since = None

    def add(self, club, seat, now):
        self.seats[seat] = (club.house.people[seat], now)
        if self.vacancy:
            self.parts[seat] = self.vacancy[1]
            self.vacancy = None
            self.since = None
        elif len(self.seats) == 2:
            self.start = now + COUNT_IN

    def drop(self, seat, lost_at=None):
        if seat not in self.seats:
            return
        del self.seats[seat]
        if self.phase == GATHER and len(self.seats) < 2:
            self.start = None
        if self.phase == PLAY:
            # No hold time carries across a change of personnel.
            self.since = None
            part = self.parts.pop(seat)
            if len(self.seats) == 1:
                if lost_at is None:
                    self.seats.clear()
                else:
                    # One missing connection, one optional substitute. The
                    # show clock keeps running and the survivor keeps playing.
                    self.vacancy = (min(self.end, lost_at + REFILL), part)

    def visible(self, club, seat):
        return all(not club.house.apart(seat, other) for other in self.seats)

    def refresh(self, club, zone, now, caller):
        for seat, (owner, stamp) in tuple(self.seats.items()):
            # The club already refreshed last[caller]. Check the previous
            # heartbeat here too, even if the whole room went silent.
            if (
                now - stamp >= STALE or club.house.people.get(seat) != owner
                or not available(club, seat, now) or club.rows[seat][5] != zone
                or math.dist(club.rows[seat][1:4], self.centre) > 6.8 + POSE_EPS
            ):
                self.drop(seat, now if now - stamp >= STALE else None)
        if self.vacancy and now >= self.vacancy[0]:
            self.seats.clear()
        if caller in self.seats:
            self.seats[caller] = (club.house.people[caller], now)
        # A new block withdraws its author. It can't eject a target
        # from an otherwise healthy group.
        for seat in tuple(self.seats):
            blocked = club.house.blocks.get(seat)
            if blocked and any(owner in blocked for owner, _ in self.seats.values()):
                self.drop(seat)
        if self.phase == GATHER and self.start is not None:
            if now >= self.start:
                self.phase = PLAY
                self.verse = 1
                self.end = self.start + SHOW
                self.parts = dict(zip(self.seats, CHART))
        elif now >= self.end:
            self.seats.clear()

    def listen(self, club, now):
        if self.phase != PLAY:
            return
        self.in_tune = 0
        for seat in self.seats:
            row, part = club.rows[seat], self.parts[seat]
            if (row[6] >> 4, row[7]) == (part[0], part[self.verse]):
                self.in_tune += 1
        if self.vacancy or self.in_tune != len(self.seats):
            self.since = None
        elif self.since is None:
            self.since = now
        elif now - self.since >= HOLD:
            if self.verse == 3:
                self.phase = CURTAIN
                self.end = now + BOW
            else:
                self.verse += 1
                self.since = None
                self.in_tune = 0  # Every part changes on the next verse.

    def card(self, seat, now):
        end = self.start if self.phase == GATHER and self.start is not None else self.end
        if self.vacancy:
            end = self.vacancy[0]
        instrument, mask = 255, 0
        if seat in self.seats:
            if self.phase == GATHER:
                instrument = CHART[list(self.seats).index(seat)][0]
            else:
                part = self.parts[seat]
                instrument, mask = part[0], part[self.verse]
        held = 0 if self.since is None else int(4 * (now - self.since))
        ready = len(self.seats) if self.phase == CURTAIN else self.in_tune
        return CARD.pack(
            self.phase, len(self.seats), math.ceil(end - now), self.verse,
            next(iter(self.seats)), *self.centre, instrument, mask, ready, min(16, held),
        )


class Sessions:
    """One band per venue and one part per person. No persistent award."""

    def __init__(self):
        self.bands = {}
        self.repost = {}

    def members(self):
        return {seat for band in self.bands.values() for seat in band.seats}

    def leave(self, seat, lost_at=None):
        for zone, band in tuple(self.bands.items()):
            band.drop(seat, lost_at)
            if not band.seats:
                del self.bands[zone]

    def apply(self, club, seat, action, now):
        if action == LEAVE:
            self.leave(seat)
            return
        if action not in (HOST, JOIN) or seat in self.members() or not available(club, seat, now):
            return
        row = club.rows[seat]
        zone, point = row[5], row[1:4]
        band = self.bands.get(zone)
        if action == HOST:
            if band:
                return
            self.repost = {k: t for k, t in self.repost.items() if t > now}
            owner = club.house.people[seat]
            if owner in self.repost:
                return
            self.repost[owner] = now + 10
            band = self.bands[zone] = Band(point, now)
        elif (
            not band or (band.phase != GATHER and not band.vacancy)
            or len(band.seats) >= len(CHART)
            or math.dist(point, band.centre) > 6.0 + POSE_EPS or not band.visible(club, seat)
        ):
            return
        band.add(club, seat, now)

    def board(self, club, seat, action, now):
        for zone, band in tuple(self.bands.items()):
            band.refresh(club, zone, now, seat)
            if not band.seats:
                del self.bands[zone]
        self.apply(club, seat, action, now)
        cards = [EMPTY] * len(VENUES)
        for zone, band in self.bands.items():
            band.listen(club, now)
            if band.visible(club, seat):
                cards[zone] = band.card(seat, now)
        return b"".join(cards)
