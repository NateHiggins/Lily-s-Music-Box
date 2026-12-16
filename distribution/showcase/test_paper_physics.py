"""Paper Jam physics checks, including the solo paper_jam_test.gd contact cases."""

from copy import deepcopy
import unittest

import paper_physics as game


def run(table, ticks, left=False, right=False, pull=False):
    for _ in range(ticks):
        table.tick(left, right, pull)


class PaperPhysics(unittest.TestCase):
    def test_opening_flight_and_skill_band(self):
        for ticks in (91, 92, 100, 119, 120, 166, 300):
            with self.subTest(ticks=ticks):
                table = game.Table()
                run(table, ticks, pull=True)
                charge = min(1., 1.45 * ticks / 240)
                self.assertAlmostEqual(table.charge, charge)
                self.assertTrue(table.waiting and table.pulling)
                run(table, 60)
                # Solo starts at spring height, then adds 3 to vy per tick
                # before moving. The ball should still be in the lane.
                v0 = -865 - 200 * charge
                y = 426 + 20 * charge + (60 * v0 + 3 * 60 * 61 / 2) / 240
                self.assertAlmostEqual(table.y, y)
                self.assertAlmostEqual(table.vy, v0 + 180)
                self.assertEqual(table.x, 499)
                self.assertTrue(table.gate_open)
                self.assertFalse(table.waiting or table.pulling)
                self.assertEqual(table.skill, 92 <= ticks <= 119)
                run(table, 180)
                self.assertFalse(table.gate_open)
                if ticks == 100:
                    self.assertEqual((table.points, table.stamp), (600, game.EARLY_BIRD))
                if ticks >= 166:
                    self.assertEqual((table.points, table.lights), (100, 1))

    def test_every_distinct_held_launch_drains_unattended(self):
        for ticks in range(1, 167):
            with self.subTest(ticks=ticks):
                table = game.Table()
                run(table, ticks, pull=True)
                for _ in range(7200):
                    table.tick(False, False, False)
                    if table.waiting:
                        break
                self.assertTrue(table.waiting)
                self.assertEqual(table.balls, 2 + table.rescued)
                self.assertEqual(table.stamp, game.ELIMINATED)
                self.assertEqual((table.x, table.y), game.SERVE)

    def test_left_and_right_staplers(self):
        for x, left, bit in ((287, True, 1), (387, False, 2)):
            table = game.Table()
            table.waiting = False
            table.x, table.y, table.vy = x, 399, 100
            run(table, 12, left, not left)
            self.assertLess(table.vy, -300)
            self.assertEqual(table.returns, bit)

    def test_full_power_and_timed_save(self):
        table = game.Table()
        run(table, 180, pull=True)
        run(table, 608)
        self.assertEqual((table.points, table.stamp), (1600, game.FILED))
        run(table, 925 - 608)
        wrong = deepcopy(table)
        run(wrong, 18, left=True)
        self.assertEqual(wrong.returns, 0)
        run(table, 18, right=True)
        self.assertEqual(table.returns, 2)

    def test_cradle_needs_a_release_and_an_actual_return(self):
        table = game.Table()
        run(table, 180, pull=True)
        run(table, 2400, left=True, right=True)
        self.assertEqual(table.balls, 3)
        self.assertFalse(table.waiting)
        self.assertEqual(table.returns, 0)
        self.assertAlmostEqual(table.x, 251, delta=2)
        for ticks in (60, 112, 167):
            attempt = deepcopy(table)
            run(attempt, ticks, right=True)
            self.assertEqual(attempt.returns, 0)
            run(attempt, 18, left=True, right=True)
            self.assertEqual(attempt.returns, 1)

    def test_flash_blocks_double_payment_and_overtime_rescues_only_once(self):
        table = game.Table()
        table.waiting = False

        def hit(i):
            x, y = game.PINS[i]
            table.x, table.y, table.vx, table.vy = x, y + 33, 0, -200
            run(table, 1)

        for i in range(3):
            hit(i)
            hit(i)  # Same bumper while flashing.
        self.assertEqual((table.points, table.shift, table.stamp), (1600, 1, game.FILED))
        for stamp in (game.PTO, game.FILED, game.SURPLUS):
            run(table, 42)
            for i in range(3):
                hit(i)
            self.assertEqual(table.stamp, stamp)
            self.assertEqual(table.balls, 4)
            if stamp == game.PTO:
                self.assertEqual(table.points, 7000)

    def test_shooter_lane_return_and_last_drain(self):
        table = game.Table()
        table.waiting = False
        table.gate_open = True
        table.x, table.y, table.vy = 499, 170, 25
        run(table, 1)
        self.assertEqual((table.stamp, table.balls), (game.RETURN, 3))
        for x, y, remaining in ((485, 506, 2), (337, 409, 1), (337, 409, 0)):
            table.waiting = False
            table.x, table.y, table.vy = x, y, 450
            run(table, 80)
            self.assertEqual(table.balls, remaining)
            self.assertEqual(table.stamp, game.ELIMINATED)
        final = deepcopy(vars(table))
        run(table, 120, left=True, right=True, pull=True)
        run(table, 180)
        self.assertEqual(vars(table), final)


if __name__ == "__main__":
    unittest.main()
