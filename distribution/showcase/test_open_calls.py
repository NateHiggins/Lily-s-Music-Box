"""Open House apartment listings are voluntary, time limited and anonymous."""
import unittest
import orison_club as host
from club_house import ACTION, BLOCK, NONE
from club_pool import IDLE
import test_club_sets as music
import test_club_open as public
import test_club_avenue_wire as avenue


class PublicWire(unittest.TestCase):
    setUp = public.OpenTests.setUp
    serve = public.OpenTests.serve
    socket = public.OpenTests.socket
    login = public.OpenTests.login

    def test_same_club_different_bills(self):
        visitors = []
        for n, probe in enumerate((0x57, 0x58), 1):
            guest = avenue.Visitor(self.login(n))
            guest.public = True
            guest.view(cmd=ACTION.pack(0, 0x58, 0, 1))
            self.assertEqual(guest.status, 0)
            guest.view(cmd=ACTION.pack(0, probe, 0, 0))
            self.assertEqual(guest.status, 238)
            guest.live = guest.enabled = guest.main_road = True
            visitors.append(guest)
        for _ in range(3):
            for index, guest in enumerate(visitors):
                guest.view()
                self.assertEqual(host.read_exact(guest.sock, 10 + index), bytes(10 + index))


class Calls(unittest.TestCase):
    setUp = music.StreetSets.setUp
    arrive = music.StreetSets.arrive

    def board(self, seat, action=NONE, *, directory=True):
        floor, x = host.PHONES[action[1] & 7 if action[0] == 41 else 0]
        row = host.ROW.pack(0, x, -84 + floor * 3.4, -4., 0., 253 if action[0] == 41 else 255,
                            0, 0, 255, 0, 0, 0, 0)
        reply = self.club.exchange(seat, row, action, IDLE, host.OBSERVE, social=192,
                                   cards=True, memory=True, post=True, lift=True, directory=directory)
        self.assertEqual(host.HEADER.unpack_from(reply)[2], 0)
        return reply

    def test_listing_needs_second_press_and_obeys_blocks(self):
        self.board(self.a, ACTION.pack(41, 128, 0, 1))
        generation = self.club.dreams.active[self.a].generation
        self.assertEqual(self.board(self.b)[-1], 0)
        self.assertEqual(self.board(self.a, ACTION.pack(41, 48, generation, 2))[-1], 0)
        normal = self.board(self.b, directory=False)
        self.assertEqual(self.board(self.b), normal + bytes([1]))
        self.assertEqual(self.board(self.b, ACTION.pack(BLOCK, 0, 0, self.a))[-1], 0)
        self.assertEqual(self.board(self.c)[-1], 1)
        self.board(self.c, ACTION.pack(41, 136, 0, 1))
        self.assertEqual(self.board(self.d)[-1], 0)

    def test_full_house_all_six_apartments_visible_then_filled(self):
        seats = self.people + [self.arrive(i) for i in range(5, 17)]
        for episode, caller in enumerate(seats[:6]):
            self.board(caller, ACTION.pack(41, 128 | episode, 0, 1))
            generation = self.club.dreams.active[caller].generation
            self.board(caller, ACTION.pack(41, 48 | episode, generation, 2))
        for visitor in seats[6:]:
            self.assertEqual(self.board(visitor)[-1], 63)
        self.assertEqual(self.board(seats[15], ACTION.pack(BLOCK, 0, 0, seats[4]))[-1], 47)
        self.assertEqual(self.board(seats[14])[-1], 63)
        for episode, partner in enumerate(seats[6:12]):
            self.board(partner, ACTION.pack(41, 136 | episode, 0, 1))
            line = self.club.dreams.active[partner]
            self.assertEqual(line.seats, [seats[episode], partner])
            self.assertEqual(self.board(seats[14])[-1], 63 ^ ((2 << episode) - 1))
        self.assertEqual(len(self.club.dreams.active), 12)
        self.assertEqual(self.board(seats[15])[-1], 0)

    def test_find_posted_call_before_unlisted_waiter_in_same_flat(self):
        # Two callers can wait separately if the older one was paused.
        lines = self.club.dreams.active
        self.board(self.a, ACTION.pack(41, 128, 0, 1))
        self.board(self.a, ACTION.pack(41, 64, lines[self.a].generation, 2))
        self.board(self.b, ACTION.pack(41, 128, 0, 1))
        self.board(self.b, ACTION.pack(41, 48, lines[self.b].generation, 2))
        self.board(self.a, ACTION.pack(41, 0, lines[self.a].generation, 3))
        self.assertEqual(self.board(self.c)[-1], 1)
        self.board(self.c, ACTION.pack(41, 136, 0, 1))
        self.assertEqual(lines[self.c].seats, [self.b, self.c])
        self.assertEqual(self.board(self.d)[-1], 0)
        self.board(self.d, ACTION.pack(41, 136, 0, 1))
        self.assertEqual(lines[self.d].seats, [self.a, self.d])

    def test_pause_expiry_and_no_refresh(self):
        self.board(self.a, ACTION.pack(41, 133, 0, 1))
        generation = self.club.dreams.active[self.a].generation
        def poll(bits, seq):
            self.board(self.a, ACTION.pack(41, bits | 5, generation, seq))
            return self.board(self.b)[-1]
        self.assertEqual(poll(48, 2), 32)
        self.assertEqual(poll(64, 3), 0)
        self.assertEqual(poll(0, 4), 32)
        for tick in range(1, 121):
            self.now += 1
            value = poll(48, tick + 4)
            if tick == 119:
                self.assertEqual(value, 32)
        self.assertEqual(value, 0)

    def test_no_post_from_helper_legacy_or_abandoned_line(self):
        for helper, directory in ((8, True), (0, False), (0, True)):
            self.board(self.a, ACTION.pack(41, 128 | helper, 0, 1))
            gen = self.club.dreams.active[self.a].generation
            self.board(self.a, ACTION.pack(41, 48, gen, 2), directory=directory)
            self.assertEqual(self.board(self.b)[-1], int(directory and not helper))
            self.board(self.a)
            self.assertEqual(self.board(self.b)[-1], 0)
