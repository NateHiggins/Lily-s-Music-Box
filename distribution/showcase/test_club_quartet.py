"""Club trios and quartets on independent sockets with a controlled game clock."""

import unittest

from club_house import ACTION, BLOCK
import test_club_midway as run
import test_club_paper as pin
import test_club_wyrm as glass
from test_club_wyrm import JOIN, POLL, WATCH, LOOK, LEAVE, UP, LEFT, DOWN, PULSE

JOIN3, JOIN4 = 11, 12
NUDGE_LEFT, NUDGE_RIGHT = 20, 21
ROLES = (1, 2, 4, 5)


class Team(glass.ClubSockets):
    def gather(self, size):
        self.players = [self.a, self.b, self.connect(3)]
        if size == 4:
            self.players.append(self.connect(4))
        self.watcher = self.connect(5)
        aisle = self.connect(6)
        self.tag = 4 * (size - 2)
        first = self.a.send(JOIN3 if size == 3 else JOIN4)
        self.g = first.generation
        self.assertTrue(self.g)
        self.assertEqual((first.phase, first.role, first.audience), (1, 1, (self.tag + 1) << 4))
        self.assertEqual(self.watcher.send(WATCH), first._replace(role=3, audience=first.audience + 1))
        for n, player in enumerate(self.players[1:], 2):
            # A plain Join can fill any size. An explicit size must match.
            kind = JOIN if n == 2 else (JOIN3 if size == 3 else JOIN4)
            result = player.send(kind)
            self.assertEqual((result.role, result.generation), (ROLES[n - 1], self.g))
            self.assertEqual(result.phase, 1 if n < size else 2)
            self.assertEqual(result.audience, ((self.tag + n) << 4) + 1)
            self.assertEqual(aisle.send(LOOK), result._replace(
                generation=0, role=0, audience=result.audience - 1
            ))
        self.assertEqual(aisle.send(JOIN).generation, 0)
        self.assertEqual(self.watcher.send(JOIN).generation, 0)
        start = self.advance(3.01)
        self.assertEqual(start.phase, 3)
        return start

    def advance(self, duration):
        while duration > 0:
            dt = min(duration, .6)
            self.clock.now += dt
            duration -= dt
            frame = self.a.send(POLL, self.g)
            self.assertEqual(frame.generation, self.g)
            for i, player in enumerate(self.players[1:], 1):
                self.assertEqual(player.send(POLL, self.g), frame._replace(role=ROLES[i]))
            self.assertEqual(self.watcher.send(POLL, self.g), frame._replace(role=3, paid=0))
        return frame

    def won(self, frame):
        self.assertEqual((frame.phase, frame.paid), (4, 1))
        self.assertEqual(self.watcher.coins, 4)
        for player in self.players:
            self.assertEqual(player.coins, 5)
            player.send(POLL, self.g)
            self.assertEqual(player.coins, 5)


class GalleryTests(glass.ClubSockets, unittest.TestCase):
    def test_blocked_watcher_cannot_veto_fourth_hand(self):
        c, d, watcher = self.connect(3), self.connect(4), self.connect(5)
        watcher.ordinary(ACTION.pack(BLOCK, 0, 0, d.seat))
        self.assertEqual(watcher.result, 9)
        g = self.a.send(JOIN4).generation
        self.assertEqual(self.b.send(JOIN3), glass.OFF)
        self.assertEqual(self.b.send(JOIN).role, 2)
        self.assertEqual(self.a.send(JOIN3), glass.OFF)
        self.assertEqual(self.a.send(JOIN4).role, 1)
        self.assertEqual(watcher.send(WATCH).role, 3)
        self.assertEqual(watcher.send(JOIN), glass.OFF)
        self.assertEqual(c.send(JOIN4).role, 4)
        last = d.send(JOIN)
        self.assertEqual((last.role, last.phase, last.audience), (5, 2, 0xC0))
        self.assertEqual(watcher.send(POLL, g), glass.OFF)
        self.assertEqual(watcher.send(LOOK), glass.OFF)
        self.assertEqual(self.a.send(POLL, g).phase, 2)

    def test_separation_from_any_operator_prevents_join(self):
        c, d, other = self.connect(3), self.connect(4), self.connect(5)
        d.ordinary(ACTION.pack(BLOCK, 0, 0, c.seat))
        g = self.a.send(JOIN4).generation
        self.assertEqual(self.b.send(JOIN).role, 2)
        self.assertEqual(c.send(JOIN).role, 4)
        self.assertEqual(d.send(JOIN), glass.OFF)
        self.assertEqual(d.send(WATCH), glass.OFF)
        self.assertEqual(d.send(LOOK), glass.OFF)
        self.assertEqual(self.a.send(POLL, g).audience, 0xB0)
        self.assertEqual(other.send(JOIN).role, 5)

    def test_private_invitation_keeps_requested_team_size(self):
        token = self.a.send(JOIN4).generation
        self.b.send(JOIN)
        for _ in range(20):
            self.clock.now += 1.
            frame = self.a.send(POLL, token)
            self.b.send(POLL, token)
        self.assertEqual(frame.phase, glass.ABANDONED)

    def test_watcher_leaving_and_late_fourth_player(self):
        c, d, watcher = self.connect(3), self.connect(4), self.connect(5)
        g = self.a.send(JOIN4).generation
        self.b.send(JOIN)
        self.assertEqual(watcher.send(WATCH).role, 3)
        self.assertEqual(watcher.send(LEAVE, g), glass.OFF)
        self.assertEqual(c.send(JOIN).phase, 1)
        for _ in range(19):
            self.clock.now += 1.
            for client in (self.a, self.b, c):
                self.assertEqual(client.send(POLL, g).phase, 1)
        self.assertEqual(d.send(JOIN).role, 5)
        self.assertEqual(watcher.send(WATCH).role, 3)
        for _ in range(4):
            self.clock.now += 1.
            for p in (self.a, self.b, c, d, watcher):
                frame = p.send(POLL, g)
        self.assertEqual((frame.phase, frame.audience), (3, 0xC1))
        for _ in range(2):
            self.clock.now += .80
            for p in (self.a, self.b, c, watcher):
                result = p.send(POLL, g)
        self.assertEqual((result.phase, result.audience), (glass.ABANDONED, 0xB1))
        self.assertEqual(d.send(POLL, g), glass.OFF)
        self.assertEqual(watcher.send(JOIN), glass.OFF)
        self.assertEqual([p.coins for p in (self.a, self.b, c, d, watcher)], [4] * 5)


