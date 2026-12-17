"""Play all six Orison calls on isolated TCP sockets. Only the club clock is stepped."""
from concurrent.futures import ThreadPoolExecutor
import struct
import threading
import time
from typing import NamedTuple
import unittest

from club_house import ACTION, BLOCK, BUY, STREET
from club_pool import CUE
import test_club_wyrm as glass

# Independently parse what a game receives. No answers or player identifiers.
CALL, ROOM = 41, 253
HELPER, HOLD, STRIKE, PAUSE, ASK = 8, 16, 32, 64, 128
DONE, PAUSED = 4, 8
APARTMENTS = ((1, -3), (3, -3), (1, 3), (4, 3), (2, 3), (5, 3))
WIRE = struct.Struct("<I8Bfff")


class Frame(NamedTuple):
    generation: int
    case: int
    ready: int
    lead: int
    role: int
    count: int
    flags: int
    paid: int
    reserved: int
    age: float
    dial: float
    progress: float


OFF = Frame(*WIRE.unpack(bytes(24)))


class Caller(glass.CabinetClient):
    def other_response(self, op, take):
        if op == CALL:
            return Frame(*take(WIRE))

    def call(self, selector, generation=0, seq=1, **pose):
        floor, x = APARTMENTS[(selector & 7) % 6]
        here = dict(zone=ROOM, x=x, y=-84 + floor * 3.4 + .02, z=-5.)
        return self.exchange(ACTION.pack(CALL, selector, generation, seq), **(here | pose))

    def delivery(self, number, generation=0, **pose):
        return self.call(112 | number, generation, 0, **pose)

    def join(self, number, helper=False):
        self.selector = number | (HELPER if helper else 0)
        self.seq = 1
        self.frame = self.call(self.selector | ASK)
        return self.frame

    def poll(self, action=0):
        self.seq += 1
        self.frame = self.call(self.selector | action, self.frame.generation, self.seq)
        return self.frame

    def tap(self):
        self.poll(STRIKE | HOLD)
        return self.poll()


