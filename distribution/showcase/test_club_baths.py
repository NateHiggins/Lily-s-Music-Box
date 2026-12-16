"""Drive the Municipal Baths controls through the real club packet and wallets."""

from collections import deque
import hashlib
import hmac
import struct
import tempfile
import unittest
from unittest.mock import patch

from club_house import ACTION, BLOCK, BUY, DETAIL, HOME, INVITE, NONE
from club_pool import CUE, FELT, IDLE
from orison_club import (
    BATHS,
    FLORIST,
    HEADER,
    HIDDEN,
    JOIN,
    OBSERVE,
    ROOM,
    ROW,
    SHOW,
    TICKET,
    TOWER,
    TURN,
    Baths,
    Club,
)

BENCH = (150.05, 21.08, 102.6)
COLD, HOT, PAIR, STOP = range(4)
SOLO, WAITING, BLUE, RED = range(4)


def change(level, valve):
    return max(0, level - 2) if valve == COLD else min(8, level + 3)


def path_to(level, target):
    # Independent search over possible readings, including the two end stops.
    queue = deque([(level, ())])
    seen = {level}
    while queue:
        start, steps = queue.popleft()
        for valve in (COLD, HOT):
            end = change(start, valve)
            if end == target:
                return steps + (valve,)
            if end not in seen:
                queue.append((end, steps + (valve,)))
                seen.add(end)
    raise AssertionError(f"Unreachable reading {target} from {level}")


class Reply:
    def __init__(self, packet):
        header = HEADER.unpack_from(packet)
        self.visible, self.serial = header[2], header[5]
        (
            self.level,
            self.order,
            self.solved,
            self.role,
            self.result,
            self.ticks,
            self.last,
            self.paid,
            self.wait,
            self.strokes,
            self.finale,
            self.partner,
            self.total,
            self.reserved,
        ) = struct.unpack("<8BHHdIII", header[8])
        home = HOME.unpack_from(packet, HEADER.size)
        self.rev, self.wallet, self.owned = home[:3]
        self.invitation = home[9]

    def reading(self):
        return self.level, self.order, self.solved, self.strokes, self.last


