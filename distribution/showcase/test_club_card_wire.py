"""Loopback card books, consent and 4B privacy across three packet generations."""
import struct
import unittest

import orison_club as host
from club_house import (
    ACCEPT, ACTION, BLOCK, CANCEL, CARD_GIVE, CARD_SHOW, CARD_SWAP, DETAIL,
    FLAT, HOME, INVITE, NONE, STREET, VISIT,
)
import test_club_avenue_wire as avenue
import test_club_road_wire as road


QUERY = ACTION.pack(0, 0x53, 0, 0)
STEPS = (STREET, (0., 0., 0.))
INSIDE = (FLAT, (4.84, -73.8, -3.6))
ROOM = host.ROOM | host.FLORIST
BLANK = bytes(7)


class HouseholdSocket:
    """Retain the ordinary household reply that the avenue listener skips."""

    def __init__(self, sock):
        self.raw = sock
        self.reply = bytearray()
        self.dial = 0

    def sendall(self, packet):
        self.reply.clear()
        # The base listener always sends zero here. Select the actual room dial.
        self.raw.sendall(struct.pack("<I", self.dial) + packet[4:])

    def recv(self, size):
        data = self.raw.recv(size)
        self.reply.extend(data)
        return data

    def close(self):
        self.raw.close()


class Collector(avenue.Visitor):
    cards = False
    book = None

    def view(self, pose=STEPS, cmd=NONE, flags=0, dial=0):
        self.sock.dial = dial
        main = super().view(pose, cmd, flags)
        self.home = HOME.unpack_from(self.sock.reply, host.HEADER.size)
        self.detail = DETAIL.unpack_from(self.sock.reply, host.HEADER.size + HOME.size)
        # The acknowledgement always has the *previous* frame length. From
        # the next reply on, even an indoor or paused frame has the book.
        self.book = host.read_exact(self.sock, 7) if self.cards else None
        if bool(self.status & 8) != (cmd == QUERY):
            raise AssertionError("Card capability acknowledged on the wrong request")
        if cmd == QUERY:
            if self.status & 232 != 232:
                raise AssertionError("Missing calendar, roads, avenue or card capability")
            self.live = self.enabled = self.main_road = self.cards = True
        return main

    def act(self, op, item=0, target=0, **options):
        self.view(cmd=ACTION.pack(op, item, self.home[0], target), **options)
        return self.home[5]

    def flat(self, op=0, item=0, target=0, pose=INSIDE, flags=0):
        return self.act(op, item, target, pose=pose, dial=ROOM, flags=flags)