class WyrmTests(Team, unittest.TestCase):
    client = glass.CabinetClient

    def play(self, size):
        self.gather(size)
        shift, slam = self.players[-2:]
        # No steering or shifting player can use the slam, or vice versa.
        self.assertEqual(shift.send(PULSE, self.g, 1), glass.OFF)
        self.assertEqual(slam.send(UP, self.g, 1), glass.OFF)
        if size == 4:
            self.assertEqual(self.a.send(LEFT, self.g, 1), glass.OFF)
            self.assertEqual(self.b.send(UP, self.g, 1), glass.OFF)
        self.assertEqual(slam.send(PULSE, self.g, 1).slams, 1)
        self.assertEqual(self.advance(.96).score, 1)
        shift.send(UP, self.g, 1)
        self.assertEqual(self.advance(1.92).score, 3)
        self.a.send(DOWN, self.g, 1)
        self.advance(.24)
        horizontal = self.a if size == 3 else self.b
        horizontal.send(LEFT, self.g, 2)
        win = self.advance(.48)
        self.assertEqual((win.score, win.slams), (5, 1))
        self.won(win)

    def test_steer_shift_and_slam(self):
        self.play(3)

    def test_split_steering(self):
        self.play(4)


class MidwayTests(Team, unittest.TestCase):
    client = run.RunnerClient

    def play(self, size):
        frame = self.gather(size)
        # One deliberate miss. Control still passes to the next pedal.
        frame = self.advance(2.05)
        self.assertEqual((frame.tickets, frame.target().role), (2, 2))
        for n in range(1, 13):
            target = frame.target()
            index = n % size
            self.assertEqual(target.role, ROLES[index])
            self.advance((target.x - 148.) / frame.speed - .42)
            self.players[index].send(run.JUMP, self.g, n)
            frame = self.advance(.75)
            self.assertEqual((frame.tickets, frame.notes, frame.cleared), (2, n, n))
        self.won(frame)

    def test_three_pedals(self):
        self.play(3)

    def test_four_pedals(self):
        self.play(4)


class PaperTests(Team, unittest.TestCase):
    client = pin.PinballClient

    def launch(self, size):
        self.gather(size)
        spring = self.players[2]
        self.assertEqual(self.b.send(pin.PULL, self.g, 1), pin.OFF)
        self.assertEqual(spring.send(pin.FLIP, self.g, 1), pin.OFF)
        self.assertEqual(spring.send(NUDGE_LEFT, self.g, 1), pin.OFF)
        self.a.send(pin.FLIP, self.g, 1)
        self.b.send(pin.FLIP, self.g, 1)
        spring.send(pin.PULL, self.g, 1)
        self.assertEqual(self.advance(.82).charge, 255)
        spring.send(pin.REST, self.g, 2)

    def play(self, size):
        self.launch(size)
        caught = self.advance(10.)
        self.assertEqual((caught.phase, caught.credit), (3, 3))
        self.assertGreaterEqual(caught.score, 1000)
        self.a.send(pin.REST, self.g, 2)
        if size == 4:
            bumper = self.players[3]
            self.assertEqual(bumper.send(pin.FLIP, self.g, 1), pin.OFF)
            moved = bumper.send(NUDGE_RIGHT, self.g, 1)
            self.assertEqual(moved.flags & 192, 128)
            self.assertAlmostEqual(moved.vx - caught.vx, 165., delta=.01)
            self.assertEqual(moved.score, caught.score)
            self.assertEqual(bumper.send(NUDGE_LEFT, self.g, 2), moved)
        self.advance(.43)
        self.a.send(pin.FLIP, self.g, 3)
        self.won(self.advance(.35))

    def test_third_player_launches(self):
        self.play(3)

    def test_fourth_player_rescues_from_cradle(self):
        self.play(4)

    def test_nudge_has_cooldown_and_rejects_replays(self):
        self.launch(4)
        bumper = self.players[3]
        self.advance(.52)
        left = bumper.send(NUDGE_LEFT, self.g, 1)
        self.assertEqual(left.flags & 192, 64)
        self.assertEqual(self.advance(.98).flags & 192, 64)
        self.assertEqual(bumper.send(NUDGE_RIGHT, self.g, 2).flags & 192, 64)
        self.assertEqual(self.advance(.05).flags & 192, 0)
        self.assertEqual(bumper.send(NUDGE_RIGHT, self.g, 2).flags & 192, 0)
        self.assertEqual(bumper.send(NUDGE_RIGHT, self.g, 3).flags & 192, 128)
