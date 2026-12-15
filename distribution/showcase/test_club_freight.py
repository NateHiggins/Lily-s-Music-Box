"""Night Freight from ordinary club packets, including concurrent wallets."""

from concurrent.futures import ThreadPoolExecutor
import hashlib
import hmac
import sqlite3
import tempfile
import unittest
from unittest.mock import patch
from typing import NamedTuple

from club_house import (
    ACTION,
    HOME,
    DETAIL,
    FREIGHT,
    FREIGHT_GRACE,
    DISPATCH,
    ACCEPT,
    CANCEL,
    BLOCK,
    BELLS,
    PITCH,
    GIVE,
    BUY,
    STREET,
)
from club_pool import FELT, IDLE
from orison_club import (
    BENCHES,
    CONSERVATORY,
    LUGGAGE,
    HEADER,
    OBSERVE,
    ROW,
    SHOW,
    Club,
)


class Reply(NamedTuple):
    revision: int
    coins: int
    owned: int
    placed: int
    medals: int
    result: int
    direction: int
    step: int
    partner: int
    ticket: int
    kind: int
    ready: int
    counter: int
    badge: int


class FreightTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = folder.name
        self.now = 1000.0
        self.stamp = 200000.0
        for name, clock in [
            ("orison_club.time.monotonic", lambda: self.now),
            ("club_house.time.time", lambda: self.stamp),
        ]:
            timer = patch(name, clock)
            timer.start()
            self.addCleanup(timer.stop)
        self.open_club()
        self.addCleanup(lambda: self.house.db.close())

    def open_club(self):
        self.club = Club(self.folder)
        self.house = self.club.house
        self.a, self.b, self.c = [self.join(n) for n in [1, 2, 3]]

    def join(self, n):
        seat = self.club.join()
        key = bytes([n]) * 32
        identity = hashlib.sha256(key).digest()
        response = (
            hmac.digest(key, b"salt", "sha256") if self.house.key(identity) else key
        )
        self.house.register(seat, identity, response, b"salt")
        return seat

    def packet(
        self,
        seat,
        hall=CONSERVATORY,
        op=0,
        target=0,
        item=0,
        *,
        pos=(0, 3),
        y=-127.0,
        flags=0,
        rev=None
    ):
        row = ROW.pack(0, pos[0], y, pos[1], 0, hall, flags, 0, 255, 0, 0, 0, 0)
        rev = self.house.stats(seat)[0] if rev is None else rev
        data = self.club.exchange(
            seat, row, ACTION.pack(op, item, rev, target), IDLE, OBSERVE
        )
        head = HEADER.unpack_from(data)
        self.assertEqual(
            len(data),
            HEADER.size
            + HOME.size
            + DETAIL.size
            + FELT.size
            + SHOW.size
            + ROW.size * head[2],
        )
        return Reply(
            *HOME.unpack_from(data, HEADER.size),
            *DETAIL.unpack_from(data, HEADER.size + HOME.size)
        )

    def invite(self, hall=CONSERVATORY):
        self.packet(self.b, hall)
        offer = self.packet(self.a, hall, FREIGHT, self.b, 5)
        self.assertEqual(
            (offer.result, offer.direction, offer.partner, offer.kind),
            (1, 1, self.b, FREIGHT),
        )
        self.assertEqual(
            (offer.step, offer.ready, offer.badge), (0, 0, int(hall == LUGGAGE))
        )
        self.assertIn(offer.counter, range(3))
        self.assertTrue(offer.ticket)
        self.assertEqual(self.house.pending[self.a].expires, self.now + 20)
        seen = self.packet(self.b, hall)
        self.assertEqual(
            (seen.ticket, seen.direction, seen.partner, seen.counter),
            (offer.ticket, 2, self.a, offer.counter),
        )
        return offer

    def start(self, hall=CONSERVATORY):
        offer = self.invite(hall)
        self.gardener, self.porter = (
            (self.a, self.b) if hall == CONSERVATORY else (self.b, self.a)
        )
        job = self.packet(self.b, hall, ACCEPT, offer.ticket)
        self.assertEqual(
            (job.result, job.kind, job.ready, job.step), (1, DISPATCH, 0, 0)
        )
        self.assertEqual((job.badge, job.counter), (offer.badge, offer.counter))
        self.assertNotEqual(job.ticket, offer.ticket)
        self.assertEqual(self.house.pending[self.a].expires, self.now + 180)
        self.assertFalse(self.packet(self.b, STREET).ready)
        other = LUGGAGE if hall == CONSERVATORY else CONSERVATORY
        self.assertTrue(self.packet(self.b, other).ready)
        self.assertTrue(self.packet(self.a, hall).ready)
        return job

    def step(self, job, **options):
        seat, zone = (
            (self.porter, LUGGAGE) if job.step % 2 else (self.gardener, CONSERVATORY)
        )
        return self.packet(
            seat,
            zone,
            DISPATCH,
            job.ticket,
            job.counter,
            pos=BENCHES[job.counter],
            **options
        )

    def finish(self, hall):
        job = self.start(hall)
        orders, tickets = [], set()
        for step in range(6):
            self.assertEqual(job.step, step)
            self.assertNotIn(job.ticket, tickets)
            tickets.add(job.ticket)
            orders.append(job.counter)
            previous, job = job, self.step(job)
            self.assertEqual(job.result, 1)
            if step < 5:
                self.assertEqual((job.kind, job.ready, job.coins), (DISPATCH, 1, 4))
                self.assertEqual(job.badge, int(hall == LUGGAGE))
                self.assertEqual(self.step(previous).result, 2)
        self.assertEqual(sorted(orders[::2]), [0, 1, 2])
        self.assertEqual(orders[::2], orders[1::2])
        self.assertEqual((job.direction, job.kind, job.badge, job.coins), (0, 0, 3, 6))
        self.assertEqual(self.packet(self.gardener).badge, 3)
        self.assertFalse(self.house.pending)
        self.assertEqual(self.step(previous).result, 22)
        for n in self.a, self.b:
            self.assertEqual(self.house.stats(n)[1:], (6, 0, 0, 128))
            self.assertEqual(self.packet(n).badge, 0)

    def test_both_directions_and_replay(self):
        self.finish(LUGGAGE)

    def test_restart_cooldown_and_second_shift(self):
        self.finish(CONSERVATORY)
        self.house.db.close()
        self.open_club()
        self.stamp += 299.99
        self.packet(self.c)
        for seat in self.a, self.b:
            p = self.packet(seat, CONSERVATORY, FREIGHT, self.c)
            self.assertEqual((p.result, p.coins, p.medals, p.badge), (21, 6, 128, 0))
            self.assertEqual(
                self.packet(self.c, CONSERVATORY, FREIGHT, seat).result, 21
            )
        self.stamp += 0.01
        job = self.start()
        for _ in range(6):
            job = self.step(job)
        self.assertEqual((job.coins, job.medals, job.badge), (8, 128, 3))
        self.assertEqual(
            self.house.db.execute("SELECT sum(shifts) FROM freight_shift").fetchone()[
                0
            ],
            4,
        )

    def test_invite_pair_range_hall_pause_and_decline(self):
        for hall, target_hall, pos, flags in [
            (STREET, STREET, (0, 3), 0),
            (CONSERVATORY, LUGGAGE, (0, 3), 0),
            (LUGGAGE, LUGGAGE, (0, -2), 0),
            (CONSERVATORY, CONSERVATORY, (0, 3), 4),
        ]:
            self.packet(self.b, target_hall, pos=pos, flags=flags)
            self.assertEqual(self.packet(self.a, hall, FREIGHT, self.b).result, 20)
        offer = self.invite()
        self.assertEqual(
            self.packet(self.a, CONSERVATORY, ACCEPT, offer.ticket).result, 22
        )
        self.assertEqual(self.packet(self.c, CONSERVATORY, FREIGHT, self.b).result, 20)
        self.assertEqual(
            self.packet(self.b, CONSERVATORY, CANCEL, offer.ticket).result, 1
        )
        self.assertNotEqual(
            self.packet(self.b, CONSERVATORY, ACCEPT, offer.ticket).result, 1
        )
        self.invite()
        self.packet(self.a, pos=(0, -2))
        self.assertFalse(self.house.pending)

    def test_correct_actor_halls_physical_counter_and_ticket(self):
        job = self.start()
        i = job.counter
        other = (i + 1) % 3
        for seat, hall, counter, pos, height in [
            (self.b, LUGGAGE, i, BENCHES[i], -127),
            (self.a, CONSERVATORY, other, BENCHES[other], -127),
            (self.a, CONSERVATORY, i, BENCHES[other], -127),
            (self.a, CONSERVATORY, i, (0, 4), -127),
            (self.a, CONSERVATORY, i, BENCHES[i], -126),
            (self.c, CONSERVATORY, i, BENCHES[i], -127),
            (self.a, CONSERVATORY, 255, BENCHES[i], -127),
        ]:
            self.assertEqual(
                self.packet(
                    seat, hall, DISPATCH, job.ticket, counter, pos=pos, y=height
                ).result,
                22,
            )
        self.assertEqual(self.packet(self.a, CONSERVATORY, CANCEL, 0).result, 2)
        self.assertEqual(self.step(job, rev=0).result, 2)
        for wrong in [STREET, CONSERVATORY]:
            self.assertFalse(self.packet(self.b, wrong).ready)
            move = self.step(job)
            self.assertEqual((move.result, move.ready, move.step), (22, 0, 0))
        self.packet(self.b, LUGGAGE)
        self.assertEqual(self.step(job).step, 1)

    def test_between_neighbouring_benches_aim_can_select_the_farther_one(self):
        # Near the southern counter, facing north along the row of flower beds.
        pos = (self.a, -1.75, -127, 0.55)
        self.assertTrue(self.house.reaches_counter((*pos, 0), 1))
        self.assertFalse(self.house.reaches_counter((*pos, 3.14), 1))

    def test_independent_pairs_and_an_in_flight_cancel(self):
        d = self.join(4)
        first = self.start()
        self.packet(d)
        other = self.packet(self.c, CONSERVATORY, FREIGHT, d)
        second = self.packet(d, CONSERVATORY, ACCEPT, other.ticket)
        self.assertEqual(second.kind, DISPATCH)
        self.assertTrue(self.packet(d, LUGGAGE).ready)
        moved = self.step(first)
        late = self.packet(self.b, LUGGAGE, CANCEL, first.ticket)
        self.assertEqual((late.result, late.ticket), (2, moved.ticket))
        self.assertEqual(self.packet(self.b, LUGGAGE, CANCEL, moved.ticket).result, 1)
        self.assertEqual(set(self.house.pending), {self.c, d})
        move = self.packet(
            self.c,
            CONSERVATORY,
            DISPATCH,
            second.ticket,
            second.counter,
            pos=BENCHES[second.counter],
        )
        self.assertEqual((move.result, move.step), (1, 1))

    def test_abort_when_paused_outside_blocked_or_disconnected(self):
        for hall, flags in [(CONSERVATORY, 4), (0, 0), (3, 0), (4, 0), (255, 0)]:
            self.start()
            self.packet(self.a, hall, flags=flags)
            self.assertFalse(self.house.pending)
        self.start()
        self.club.leave(self.b)
        self.assertFalse(self.house.pending)
        self.b = self.join(2)
        self.start()
        self.assertEqual(self.packet(self.b, LUGGAGE, BLOCK, self.a).result, 9)
        self.assertFalse(self.house.pending)
        self.packet(self.a)
        self.assertEqual(self.packet(self.b, CONSERVATORY, FREIGHT, self.a).result, 20)
        for n in self.a, self.b:
            self.assertEqual(self.house.stats(n)[1], 4)

    def test_short_frame_stall_keeps_consent_but_freezes_stale_handoffs(self):
        offer = self.invite()
        self.now += 1.407  # measured gap on first offer with two rendered cities
        self.assertEqual(self.packet(self.a).kind, FREIGHT)
        self.now += 1.7
        declined = self.packet(self.b, CONSERVATORY, ACCEPT, offer.ticket)
        self.assertEqual((declined.kind, declined.result), (FREIGHT, 22))
        self.packet(self.a)
        job = self.packet(self.b, CONSERVATORY, ACCEPT, offer.ticket)
        self.assertEqual(job.kind, DISPATCH)
        self.packet(self.b, LUGGAGE)
        self.gardener, self.porter = self.a, self.b
        self.now += 2.0
        wait = self.step(job)
        self.assertEqual((wait.result, wait.ready, wait.ticket), (22, 0, job.ticket))
        self.packet(self.b, LUGGAGE)
        self.assertEqual(self.step(job).step, 1)

    def test_deadline_and_stalled_reconnect(self):
        for active in False, True:
            if active:
                self.start()
            else:
                self.invite()
            self.now += 180 if active else 20
            self.club.last.update({self.a: self.now, self.b: self.now})
            self.packet(self.a)
            self.assertFalse(self.house.pending)
        job = self.start()
        self.now += FREIGHT_GRACE
        self.club.last[self.b] = self.now
        self.assertEqual(self.step(job).result, 22)
        self.assertFalse(self.house.pending)

    def test_accepted_job_excludes_other_claims_and_cancellation_is_private(self):
        job = self.start()
        for op in [BUY, PITCH, GIVE, BELLS, ACCEPT]:
            self.assertNotEqual(
                self.packet(self.a, CONSERVATORY, op, job.ticket).result, 1
            )
        self.assertEqual(self.packet(self.c, CONSERVATORY, GIVE, self.a).result, 4)
        self.assertEqual(
            self.packet(self.a, CONSERVATORY, CANCEL, job.ticket).result, 1
        )
        self.assertFalse(self.house.pending)
        self.assertFalse(self.packet(self.b, LUGGAGE).badge)
        self.assertEqual(self.house.stats(self.a)[1:3], (4, 0))

    def test_full_purse_before_invite_or_late_in_shift(self):
        with self.house.db:
            self.house.db.execute("UPDATE resident SET pennies=240")
        self.packet(self.b)
        self.assertEqual(self.packet(self.a, CONSERVATORY, FREIGHT, self.b).result, 14)
        with self.house.db:
            self.house.db.execute("UPDATE resident SET pennies=239")
        job = self.start()
        for _ in range(5):
            job = self.step(job)
        self.house.royalty([self.a], 6)
        self.assertEqual(self.step(job).result, 14)
        self.assertFalse(self.house.pending)
        self.assertEqual(self.house.stats(self.a)[1:], (241, 0, 0, 64))
        self.assertEqual(self.house.stats(self.b)[1:], (239, 0, 0, 0))

    def test_payment_rollback_then_racing_final_packets(self):
        job = self.start()
        for _ in range(5):
            job = self.step(job)
        self.house.db.execute("""CREATE TRIGGER refuse BEFORE INSERT ON freight_shift
            WHEN (SELECT count(*) FROM freight_shift)>0
            BEGIN SELECT RAISE(ABORT,'test'); END""")
        with self.assertRaises(sqlite3.IntegrityError):
            self.step(job)
        for n in self.a, self.b:
            self.assertEqual(self.house.stats(n)[1:], (4, 0, 0, 0))
        self.assertFalse(self.house.freight_paid)
        self.assertFalse(
            self.house.db.execute("SELECT * FROM freight_shift").fetchall()
        )
        self.house.db.execute("DROP TRIGGER refuse")
        rev = self.house.stats(self.b)[0]
        with ThreadPoolExecutor(max_workers=2) as pool:
            result = list(pool.map(lambda _: self.step(job, rev=rev), range(2)))
        self.assertEqual(sorted(r.result for r in result), [1, 2])
        self.assertEqual(sorted(r.badge for r in result), [0, 3])
        self.assertEqual(self.house.stats(self.b)[1], 6)
        self.assertEqual(self.house.stats(self.a)[1], 6)
