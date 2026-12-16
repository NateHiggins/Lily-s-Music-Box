"""Actual TCP framing across city, room, calendar and cab requests."""
import struct
import unittest

from club_house import ACTION, BLOCK, NONE, STREET
import orison_club as host
import test_club_calendar as calendar


PROBE = ACTION.pack(0, 0x51, 0, 0)
PAVEMENT = (STREET, (-189., 0., -80.))
WALKER = (STREET, (-185.65, 0., -80.))
OTHER = (3, (12., 0., 47.))
CLOSED = (255, (0., 0., 0.))


def car(data, i=0):
    return struct.unpack_from("<HB", data, 1 + 3 * i)


class Driver(calendar.Listener):
    enabled = False

    def poll(self, pose=PAVEMENT, cmd=NONE, flags=0, button=0):
        was_live = self.live
        daily = self.send(button, command=cmd, pose=pose, flags=flags)
        if bool(daily) != was_live:
            raise AssertionError("Daily framing lost")
        self.daily = daily
        data = None
        if self.enabled and pose[0] == STREET:
            data = host.read_exact(self.sock, 64)
            if data[0] == 0:
                if any(data):
                    raise AssertionError("Partial road")
            elif data[0] != 1 or any(car(data, i)[1] & 63 > 56 for i in range(21)):
                raise AssertionError("Corrupt vehicle state")
        if cmd == PROBE:
            if self.status & 192 != 192:
                raise AssertionError("Missing road and date capabilities")
            self.live = self.enabled = True
        return data


class TrafficWire(unittest.TestCase):
    start = calendar.CalendarSockets.start
    serve = calendar.CalendarSockets.serve
    connect = calendar.CalendarSockets.connect
    wait_leave = calendar.CalendarSockets.wait_leave

    def client(self, sock):
        client = Driver(sock)
        client.public = self.club.open_house
        return client

    def versions(self, opened):
        self.start(opened)
        a, b = self.a, self.b
        self.assertIsNone(a.poll(cmd=PROBE))
        self.assertIsNone(b.poll(cmd=calendar.LIVE_QUERY))
        for i in range(3):
            self.clock.now += .1
            self.assertEqual(a.poll()[0], 1)
            self.assertIsNone(b.poll())
            self.assertEqual(a.daily, b.daily)
        self.assertEqual(a.poll(flags=4), bytes(64))
        self.assertIsNone(a.poll(OTHER))
        self.assertIsNone(a.poll(CLOSED))
        self.assertIsNone(a.poll((254, (3., -73.8, -5.)), host.FITTING_QUERY))
        self.assertEqual(a.poll(cmd=PROBE)[0], 1)
        self.assertIsNone(b.poll(cmd=ACTION.pack(0, 0x51, 0, 1)))
        self.assertEqual(b.status, 0)
        self.assertIsNone(b.poll())
        self.assertIsNone(b.poll(cmd=PROBE))
        self.assertEqual(b.poll(), a.poll())
        self.assertEqual(a.money, (0, 4))
        self.assertEqual(b.money, a.money)

    def test_private_legacy_calendar_and_transitions(self):
        self.versions(False)

    def test_public_legacy_calendar_and_transitions(self):
        self.versions(True)

    def halt(self):
        self.assertIsNone(self.a.poll(cmd=PROBE))
        self.assertEqual(car(self.a.poll(WALKER)), (6085, 168))
        for tick in range(6):
            self.clock.now += .4
            data = self.a.poll(WALKER)
        self.assertEqual(car(data), (6472, 128))
        return data

    def test_late_seats_join_actual_queue_and_release(self):
        self.start(True)
        data = self.halt()
        for tick in range(50):
            self.clock.now += .4
            data = self.a.poll(WALKER)
            if tick % 10 == 0:
                self.b.poll(OTHER)  # Keep the indoor guest connected before they step out.
        self.assertEqual(car(data), (6472, 128))
        self.assertEqual(car(data, 10), (5867, 64))
        seats = [self.b] + [self.connect(i) for i in range(3, 17)]
        for client in seats:
            client.poll(cmd=PROBE)
            self.assertEqual(client.poll(), data)
        self.assertEqual(len({p.seat for p in [self.a, *seats]}), 16)
        self.assertEqual(len(self.club.fleets), 1)
        self.a.sock.close()
        self.wait_leave(self.a.seat)
        for tick in range(6):
            self.clock.now += .3
            released = self.b.poll()
        self.assertGreater(car(released)[0], car(data)[0] + 200)
        self.assertGreater(car(released, 10)[0], car(data, 10)[0])
        for client in seats:
            self.assertEqual(client.poll(), released)

    def test_a_block_excludes_both_walkers(self):
        self.start(True)
        stopped = self.halt()
        self.b.poll(cmd=PROBE)
        self.assertEqual(self.b.poll(), stopped)
        self.a.poll(WALKER)
        result = self.b.poll(cmd=ACTION.pack(BLOCK, 0, 0, self.a.seat))
        self.assertEqual(car(result), car(stopped))  # No jump when the street splits.
        self.assertTrue(self.club.house.apart(self.a.seat, self.b.seat))
        for i in range(5):
            self.clock.now += .3
            held = self.a.poll(WALKER)
            clear = self.b.poll()
            self.assertEqual(car(held), car(stopped))
            self.assertFalse(car(clear)[1] & 128)
        self.assertGreater(car(clear)[0], car(stopped)[0] + 200)
        self.b.sock.close()
        self.wait_leave(self.b.seat)
        self.a.sock.close()
        self.wait_leave(self.a.seat)
        self.assertFalse(self.club.fleets)

    def test_unresponsive_or_indoor_walkers_release(self):
        for pose, flags in [(OTHER, 0), (CLOSED, 0), (WALKER, 4),
                            ((STREET, (-185.65, -8., -80.)), 0), (None, 0)]:
            with self.subTest(pose=pose, flags=flags):
                self.start(False)
                self.halt()
                self.b.poll(cmd=PROBE)
                if pose:
                    self.a.poll(pose, flags=flags)
                for i in range(8):
                    self.clock.now += .3
                    last = self.b.poll()
                self.assertGreater(car(last)[0], 6700)
                self.assertEqual(car(last)[1] & 128, 0)
                self.doCleanups()