class DreamTests(glass.ClubSockets, unittest.TestCase):
    client = Caller

    @staticmethod
    def receipt(number, generation):
        return OFF._replace(generation=generation, case=number, ready=3, flags=DONE, reserved=1)

    def pair(self, number, helper=None):
        waiting = self.a.join(number, helper == 0)
        self.assertEqual((waiting.ready, waiting.role, waiting.case), (1, 0, number))
        self.assertTrue(waiting.generation)
        joined = self.b.join(number, helper == 1)
        self.assertEqual((joined.ready, joined.role, joined.case), (3, 1, number))
        self.assertNotEqual(joined.generation, waiting.generation)
        self.assertEqual(self.a.poll(), joined._replace(role=0))
        self.assertEqual(joined.lead, number % 2 if helper is None else 1 - helper)
        self.assertEqual((joined.count, joined.paid, joined.reserved), (0, 0, 0))
        self.assertLess(joined.age, 0)
        self.lead = (self.a, self.b)[joined.lead]
        self.mate = (self.b, self.a)[joined.lead]
        self.assertEqual(self.lead.tap().count, 0)  # A press during the count-in is lost.
        self.until(lambda f: f.age >= 0)

    def step(self, main=0, support=0, dt=.15):
        self.clock.now += dt
        self.lead.poll(main)
        current = self.mate.poll(support)
        self.assertEqual(current.ready, 3)
        self.assertEqual(current.reserved, 0)
        return current

    def until(self, condition, main=0, support=0):
        for _ in range(42):
            frame = self.step(main, support)
            if condition(frame):
                return frame
        self.fail(f"Unreached cue at {frame}")

    def perform(self, number):
        if number == 0:
            self.assertEqual(self.lead.tap().count, 0)  # Unsupported clock.
            self.mate.poll(HOLD | STRIKE)
            for mark in range(3):
                self.until(lambda f: f.age >= .84 * mark, support=HOLD)
                self.assertEqual(self.lead.tap().count, mark + 1)
            self.assertFalse(self.step(support=HOLD).progress)
            self.mate.poll()
            self.until(lambda f: f.flags & DONE)
        elif number == 1:
            self.assertEqual(self.lead.tap().count, 0)  # No fold.
            for crossing in range(2):
                self.mate.tap()
                self.until(lambda f: .15 < f.progress < .8)
                self.assertEqual(self.lead.tap().count, crossing + 1)
        elif number == 2:
            self.lead.poll(HOLD | STRIKE)
            self.until(lambda f: f.dial > .59, main=HOLD)
            self.lead.poll()
            self.mate.poll(HOLD | STRIKE)
            self.until(lambda f: f.dial < .41, support=HOLD)
            self.lead.poll(HOLD | STRIKE)
            self.until(lambda f: f.flags & DONE, main=HOLD, support=HOLD)
        elif number == 3:
            self.until(lambda f: .38 < f.dial < .62)
            self.assertEqual(self.lead.tap().count, 1)
            self.mate.poll(HOLD | STRIKE)
            self.until(lambda f: f.flags & DONE, support=HOLD)
        elif number == 4:
            for shard in range(3):
                self.until(lambda f: .39 < f.dial < .61)
                self.mate.poll(HOLD | STRIKE)
                self.until(lambda f: .61 < f.progress < .85, support=HOLD)
                self.assertEqual(self.lead.tap().count, shard + 1)
                self.mate.poll()
        else:
            self.lead.tap()
            self.until(lambda f: f.count == 0)  # An unpaired exposure expires.
            self.assertFalse(self.mate.tap().flags & DONE)
            self.assertTrue(self.lead.tap().flags & DONE)

    def test_six_calls_unequal_histories_and_private_return(self):
        outsider = self.connect(3)
        for case in range(6):
            with self.subTest(case=case):
                self.pair(case, helper=0 if case < 3 else None)
                # Even a client with the generation cannot observe or contribute.
                self.assertEqual(outsider.call(case | STRIKE, self.a.frame.generation, 12), OFF)
                outsider.ordinary()
                self.assertFalse(set(outsider.rows) & {self.a.seat, self.b.seat})
                self.assertFalse(self.a.rows or self.b.rows)
                with self.server.club.lock:
                    for caller in (self.a, self.b):
                        row = self.server.club.rows[caller.seat]
                        self.assertEqual(row[1:6], (0., 0., 0., 0., 255))
                self.perform(case)
                final = self.a.poll()
                self.assertTrue(final.flags & DONE)
                self.assertEqual(final.paid, 3)
                self.a.ordinary()  # Leave to answer privately before the other player polls.
                self.assertEqual(self.b.poll(), final._replace(role=1))
                self.b.ordinary()
                self.assertEqual((self.a.coins, self.b.coins), (7 + 3 * case,) * 2)
                receipt = self.receipt(case, final.generation)
                self.assertEqual(self.a.delivery(case), OFF if case < 3 else receipt)
                self.assertEqual(self.b.delivery(case), receipt)
        outsider.ordinary()
        self.assertEqual(outsider.coins, 4)

    def test_reject_mixed_controls_and_wrong_location(self):
        for change in (dict(zone=STREET), dict(zone=255), dict(x=3), dict(y=-84),
                       dict(z=-1), dict(z=-12), dict(dial=1), dict(flags=8),
                       dict(x=-.35), dict(y=-79.1), dict(z=-2.1), dict(z=-7.55),
                       dict(cue=CUE.pack(1, 2, 0, 0, 0., 0., 0)),
                       dict(ticket=glass.host.TICKET.pack(glass.host.JOIN, 0, 0, 0))):
            with self.subTest(change=change):
                self.assertEqual(self.a.call(ASK, **change), OFF)
        for selector, gen, sequence in ((6 | ASK, 0, 1), (ASK, 7, 1), (ASK, 0, 0), (0, 0, 1)):
            self.assertEqual(self.a.call(selector, gen, sequence), OFF)
        first = self.a.join(0)
        self.assertEqual(first.ready, 1)
        self.assertEqual(self.b.join(1).ready, 1)
        self.assertEqual(self.a.poll().ready, 1)

    def test_two_helpers_wait_for_separate_partners(self):
        c, d = self.connect(3), self.connect(4)
        self.assertEqual(self.a.join(0, True).ready, 1)
        self.clock.now += .1
        self.assertEqual(self.b.join(0, True).ready, 1)
        self.assertEqual(c.join(0).lead, 1)
        self.assertEqual(self.a.poll().generation, c.frame.generation)
        self.assertEqual(self.b.poll().ready, 1)
        self.assertEqual(d.join(0).lead, 1)
        self.assertEqual(self.b.poll().generation, d.frame.generation)
        self.assertNotEqual(c.frame.generation, d.frame.generation)
        c.ordinary()
        self.assertEqual(self.a.poll(), OFF)
        self.assertEqual(self.b.poll().ready, 3)

    def test_blocked_pair_cannot_match_and_a_partner_can_withdraw(self):
        self.a.ordinary(ACTION.pack(BLOCK, 0, 0, self.b.seat))
        self.assertEqual(self.a.result, 9)
        self.assertEqual(self.a.join(3).ready, 1)
        self.assertEqual(self.b.join(3).ready, 1)
        c = self.connect(3)
        self.assertEqual(c.join(3, True).ready, 3)
        self.assertEqual(self.a.poll().generation, c.frame.generation)
        c.ordinary()
        self.assertEqual(self.a.poll(), OFF)
        self.assertEqual(self.b.poll().ready, 1)
        self.assertEqual((self.a.coins, c.coins), (4, 4))

    def test_replayed_strike_cannot_expose_the_second_photo(self):
        self.pair(5)
        first = self.a.tap()
        self.assertEqual(first.count, 1)
        for sequence in (self.b.seq, self.b.seq - 1):
            self.b.call(5 | HOLD | STRIKE, first.generation, sequence)
            self.assertFalse(self.a.poll().flags & DONE)
        self.assertEqual((self.a.coins, self.b.coins), (4, 4))
        self.assertTrue(self.b.tap().flags & DONE)

    def test_explicit_pause_and_silent_line_freeze_without_phantom_holds(self):
        self.pair(2, helper=1)
        self.lead.poll(HOLD | STRIKE)
        self.until(lambda f: f.dial > .39, main=HOLD)
        suspended = self.mate.poll(PAUSE)
        for _ in range(14):
            current = self.step(support=PAUSE, dt=.4)
            self.assertEqual(current.flags & PAUSED, PAUSED)
            self.assertEqual((current.age, current.dial), (suspended.age, suspended.dial))
        self.mate.poll()
        self.lead.poll()
        self.assertEqual(self.step().flags & 3, 0)
        self.mate.poll(STRIKE | HOLD)
        self.clock.now += .8
        stalled = self.lead.poll()
        self.assertTrue(stalled.flags & PAUSED)
        self.assertEqual(stalled.flags & 3, 0)
        self.clock.now += .8
        self.assertEqual(self.lead.poll().age, stalled.age)
        self.clock.now += 5.1
        self.assertEqual(self.lead.poll(), OFF)
        self.assertEqual(self.mate.poll(), OFF)
        self.assertEqual((self.a.coins, self.b.coins), (4, 4))

    def test_active_wait_expires_even_with_heartbeats(self):
        self.assertEqual(self.a.join(3).ready, 1)
        for _ in range(44):
            self.clock.now += .45
            self.assertEqual(self.a.poll().ready, 1)
        self.clock.now += .25
        self.assertEqual(self.a.poll(), OFF)
        self.assertEqual(self.b.join(3).ready, 1)

    def disconnect(self, caller):
        caller.sock.close()
        deadline = time.monotonic() + 3.
        while time.monotonic() < deadline:
            with self.server.club.lock:
                if caller.seat not in self.server.club.rows:
                    return
            time.sleep(.01)
        self.fail("Call still registered after disconnect")

    def test_disconnect_before_and_after_payment_and_rejoin(self):
        self.pair(5)
        old = self.a.frame.generation
        self.a.tap()
        self.disconnect(self.a)
        self.assertEqual(self.b.poll(), OFF)
        self.a = self.connect(1, returning=True)
        self.assertEqual(self.a.delivery(5), OFF)
        self.assertEqual(self.b.delivery(5), OFF)
        self.assertEqual(self.a.call(5 | STRIKE, old, 60), OFF)
        self.assertEqual(self.a.coins, 4)
        self.pair(5)
        self.assertNotEqual(old, self.a.frame.generation)
        self.a.tap()
        self.assertTrue(self.b.tap().flags & DONE)
        original_token = self.b.frame.generation
        self.disconnect(self.b)
        self.assertEqual(self.a.poll().paid, 3)
        self.a.ordinary()
        self.b = self.connect(2, returning=True)
        self.assertEqual((self.a.coins, self.b.coins), (7, 7))
        original = self.a.revision, self.b.revision
        self.pair(5, helper=1)
        self.a.tap()
        self.assertTrue(self.b.tap().flags & DONE)
        self.assertEqual((self.a.poll().paid, self.b.poll().paid), (0, 0))
        self.assertEqual((self.a.revision, self.b.revision), original)
        # Helping on a later call neither grants a result nor overwrites an older one.
        self.assertEqual(self.b.delivery(5), self.receipt(5, original_token))
        self.assertEqual(self.a.delivery(5, original_token), self.receipt(5, self.a.frame.generation))
        self.assertEqual((self.a.coins, self.b.coins), (7, 7))

    def restart(self):
        self.disconnect(self.a)
        self.disconnect(self.b)
        previous = self.server
        previous.shutdown()
        previous.server_close()
        previous.club.house.db.close()
        # Reopen the same records with a fresh server and invitation.
        club = glass.host.Club(previous.club.path)
        self.addCleanup(club.house.db.close)
        self.server = glass.host.Server(club, "127.0.0.1", 0)
        self.server.daemon_threads = False
        self.addCleanup(self.server.server_close)
        worker = threading.Thread(target=self.server.serve_forever, args=(.02,))
        worker.start()
        self.addCleanup(worker.join)
        self.addCleanup(self.server.shutdown)
        self.a, self.b = self.connect(1, returning=True), self.connect(2, returning=True)

    def test_server_restart_keeps_payments_and_drops_unfinished_calls(self):
        self.pair(5)
        self.a.tap()
        self.b.tap()
        self.a.ordinary()
        self.b.ordinary()
        unclaimed = self.a.join(1)
        self.assertEqual(unclaimed.ready, 1)
        self.restart()
        self.assertEqual(self.a.delivery(1), OFF)
        self.assertEqual((self.a.coins, self.b.coins), (7, 7))
        self.assertEqual(self.a.call(1, unclaimed.generation, 2), OFF)
        self.pair(5)
        self.a.tap()
        self.assertTrue(self.b.tap().flags & DONE)
        self.assertEqual((self.a.poll().paid, self.b.poll().paid), (0, 0))
        self.assertEqual((self.a.coins, self.b.coins), (7, 7))

    def test_private_result_survives_missed_final_frame_restart_and_stale_ack(self):
        self.pair(5)
        token = self.a.tap().generation
        self.assertEqual(self.a.delivery(5), OFF)
        self.assertTrue(self.b.tap().flags & DONE)
        self.assertFalse(self.a.frame.flags & DONE)  # Goes offline before the final poll.
        self.restart()
        previous = self.receipt(5, token)
        self.assertEqual(self.a.delivery(5), previous)
        self.assertEqual(self.a.delivery(5, token - 1), previous)
        self.assertEqual(self.a.delivery(5, token), OFF)
        self.assertEqual(self.a.delivery(5, token), OFF)
        self.assertEqual(self.b.delivery(5), previous)
        self.assertEqual(self.b.delivery(5, token), OFF)
        self.restart()
        self.assertEqual(self.a.delivery(5), OFF)
        self.assertEqual(self.b.delivery(5), OFF)
        self.pair(5, helper=1)
        fresh = self.a.tap().generation
        self.assertNotEqual(fresh, token)
        self.assertTrue(self.b.tap().flags & DONE)
        self.assertEqual(self.b.delivery(5), OFF)
        self.assertEqual(self.a.delivery(5, token), self.receipt(5, fresh))
        self.assertEqual(self.a.delivery(5, fresh), OFF)
        self.assertEqual(self.a.delivery(5), OFF)
        self.assertEqual((self.a.coins, self.b.coins), (7, 7))

    def test_delivery_requires_own_phone_and_exact_controls_even_after_block(self):
        self.pair(5)
        token = self.a.tap().generation
        self.b.tap()
        self.a.ordinary(ACTION.pack(BLOCK, 0, 0, self.b.seat))
        self.assertEqual(self.a.result, 9)
        stranger = self.connect(3)
        self.assertEqual(stranger.delivery(5), OFF)
        self.assertEqual(stranger.delivery(5, token), OFF)
        for pose in (dict(zone=STREET), dict(x=-3), dict(z=-1), dict(dial=1),
                     dict(ticket=glass.host.TICKET.pack(glass.host.JOIN, 0, 0, 0))):
            with self.subTest(pose=pose):
                self.assertEqual(self.a.delivery(5, **pose), OFF)
                self.assertEqual(self.a.delivery(5, token, **pose), OFF)
        self.assertEqual(self.a.delivery(4, token), OFF)
        for bits in (HELPER | 112, ASK | 112, HOLD | STRIKE, PAUSE, 0):
            self.assertEqual(self.a.call(bits | 5, token, 0), OFF)
        self.assertEqual(self.a.call(112 | 5, token, 1), OFF)
        self.assertEqual(self.a.delivery(5), self.receipt(5, token))
        self.assertEqual(self.a.delivery(5, token), OFF)
        self.assertEqual(self.b.delivery(5), self.receipt(5, token))
        self.assertEqual(self.b.delivery(5, token), OFF)

    def test_failed_durable_writes_do_not_report_completion_or_ack(self):
        club = self.server.club
        with club.lock, club.house.db as db:
            db.execute(
                "CREATE TRIGGER interrupt_call BEFORE INSERT ON dream_delivery "
                "WHEN (SELECT COUNT(*) FROM dream_delivery)=1 "
                "BEGIN SELECT RAISE(ABORT,'second delivery failed'); END"
            )
        self.pair(5)
        self.a.tap()
        self.assertEqual(self.b.poll(STRIKE | HOLD), OFF)
        self.assertEqual(self.a.poll(), OFF)
        self.assertEqual(self.a.delivery(5), OFF)
        self.assertEqual(self.b.delivery(5), OFF)
        self.assertEqual((self.a.coins, self.b.coins), (4, 4))
        with club.lock, club.house.db as db:
            self.assertEqual(db.execute("SELECT COUNT(*) FROM dream_prize").fetchone(), (0,))
            db.execute("DROP TRIGGER interrupt_call")
        self.pair(5)
        token = self.a.tap().generation
        self.assertTrue(self.b.tap().flags & DONE)
        self.assertEqual(self.a.poll().paid, 3)
        self.assertEqual((self.a.coins, self.b.coins), (7, 7))
        with club.lock, club.house.db as db:
            db.execute(
                "CREATE TRIGGER interrupt_ack BEFORE UPDATE ON dream_delivery "
                "BEGIN SELECT RAISE(ABORT,'ack failed'); END"
            )
        self.assertEqual(self.a.delivery(5, token), self.receipt(5, token))
        with club.lock, club.house.db as db:
            db.execute("DROP TRIGGER interrupt_ack")
        self.assertEqual(self.a.delivery(5), self.receipt(5, token))
        self.assertEqual(self.a.delivery(5, token), OFF)
        self.assertEqual(self.b.delivery(5), self.receipt(5, token))

    def test_waiting_generation_cannot_steer_the_duet(self):
        pending = self.a.join(5)
        playing = self.b.join(5)
        self.assertNotEqual(pending.generation, playing.generation)
        # The first poll in flight at pairing may obtain the new number once.
        accepted = self.a.poll(STRIKE | HOLD)
        self.assertEqual(accepted.generation, playing.generation)
        self.assertEqual((accepted.flags, accepted.count), (0, 0))
        for _ in range(10):
            self.clock.now += .15
            self.a.poll()
            self.b.poll()
        self.assertGreater(self.a.frame.age, 0)
        self.assertEqual(self.a.call(5 | STRIKE, pending.generation, 100), OFF)
        self.assertEqual(self.b.tap().count, 2)
        self.assertFalse(self.a.poll().flags & DONE)
        # Move across the hall before the second exposure.
        self.assertEqual(self.a.call(5 | STRIKE, playing.generation, 101, x=-3), OFF)
        self.assertEqual(self.b.poll(), OFF)
        self.assertEqual((self.a.coins, self.b.coins), (4, 4))

    def test_wallet_cap_and_individual_eligibility(self):
        club = self.server.club
        with club.lock, club.house.db as db:
            db.executemany("UPDATE resident SET pennies=? WHERE id=?",
                           [(239, club.house.people[self.a.seat]), (240, club.house.people[self.b.seat])])
        self.pair(5)
        self.a.tap()
        self.b.tap()
        self.assertEqual((self.a.poll().paid, self.b.poll().paid), (1, 0))
        self.assertEqual(self.b.delivery(5), self.receipt(5, self.b.frame.generation))
        self.assertEqual((self.a.coins, self.b.coins), (240, 240))
        self.a.ordinary()
        self.b.ordinary(ACTION.pack(BUY, 0, self.b.revision, 0))
        self.assertEqual(self.b.coins, 238)
        self.pair(5)
        self.a.tap()
        self.b.tap()
        self.assertEqual((self.a.poll().paid, self.b.poll().paid), (0, 2))
        self.assertEqual((self.a.coins, self.b.coins), (240, 240))

    def test_return_collects_only_unpaid_pennies_without_replaying_a_case(self):
        club = self.server.club
        with club.lock, club.house.db as db:
            db.executemany("UPDATE resident SET pennies=? WHERE id=?",
                           [(239, club.house.people[self.a.seat]), (240, club.house.people[self.b.seat])])
        self.pair(5, helper=1)
        token = self.a.tap().generation
        self.assertTrue(self.b.tap().flags & DONE)
        self.assertEqual((self.a.poll().paid, self.b.poll().paid), (1, 0))
        self.restart()
        self.assertEqual((self.a.coins, self.b.coins), (240, 240))
        for i, expected in enumerate(((240, 240), (238, 239), (236, 237))):
            for player in (self.a, self.b):
                player.ordinary(ACTION.pack(BUY, i, player.revision, 0))
                self.assertEqual(player.result, 1)
            self.restart()
            self.assertEqual((self.a.coins, self.b.coins), expected)
        self.assertEqual(self.a.delivery(5), self.receipt(5, token))
        self.assertEqual(self.b.delivery(5), OFF)
        self.pair(5, helper=1)
        self.a.tap()
        self.b.tap()
        self.assertEqual((self.a.poll().paid, self.b.poll().paid), (0, 0))

    def test_return_deposit_rolls_back_and_legacy_prize_stays_paid(self):
        club = self.server.club
        with club.lock, club.house.db as db:
            owner = club.house.people[self.a.seat]
            # Episode five is a pre-update stamp. Only the two newer calls owe money.
            db.executemany("INSERT INTO dream_prize VALUES(?,?)",
                           [(owner, n) for n in (1, 2, 5)])
            db.executemany("INSERT INTO dream_balance VALUES(?,?,?)",
                           [(owner, 1, 2), (owner, 2, 3)])
            db.execute("CREATE TRIGGER failed_deposit BEFORE DELETE ON dream_balance "
                       "WHEN old.episode=2 BEGIN SELECT RAISE(ABORT, 'interrupted'); END")
        self.restart()
        self.assertEqual((self.a.coins, self.b.coins), (4, 4))
        club = self.server.club
        with club.lock, club.house.db as db:
            self.assertEqual(db.execute("SELECT sum(due) FROM dream_balance").fetchone(), (5,))
            db.execute("DROP TRIGGER failed_deposit")
        self.restart()
        self.assertEqual((self.a.coins, self.b.coins), (9, 4))
        self.pair(5)
        self.a.tap()
        self.b.tap()
        self.assertEqual((self.a.poll().paid, self.b.poll().paid), (0, 3))
        self.restart()
        self.assertEqual((self.a.coins, self.b.coins), (9, 7))

    def test_full_club_forms_eight_independent_pairs_at_one_phone(self):
        callers = [self.a, self.b] + [self.connect(n) for n in range(3, 17)]
        gate = threading.Barrier(16, timeout=4)

        def phone(caller):
            gate.wait()
            caller.join(5)
            return caller.poll()

        with ThreadPoolExecutor(max_workers=16) as pool:
            list(pool.map(phone, callers))
            # Another socket may have joined after a waiting caller's first poll.
            frames = list(pool.map(Caller.poll, callers))
            self.assertEqual(len({f.generation for f in frames}), 8)
            for gen in {f.generation for f in frames}:
                self.assertEqual(sorted(f.role for f in frames if f.generation == gen), [0, 1])
            for _ in range(10):
                self.clock.now += .16
                frames = list(pool.map(Caller.poll, callers))
            self.assertTrue(all(f.ready == 3 and f.age >= 0 for f in frames))
            self.assertTrue(all(not c.rows for c in callers))
            # Expose just one pair's photographs.
            for c in callers:
                if c.frame.generation == frames[0].generation:
                    c.tap()
            results = list(pool.map(Caller.poll, callers))
            self.assertEqual(sum(bool(f.flags & DONE) for f in results), 2)
            self.assertEqual(sum(f.paid for f in results), 6)
            self.assertEqual(sorted(c.coins for c in callers), [4] * 14 + [7, 7])