class CardWire(unittest.TestCase):
    start = avenue.AvenueWire.start
    serve = avenue.AvenueWire.serve
    connect = avenue.AvenueWire.connect
    wait_leave = avenue.AvenueWire.wait_leave

    def client(self, sock):
        player = Collector(HouseholdSocket(sock))
        player.public = self.club.open_house
        return player

    def earn(self, person, *flags):
        house = self.club.house
        with self.club.lock, house.db:
            for flag in flags:
                house.add_honor([person.seat], flag)

    def pair(self, public=False):
        self.start(public)
        a, b = self.a, self.b
        for person in (a, b):
            person.view(cmd=QUERY)
            self.assertIsNone(person.book)
        self.earn(a, 1, 1, 16)
        self.earn(b, 2, 2, 4)
        a.view()
        b.view()
        self.assertEqual(a.book, bytes([2, 0, 0, 0, 1, 0, 0]))
        self.assertEqual(b.book, bytes([0, 2, 1, 0, 0, 0, 0]))
        return a, b

    def test_old_frames_upgrade_without_shifting_the_stream(self):
        for public in (False, True):
            with self.subTest(public=public):
                self.start(public)
                a, b, c = self.a, self.b, self.connect(3)
                for p, first in ((a, QUERY), (b, avenue.QUERY), (c, road.PROBE)):
                    self.assertIsNone(p.view(cmd=first))
                    self.assertIsNone(p.book)
                self.earn(a, 8)
                self.earn(b, 4)
                self.earn(c, 2)
                main = a.view()
                self.assertEqual(main[0], 1)
                self.assertEqual(b.view(), main)
                self.assertIsNone(c.view())
                self.assertEqual(a.roads, c.roads)
                self.assertEqual(a.book, bytes([0, 0, 0, 1, 0, 0, 0]))
                for p in (b, c):
                    p.view(cmd=ACTION.pack(0, 0x53, 0, 1))
                    p.view()
                    self.assertIsNone(p.book)
                    self.assertNotIn(p.seat, self.club.card_seats)
                self.assertEqual(b.view(cmd=QUERY), main)
                self.assertIsNone(c.view(cmd=QUERY))
                self.assertIsNone(b.book)
                self.assertIsNone(c.book)
                for p, index in ((a, 3), (b, 2), (c, 1)):
                    expected = bytes(int(i == index) for i in range(7))
                    self.assertEqual(p.view(), main)
                    self.assertEqual(p.book, expected)
                    self.assertEqual(p.view(flags=4), bytes(292))
                    self.assertEqual(p.roads, bytes(64))
                    self.assertEqual(p.book, expected)
                    for pose in (road.OTHER, road.CLOSED):
                        self.assertIsNone(p.view(pose))
                        self.assertEqual(p.book, expected)
                    for probe in (QUERY, avenue.QUERY, road.PROBE, NONE):
                        self.assertEqual(p.view(cmd=probe), main)
                        self.assertEqual(p.book, expected)
                        self.assertEqual(p.money, (0, 4))
                self.doCleanups()

    def test_book_follows_variable_traffic_and_fireworks(self):
        for public in (False, True):
            with self.subTest(public=public):
                a, b = self.pair(public)
                older = self.connect(3)
                older.view(cmd=avenue.QUERY)
                book = b.book
                pattern = struct.pack("<BBhhhH", 0, 0x62, 1500, 2000, 0, 36)
                a.view(cmd=pattern)
                self.clock.now += .125
                self.assertEqual(b.view()[0], 1)
                self.assertEqual(b.sky, (a.seat, pattern[1:], 125))
                self.assertEqual(b.book, book)
                older.view()
                self.assertEqual(older.sky, b.sky)
                self.assertIsNone(older.book)
                for p in (b, older):
                    p.view()
                    self.assertIsNone(p.sky)
                self.assertEqual(b.book, book)
                self.doCleanups()

    def offer(self, a, b, op, item):
        before = a.book, b.book
        self.assertEqual(a.act(op, item, b.seat), 1)
        b.view()
        ticket = a.home[-1]
        self.assertTrue(ticket)
        self.assertEqual(a.home[6:], (1, item, b.seat, ticket))
        self.assertEqual(b.home[6:], (2, item, a.seat, ticket))
        self.assertEqual((a.detail[0], b.detail[0]), (op, op))
        self.assertEqual((a.book, b.book), before)
        return ticket

    def test_private_gift_and_swap_require_specific_consent(self):
        a, b = self.pair()
        before = a.book, b.book
        declined = self.offer(a, b, CARD_GIVE, 0)
        self.assertEqual(b.act(CANCEL, target=declined), 1)
        a.view()
        self.assertEqual((a.book, b.book), before)
        ticket = self.offer(a, b, CARD_GIVE, 0)
        self.assertNotEqual(b.act(ACCEPT, 0, declined), 1)
        self.assertEqual((a.book, b.book), before)
        self.assertEqual(b.act(ACCEPT, 0, ticket), 1)
        a.view()
        self.assertEqual(a.book, bytes([1, 0, 0, 0, 1, 0, 0]))
        self.assertEqual(b.book, bytes([1, 2, 1, 0, 0, 0, 0]))
        self.assertNotEqual(b.act(ACCEPT, 0, ticket), 1)
        swap = self.offer(a, b, CARD_SWAP + 1, 4)
        self.assertEqual(b.act(ACCEPT, 4, swap), 1)
        a.view()
        self.assertEqual(a.book, bytes([1, 1, 0, 0, 0, 0, 0]))
        self.assertEqual(b.book, bytes([1, 1, 1, 0, 1, 0, 0]))
        self.assertEqual((a.money[1], b.money[1]), (4, 4))
        self.assertEqual(self.club.house.honors(a.seat), 17)
        self.assertEqual(self.club.house.honors(b.seat), 6)
        a.sock.close()
        self.wait_leave(a.seat)
        self.assertNotIn(a.seat, self.club.card_seats)
        again = self.connect(1, returning=True)
        again.view(cmd=QUERY)
        again.view()
        self.assertEqual(again.book, a.book)

    def test_open_house_and_legacy_clients_cannot_trade(self):
        for public in (False, True):
            with self.subTest(public=public):
                a, b = self.pair(public)
                other = self.connect(3)
                other.view(cmd=avenue.QUERY)
                self.earn(other, 2)
                target = b if public else other
                initial = a.book, b.book
                for op in range(CARD_GIVE, CARD_SHOW):
                    self.assertNotEqual(a.act(op, 0, target.seat), 1)
                    self.assertFalse(self.club.house.pending)
                self.assertNotEqual(other.act(CARD_GIVE, 1, a.seat), 1)
                self.assertNotEqual(other.flat(CARD_SHOW, 1), 1)
                self.assertIsNone(other.book)
                if public:
                    self.assertNotEqual(a.act(INVITE, target=b.seat), 1)
                b.view()
                a.view()
                self.assertEqual((a.book, b.book), initial)
                self.assertNotEqual(a.act(CARD_SHOW, 4), 1)
                self.assertEqual(a.flat(CARD_SHOW, 4, pose=road.CLOSED), 1)
                self.assertEqual(a.book[5:], bytes([5, 0]))
                self.assertEqual(a.flat(CARD_SHOW, 5, pose=road.CLOSED), 1)
                self.assertEqual(a.book, initial[0])
                self.doCleanups()

    def test_distance_and_block_cancel_outstanding_swaps(self):
        a, b = self.pair()
        initial = a.book, b.book
        key = self.offer(a, b, CARD_SWAP + 1, 4)
        b.view((STREET, (8., 0., 0.)))
        self.assertNotEqual(b.act(ACCEPT, 4, key), 1)
        a.view()
        self.assertEqual((a.book, b.book), initial)
        key = self.offer(a, b, CARD_SWAP + 1, 4)
        self.assertEqual(b.act(BLOCK, target=a.seat), 9)
        self.assertNotEqual(b.act(ACCEPT, 4, key), 1)
        a.view()
        self.assertEqual((a.book, b.book), initial)
        self.assertFalse(self.club.house.pending)

    def test_frame_is_visible_only_to_an_admitted_visitor_in_4b(self):
        a, b = self.pair()
        outsider = self.connect(3)
        outsider.view(cmd=QUERY)
        self.assertEqual(a.flat(CARD_SHOW, 4, pose=road.CLOSED), 1)
        self.assertEqual(b.flat(CARD_SHOW, 1, pose=road.CLOSED), 1)
        a.view()
        b.view()
        self.assertNotEqual(a.act(CARD_GIVE, 4, b.seat), 1)
        key = self.offer(a, b, INVITE, 0)
        self.assertEqual(b.act(ACCEPT, target=key), 1)
        self.assertEqual(b.detail[0], VISIT)
        b.flat()
        self.assertEqual(b.book[5:], bytes([2, 0]))
        a.flat()
        b.flat()
        self.assertEqual(a.book, bytes([2, 0, 0, 0, 1, 5, 0]))
        self.assertEqual(b.book, bytes([0, 2, 1, 0, 0, 2, 5]))
        outsider.flat()
        self.assertEqual(outsider.book, BLANK)
        self.assertNotEqual(b.flat(CARD_SHOW, 2), 1)
        self.assertEqual(a.flat(CARD_SHOW, 0), 1)
        b.flat()
        self.assertEqual(b.book[5:], bytes([2, 1]))
        self.assertEqual(b.flat(CANCEL, target=key), 1)
        a.flat()
        self.assertEqual(a.book[5:], bytes([1, 0]))
        self.assertEqual(b.book[5:], bytes([2, 0]))


if __name__ == "__main__":
    unittest.main()