class BathsTests(unittest.TestCase):
    def setUp(self):
        self.at = 0.0
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        for name, base in [("monotonic", 10), ("time", 12000)]:
            clock = patch("orison_club.time." + name, lambda base=base: base + self.at)
            clock.start()
            self.addCleanup(clock.stop)
        self.restart()

    def restart(self):
        self.club = Club(self.folder.name)
        self.house = self.club.house
        self.addCleanup(self.house.db.close)
        self.a, self.b = self.join(1), self.join(2)

    def join(self, key):
        seat = self.club.join()
        secret = bytes([key]) * 32
        identity = hashlib.sha256(secret).digest()
        answer = (
            hmac.digest(secret, b"nonce", "sha256")
            if self.house.key(identity)
            else secret
        )
        self.house.register(seat, identity, answer, b"nonce")
        return seat

    def send(
        self,
        seat,
        command=NONE,
        *,
        pos=BENCH,
        zone=5,
        flags=0,
        dial=BATHS,
        cue=IDLE,
        ticket=OBSERVE,
    ):
        row = ROW.pack(dial, *pos, 0, zone, flags, 0, 255, 0, 0, 0, 0)
        packet = self.club.exchange(seat, row, command, cue, ticket)
        reply = Reply(packet)
        size = HEADER.size + HOME.size + DETAIL.size + FELT.size + SHOW.size
        self.assertEqual(len(packet), size + ROW.size * reply.visible)
        return reply

    def press(self, seat, reply, key, **kwargs):
        return self.send(
            seat, ACTION.pack(TURN, key, reply.rev, reply.serial), **kwargs
        )

    def pair(self):
        a, b = self.a, self.b
        waiting = self.press(a, self.send(a), PAIR)
        self.assertEqual(
            (waiting.role, waiting.ticks, waiting.partner), (WAITING, 20, 0)
        )
        other = self.send(b)
        self.assertEqual((other.role, other.partner), (SOLO, 0))
        self.press(b, other, PAIR)
        left, right = self.send(a), self.send(b)
        self.assertEqual((left.role, right.role), (BLUE, RED))
        self.assertEqual((left.partner, right.partner), (b, a))
        self.assertEqual(left.reading(), right.reading())
        return a, b

    def taps(self, valves):
        # Run all three goals. Save the input for the last turn so tests can
        # replay it, interrupt the pair, or try to finish away from the bench.
        reply = self.send(valves[0])
        self.assertEqual((reply.level, reply.solved), (4, 0))
        self.assertTrue(reply.serial)
        self.assertIn(reply.order, range(6))
        goals = Baths.ORDERS[reply.order]
        self.assertEqual(len(goals), 3)
        for i, goal in enumerate(goals):
            valves_needed = path_to(reply.level, goal)
            for j, key in enumerate(valves_needed):
                seat = valves[key]
                before = self.send(seat)
                self.assertEqual(before.reading(), reply.reading())
                yield seat, before, key
                reply = self.send(seat)
                self.assertEqual(reply.level, change(before.level, key))
                self.assertEqual(reply.last, key + 1)
                self.assertEqual(reply.strokes, before.strokes + 1)
                self.assertNotEqual(reply.serial, before.serial)
                self.assertEqual(reply.solved, i + int(j == len(valves_needed) - 1))

    def solve(self, valves):
        for seat, before, key in self.taps(valves):
            self.press(seat, before, key)
        return self.send(valves[0])

    def last_stroke(self, valves):
        for seat, before, key in self.taps(valves):
            if (
                before.solved == 2
                and change(before.level, key) == Baths.ORDERS[before.order][2]
            ):
                return seat, before, key
            self.press(seat, before, key)
        self.fail("Missing last turn")

    def test_six_orders_and_retained_reading(self):
        seen = set()
        for _ in range(6):
            start = self.send(self.a)
            seen.add(start.order)
            done = self.solve((self.a, self.a))
            self.assertEqual((done.solved, done.wallet), (3, 5))
            self.at += 4.1
        self.assertEqual(seen, set(range(6)))

    def test_clamps_and_stale_turns(self):
        a, b = self.a, self.b
        r = self.send(a)
        for rev, serial in [
            (r.rev + 1, r.serial),
            (r.rev, 0),
            (r.rev, self.send(b).serial),
        ]:
            self.send(a, ACTION.pack(TURN, HOT, rev, serial))
            self.assertEqual(self.send(a).reading(), r.reading())
        for key in (COLD, COLD, COLD, HOT, HOT, HOT, HOT):
            r = self.send(a)
            after = self.press(a, r, key)
            self.assertEqual(after.level, change(r.level, key))
            self.press(a, r, key)
            self.assertEqual(self.send(a).reading(), after.reading())
        self.assertEqual(self.send(b).level, 4)

    def test_solo_reward_is_single_use_and_survives_restart(self):
        a = self.a
        last = self.last_stroke((a, a))
        result = self.press(*last)
        self.assertEqual((result.wallet, result.paid, result.wait), (5, 1, 300))
        self.assertGreater(result.finale, 0.0)
        self.assertEqual(result.total, 1)
        self.press(*last)
        frozen = self.press(a, self.send(a), COLD)
        self.assertEqual(
            (frozen.wallet, frozen.solved, frozen.total), (5, 3, result.total)
        )
        self.house.db.close()
        self.at = 87.25
        self.restart()
        loaded = self.send(self.a)
        self.assertEqual(
            (loaded.total, loaded.wait, loaded.wallet), (result.total, 213, 5)
        )
        self.assertEqual(self.send(self.b).total, 0)
        again = self.solve((self.a, self.a))
        self.assertEqual((again.paid, again.wallet, again.wait), (0, 5, 213))
        self.at = 300
        earned = self.solve((self.a, self.a))
        self.assertEqual((earned.paid, earned.wallet, earned.wait), (1, 6, 300))

    def test_shared_controls_and_partner_ticket(self):
        cold, hot = self.pair()
        a = self.send(cold)
        b = self.send(hot)
        for seat, reply, wrong in ((cold, a, HOT), (hot, b, COLD)):
            self.press(seat, reply, wrong)
            self.assertEqual(self.send(seat).reading(), a.reading())
        b = self.send(hot)
        moved = self.press(cold, self.send(cold), COLD)
        self.assertEqual(moved.level, 2)
        self.assertNotEqual(self.send(hot).serial, b.serial)
        self.press(hot, b, HOT)
        self.assertEqual(self.send(hot).reading(), moved.reading())
        self.press(hot, self.send(hot), HOT)
        self.assertEqual(self.send(cold).level, 5)

    def test_finishing_turn_credits_both_without_a_second_poll(self):
        cold, hot = self.pair()
        last = self.last_stroke((cold, hot))
        for seat in (cold, hot):
            self.assertEqual(self.house.stats(seat)[1], 4)
        self.press(*last)
        for seat in (cold, hot):
            self.assertEqual(self.house.stats(seat)[1], 5)
        self.press(*last)
        for seat in (cold, hot):
            r = self.send(seat)
            self.assertEqual((r.paid, r.wallet, r.wait, r.solved), (1, 5, 300, 3))

    def test_team_gets_fresh_controls_and_no_spectator(self):
        a, b, c = self.a, self.b, self.join(3)
        self.press(a, self.send(a), HOT)
        self.press(b, self.send(b), COLD)
        before = self.press(a, self.send(a), PAIR)
        denied = self.press(a, before, COLD)
        self.assertEqual(denied.reading(), before.reading())
        self.assertEqual(denied.role, WAITING)
        self.press(b, self.send(b), PAIR)
        joined = self.send(a)
        self.assertEqual((joined.level, joined.solved, joined.strokes), (4, 0, 0))
        self.assertNotEqual(denied.serial, joined.serial)
        self.press(a, denied, COLD)
        self.assertEqual(self.send(b).reading(), joined.reading())
        moved = self.press(a, self.send(a), COLD)
        other = self.send(c)
        self.assertEqual((other.partner, other.strokes, other.level), (0, 0, 4))
        self.press(c, moved, HOT)
        self.assertEqual(self.press(c, self.send(c), PAIR).role, WAITING)
        self.assertEqual(self.send(a).partner, b)
        self.assertEqual(self.send(b).reading(), moved.reading())

    def test_four_second_finale_and_fresh_solo_boards(self):
        a, b = self.pair()
        done = self.solve((a, b))
        self.assertAlmostEqual(done.finale, 4.0)
        for self.at in (1.0, 2.0, 3.0, 3.99):
            for seat in (a, b):
                current = self.send(seat)
                self.assertEqual(
                    (current.solved, current.total, current.finale), (3, 1, done.finale)
                )
                self.assertEqual(
                    self.press(seat, current, PAIR).reading(), done.reading()
                )
        self.at = 4.0
        for seat in (a, b):
            fresh = self.send(seat)
            self.assertEqual(
                (fresh.role, fresh.partner, fresh.order, fresh.solved, fresh.last),
                (SOLO, 0, 1, 0, 0),
            )
            self.assertEqual((fresh.paid, fresh.total, fresh.wallet), (0, 1, 5))

    def test_previous_heartbeat_is_checked_before_taking_a_late_turn(self):
        last = self.last_stroke(self.pair())
        other = self.b if last[0] == self.a else self.a
        self.at = 1.0
        self.send(other)
        self.at = 1.5
        self.press(*last)
        for seat in (self.a, self.b):
            r = self.send(seat)
            self.assertEqual((r.wallet, r.role, r.partner, r.solved), (4, SOLO, 0, 0))

    def test_fees_are_per_household(self):
        self.solve((self.a, self.a))
        self.at = 5.0
        self.solve(self.pair())
        a, b = self.send(self.a), self.send(self.b)
        self.assertEqual((a.paid, a.wallet, a.wait), (0, 5, 295))
        self.assertEqual((b.paid, b.wallet, b.wait), (1, 5, 300))

    def test_full_purse_does_not_cost_partner_a_fee(self):
        with self.house.db:
            self.house.db.execute(
                "UPDATE resident SET pennies=240 WHERE id=?",
                (self.house.people[self.b],),
            )
        self.solve(self.pair())
        self.assertEqual((self.send(self.a).wallet, self.send(self.b).wallet), (5, 240))
        self.assertEqual(self.send(self.b).paid, 0)

    def test_only_an_eligible_registered_player_at_the_bench_can_finish(self):
        a = self.a
        spectator = self.club.join()
        self.assertFalse(self.send(spectator).serial)
        self.club.leave(spectator)
        self.send(a, ACTION.pack(BUY, 0, 0, 0))
        self.assertEqual(self.house.stats(a)[:3], (0, 4, 0))
        for invalid in (
            dict(pos=(BENCH[0], 16.68, BENCH[2])),
            dict(pos=(150.05, 21.08, 119.1)),
            dict(pos=(155.0, 21.08, 102.6)),
            dict(flags=4),
            dict(flags=8),
            dict(zone=HIDDEN),
            dict(zone=1),
            dict(cue=CUE.pack(1, 2, 0, 0, 0, 0, 0)),
            dict(ticket=TICKET.pack(JOIN, 0, 0, 0)),
            dict(dial=BATHS | FLORIST),
            dict(dial=BATHS | ROOM),
            dict(dial=BATHS | TOWER),
            dict(dial=BATHS | 1),
        ):
            with self.subTest(**invalid):
                last = self.last_stroke((a, a))
                self.press(*last, **invalid)
                self.press(*last)
                r = self.send(a)
                self.assertEqual((r.wallet, r.solved, r.total), (4, 0, 0))

    def test_stop_even_after_a_sale_and_late_stop_cannot_open_a_pair(self):
        a, b = self.a, self.b
        self.pair()
        previous = self.send(a)
        with self.house.db:
            self.house.db.execute(
                "UPDATE resident SET rev=rev+1,pennies=pennies+1 WHERE id=?",
                (self.house.people[a],),
            )
        self.press(a, previous, STOP)
        self.assertEqual(self.send(b).role, SOLO)
        self.press(a, previous, STOP)
        self.assertEqual(self.send(a).role, SOLO)
        self.press(a, self.send(a), PAIR)
        for self.at in range(1, 20):
            waiting = self.send(a)
            self.assertEqual((waiting.role, waiting.ticks), (WAITING, 20 - self.at))
        self.at = 20.0
        self.assertEqual(self.press(b, self.send(b), PAIR).role, WAITING)
        self.press(a, waiting, STOP)
        self.assertEqual(self.send(a).role, SOLO)

    def test_hop_preserves_team_but_cannot_turn_a_wheel_in_midair(self):
        a, b = self.pair()
        before = self.send(b)
        above = (BENCH[0], BENCH[1] + 0.63, BENCH[2])
        jump = self.press(b, before, HOT, pos=above)
        self.assertEqual(jump.reading(), before.reading())
        self.assertEqual(self.send(a).partner, b)
        landed = self.press(b, jump, HOT)
        self.assertEqual((landed.level, landed.partner, landed.solved), (7, a, 1))

    def test_ties_end_for_both_seats(self):
        a, b = self.a, self.b
        for cancel in (
            dict(flags=4),
            dict(dial=0),
            dict(zone=1),
            dict(pos=(151.0, 16.68, 102.6)),
            dict(ticket=TICKET.pack(JOIN, 0, 0, 0)),
        ):
            with self.subTest(**cancel):
                last = self.last_stroke(self.pair())
                other = b if last[0] == a else a
                self.send(other, **cancel)
                self.press(*last)
                for seat in (a, b):
                    r = self.send(seat)
                    self.assertEqual(
                        (r.wallet, r.role, r.partner, r.solved), (4, SOLO, 0, 0)
                    )

    def test_stale_partner_cannot_be_paid_by_live_teammate(self):
        last = self.last_stroke(self.pair())
        self.at = 1.0
        self.send(last[0])
        self.at = 1.5
        self.press(*last)
        for seat in (self.a, self.b):
            r = self.send(seat)
            self.assertEqual((r.role, r.partner, r.wallet), (SOLO, 0, 4))

    def test_stale_waiting_player_cannot_be_claimed(self):
        a, b = self.a, self.b
        self.press(a, self.send(a), PAIR)
        self.at = 1.5
        self.assertEqual(self.press(b, self.send(b), PAIR).role, WAITING)
        self.assertEqual(self.send(a).role, SOLO)

    def test_disconnection_and_rejoin_do_not_revive_steam_or_old_tickets(self):
        last = self.last_stroke(self.pair())
        other = self.b if last[0] == self.a else self.a
        self.club.leave(other)
        self.press(*last)
        returned = self.join(2 if other == self.b else 1)
        for seat in (last[0], returned):
            r = self.send(seat)
            self.assertEqual((r.wallet, r.role, r.partner, r.solved), (4, SOLO, 0, 0))

    def test_block_removes_partner_and_excludes_future_offers(self):
        a, b = self.a, self.b
        self.pair()
        self.send(a, ACTION.pack(BLOCK, 0, self.house.stats(a)[0], b))
        self.assertTrue(self.house.apart(a, b))
        for seat in (a, b):
            self.assertEqual(self.send(seat).role, SOLO)
            self.assertEqual(self.press(seat, self.send(seat), PAIR).role, WAITING)
        c = self.join(3)
        self.press(c, self.send(c), PAIR)
        self.assertIn(self.send(c).partner, (a, b))
        self.assertEqual(sum(self.send(n).role == WAITING for n in (a, b)), 1)

    def test_invitation_prevents_a_simultaneous_turn(self):
        a, b = self.a, self.b
        last = self.last_stroke((a, a))
        invitation = self.send(b, ACTION.pack(INVITE, 0, 0, a), dial=0)
        self.assertTrue(invitation.invitation)
        self.press(*last)
        self.assertEqual(self.house.stats(a)[:2], (0, 4))
        self.send(a, ACTION.pack(BLOCK, 0, 0, b), dial=0)
        self.assertEqual(self.send(a).solved, 0)
