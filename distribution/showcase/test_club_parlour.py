"""Independent TCP clients meeting in a private 4B parlour."""

import unittest

from club_house import (
    ACCEPT, ACTION, ARRANGE, BLOCK, BUY, CANCEL, CARD_GIVE, CARD_SHOW, DETAIL,
    GIVE, HARMONY, HOME, INVITE, NONE, PACK, PLACE, PUNCH, STREET, VISIT,
)
from club_pool import FELT
import orison_club as host
import test_club_avenue_wire as avenue
import test_club_card_wire as cards
import test_club_gallery as gallery

# Literal client-side values, independent of the host's capability flags.
GATHER = 67
MEMORY = ACTION.pack(0, 0x54, 0, 0)
PARLOUR = ACTION.pack(0, 0x55, 0, 0)
ROSTER = host.HEADER.size + HOME.size + DETAIL.size + FELT.size + host.SHOW.size


class Guest(avenue.Visitor):
    suffix = 0
    act = cards.Collector.act
    flat = cards.Collector.flat

    def view(self, pose=cards.STEPS, cmd=NONE, flags=0, dial=0):
        self.sock.dial = dial
        super().view(pose, cmd, flags)
        raw = self.sock.reply
        header = host.HEADER.unpack_from(raw)
        self.home = HOME.unpack_from(raw, host.HEADER.size)
        self.detail = DETAIL.unpack_from(raw, host.HEADER.size + HOME.size)
        self.visible = {
            host.ROW.unpack_from(raw, ROSTER + i * host.ROW.size)[0] for i in range(header[2])
        }
        self.music = header[5] & 7
        self.notes = bytes(note & 63 for note in header[8])
        self.layout = gallery.card(header[8][:16])
        self.wall = gallery.card(header[8][16:])
        # A probe is answered in the previous format, even on upgrade.
        self.book = host.read_exact(self.sock, self.suffix) if self.suffix else b""
        if cmd in (MEMORY, PARLOUR):
            self.live = self.enabled = self.main_road = True
            self.suffix = 7 + int(self.public)
        return self.home[5]

    def read(self, key, value=0, **options):
        self.view(cards.INSIDE, gallery.query(key, value), dial=cards.ROOM, **options)
        return self.wall


class ParlourTests(unittest.TestCase):
    start = cards.CardWire.start
    serve = cards.CardWire.serve
    connect = cards.CardWire.connect
    wait_leave = cards.CardWire.wait_leave
    earn = cards.CardWire.earn

    def client(self, sock):
        client = Guest(cards.HouseholdSocket(sock))
        client.public = self.club.open_house
        return client

    def seats(self, count=4, public=False):
        self.start(public)
        team = [self.a, self.b] + [self.connect(i) for i in range(3, count + 1)]
        for person in team:
            person.view(cmd=PARLOUR)
            self.assertEqual(person.status, 238)
            self.assertEqual(person.book, b"")
        return team

    def invite(self, guest, count=2):
        a = self.a
        self.assertEqual(a.act(GATHER, target=guest.seat), 1)
        guest.view()
        item, key = 0x80 | count, guest.home[-1]
        self.assertTrue(key)
        self.assertEqual(guest.detail[0], INVITE)
        self.assertEqual(guest.home[6:], (2, item, a.seat, key))
        if count == 2:
            self.assertEqual(a.detail[0], INVITE)
            self.assertEqual(a.home[6:], (1, item, guest.seat, key))
        else:
            self.assertEqual(a.detail[0], VISIT)
            self.assertEqual(a.home[6:], (1, 0x88 | (count - 1), self.b.seat, self.room))
            self.assertNotEqual(key, self.room)
        return item, key

    def gather(self, *guests):
        for count, guest in enumerate(guests, 2):
            offer = self.invite(guest, count)
            self.assertEqual(guest.act(ACCEPT, *offer), 1)
            if count == 2:
                self.room = guest.home[-1]
                self.assertTrue(self.room)
            self.assertEqual(guest.detail[:2], (VISIT, 0))
            self.assertEqual(guest.home[6:], (2, 0x80 | count, self.a.seat, self.room))
            self.a.view()
            self.assertEqual(self.a.home[6:], (1, 0x80 | count, guests[0].seat, self.room))
        return self.room

    def shared(self, *members):
        for p in members:
            p.read(self.room, gallery.DUCK if p == self.a else 0)
            self.assertEqual(p.detail[:2], (VISIT, 1))
            self.assertEqual(p.home[7], 0x80 | len(members))
            self.assertEqual(p.home[-1], self.room)
            self.assertEqual(p.visible, {m.seat for m in members})

    def empty(self, *people):
        for p in people:
            p.view()
            self.assertEqual((p.detail[0], p.home[6]), (0, 0))
        self.assertFalse(self.club.house.pending)
        self.assertFalse(self.club.house.arrived)
        self.assertFalse(self.club.displays)

    def test_opt_in_is_exact_bilateral_and_never_upgrades_an_ordinary_pair(self):
        self.start(False)
        a, b = self.a, self.b
        a.view(cmd=ACTION.pack(0, 0x55, 0, 1))
        self.assertEqual(a.status, 0)
        a.view(cmd=PARLOUR)
        self.assertEqual((a.status, a.book), (238, b""))
        b.view(cmd=MEMORY)
        self.assertEqual((b.status, b.book), (236, b""))
        self.assertNotEqual(a.act(GATHER, target=b.seat), 1)
        self.assertNotEqual(b.act(GATHER, target=a.seat), 1)
        self.assertEqual((a.book, b.book), (bytes(7), bytes(7)))
        self.assertEqual(a.act(INVITE, target=b.seat), 1)
        key = a.home[-1]
        b.view()
        self.assertEqual(b.home[6:], (2, 0, a.seat, key))
        self.assertEqual(b.act(ACCEPT, target=key), 1)
        b.view(cmd=PARLOUR)
        self.assertEqual((b.status, b.book), (238, bytes(7)))
        c = self.connect(3)
        c.view(cmd=PARLOUR)
        self.assertNotEqual(a.act(GATHER, target=c.seat), 1)
        a.flat()
        b.flat()
        self.assertEqual(b.detail[:2], (VISIT, 1))
        self.assertEqual(b.home[6:], (2, 0, a.seat, key))
        self.assertEqual(a.flat(CANCEL, target=key), 1)
        self.empty(a, b, c)
        self.gather(b, c)

    def test_pair_shares_only_while_both_are_live_inside_4b(self):
        a, b = self.seats(2)
        for op, item, target in ((BUY, 5, 0), (PLACE, 5, 0), (PUNCH, 0, 63)):
            self.assertEqual(a.flat(op, item, target), 1)
        a.view()
        self.assertEqual(a.act(INVITE, target=b.seat), 1)
        key = a.home[-1]
        self.assertEqual(b.act(ACCEPT, target=key), 1)
        a.flat()
        b.flat()
        for away, waiting in ((b, a), (a, b)):
            for pose, flags in ((cards.INSIDE, 4), ((cards.INSIDE[0], (6.1, -73.8, -3.6)), 0)):
                away.view(pose, flags=flags, dial=host.ROOM)
                self.assertFalse(away.visible)
                waiting.flat()
                self.assertNotIn(away.seat, waiting.visible)
                for player in (a, b):
                    self.assertEqual(player.detail, (VISIT, 0, 0, 0))
                self.assertEqual(b.notes, bytes(32))
                away.flat()
                waiting.flat()
                self.assertEqual(b.notes[0], 63)
                for player in (a, b):
                    self.assertEqual(player.visible, {a.seat, b.seat})
                    self.assertEqual(player.home[-1], key)
                    self.assertEqual(player.detail[:3], (VISIT, 1, 32))

    def test_public_preserves_openings_byte_but_never_admits_visitors(self):
        a, b = self.seats(2, public=True)
        for cmd in (NONE, MEMORY, PARLOUR, NONE):
            a.view(cmd=cmd)
            self.assertEqual(a.book, bytes(8))
        self.assertNotEqual(a.act(GATHER, target=b.seat), 1)
        self.assertNotEqual(b.act(GATHER, target=a.seat), 1)
        self.assertEqual(b.read(123), gallery.OWN)
        self.assertEqual(b.book, bytes(8))
        self.empty(a, b)

    def test_one_nearby_named_candidate_must_consent_to_this_invitation(self):
        a, b, c = self.seats(3)
        for target in (0, a.seat, 999):
            self.assertNotEqual(a.act(GATHER, target=target), 1)
        self.assertNotEqual(a.view(cmd=ACTION.pack(GATHER, 0, 1, b.seat)), 1)
        b.view((STREET, (4.1, 0., 0.)))
        self.assertNotEqual(a.act(GATHER, target=b.seat), 1)
        b.view(flags=4)
        self.assertNotEqual(a.act(GATHER, target=b.seat), 1)
        b.view()
        item, key = self.invite(b)
        self.assertNotEqual(a.act(GATHER, target=c.seat), 1)
        self.assertNotEqual(c.act(ACCEPT, item, key), 1)
        self.assertNotEqual(a.act(ACCEPT, item, key), 1)
        self.assertNotEqual(b.act(ACCEPT, 0, key), 1)
        for action in (ACCEPT, CANCEL):
            self.assertNotEqual(b.act(action, item, key ^ 1), 1)
        self.assertEqual(b.act(CANCEL, item, key), 1)
        self.empty(a, b, c)
        new = self.invite(b)
        self.assertNotEqual(b.act(ACCEPT, item, key), 1)
        self.assertEqual(a.act(CANCEL, *new), 1)
        self.assertNotEqual(b.act(ACCEPT, *new), 1)
        self.empty(a, b)

    def test_twenty_seconds_expires_even_while_both_continue_polling(self):
        a, b, c = self.seats(3)
        self.gather(b)
        offer = self.invite(c, 3)
        # Keep the host and candidate within range. Otherwise the one-second
        # lost heartbeat rule, not the consent deadline, would end the offer.
        for _ in range(26):
            self.clock.now += .75
            a.view()
            c.view()
            self.assertEqual(c.detail[0], INVITE)
        self.clock.now += .5
        self.assertNotEqual(c.act(ACCEPT, *offer), 1)
        self.assertEqual(c.detail[0], 0)
        for p in (a, b):
            p.view()
            self.assertEqual((p.detail[0], p.home[7], p.home[-1]), (VISIT, 0x82, self.room))

    def test_parallel_rooms_at_identical_coordinates_do_not_mix(self):
        a, b, c, d, e, f = self.seats(6)
        left = self.gather(b, c)
        for count, guest in enumerate((e, f), 2):
            self.assertEqual(d.act(GATHER, target=guest.seat), 1)
            guest.view()
            self.assertEqual(guest.act(ACCEPT, 0x80 | count, guest.home[-1]), 1)
        right = f.home[-1]
        for p in (c, b, f, e):
            p.flat()
        a.read(left, gallery.DUCK)
        d.read(right, gallery.LAST)
        for p in (b, c):
            self.assertEqual(p.read(left), 0x4D000000 | gallery.DUCK)
            self.assertEqual(p.visible, {a.seat, b.seat, c.seat})
            self.assertEqual(p.read(right, gallery.tap(1, 12)), gallery.OWN)
        for p in (e, f):
            self.assertEqual(p.read(right), 0x4D000000 | gallery.LAST)
            self.assertEqual(p.visible, {d.seat, e.seat, f.seat})
        self.assertEqual(a.flat(CANCEL, 0x83, left), 1)
        self.assertEqual(f.read(right, gallery.tap(1, 12)),
                         0x4D000000 | gallery.LAST | gallery.ring(1, 12))
        self.assertEqual(set(self.club.displays), {d.seat})

    def test_addition_cannot_survive_host_stall_guest_arrival_or_disconnect(self):
        a, b, c = self.seats(3)
        self.gather(b)
        offer = self.invite(c, 3)
        self.clock.now += .5
        c.view()
        self.clock.now += .5
        a.view()
        self.assertNotEqual(c.act(ACCEPT, *offer), 1)
        self.invite(c, 3)
        c.sock.close()
        self.wait_leave(c.seat)
        again = self.connect(3, returning=True)
        again.view(cmd=PARLOUR)
        offer = self.invite(again, 3)
        b.flat()
        self.assertNotEqual(again.act(ACCEPT, *offer), 1)
        self.assertNotEqual(a.act(GATHER, target=again.seat), 1)
        a.flat()
        self.shared(a, b)

    def test_guest_silence_hides_only_that_seat_and_expiry_closes_every_seat(self):
        a, b, c, d = self.seats()
        key = self.gather(b, c, d)
        for p in (a, b, c, d):
            p.flat()
        self.shared(a, b, c, d)
        self.clock.now += .75
        a.read(key, gallery.DUCK)
        c.flat()
        d.flat()
        self.clock.now += .75
        for p in (c, d):
            self.assertEqual(p.read(key), 0x4D000000 | gallery.DUCK)
            self.assertEqual(p.visible, {a.seat, c.seat, d.seat})
        b.flat()
        self.shared(a, b, c, d)
        self.clock.now += 1198.5
        self.assertEqual(d.read(key), gallery.OWN)
        self.assertFalse(d.visible)
        self.empty(a, b, c, d)

    def test_newcomers_can_arrive_first_but_never_meet_without_the_host(self):
        a, b, c, d, stranger = self.seats(5)
        key = self.gather(b, c, d)
        self.assertNotEqual(a.act(GATHER, target=stranger.seat), 1)
        self.assertNotEqual(c.act(GATHER, target=stranger.seat), 1)
        self.assertNotEqual(stranger.act(ACCEPT, 0x84, key), 1)
        for p in (d, c, d, stranger):
            self.assertEqual(p.read(key), gallery.OWN)
            self.assertEqual(p.detail[1], 0)
            self.assertFalse(p.visible)
        a.read(key, gallery.DUCK)
        for p in (d, c):
            self.assertEqual(p.read(key), 0x4D000000 | gallery.DUCK)
            self.assertEqual(p.visible, {a.seat, c.seat, d.seat})
        b.flat()
        self.shared(a, b, c, d)
        self.assertEqual(stranger.read(key, gallery.tap(1)), gallery.OWN)
        self.assertFalse(stranger.visible)
        a.read(key, gallery.DUCK, flags=4)
        for p in (b, c, d):
            self.assertEqual(p.read(key), gallery.OWN)
            self.assertFalse(p.visible)
            self.assertEqual(p.detail[1], 0)
        a.flat()
        self.shared(a, b, c, d)

    def test_paused_guest_is_private_and_can_leave_while_checking_records(self):
        a, b, c, d = self.seats()
        self.earn(a, 1)
        for op, item, target in (
            (BUY, 5, 0), (PLACE, 5, 0), (PUNCH, 0, 63), (CARD_SHOW, 0, 0),
        ):
            self.assertEqual(a.flat(op, item, target), 1)
        a.view()
        self.assertEqual(b.act(BUY, 3), 1)
        key = self.gather(b, c, d)
        for p in (a, b, c, d):
            p.flat()
        self.assertNotEqual(b.flat(PLACE, 3), 1)
        a.read(key, gallery.DUCK)
        self.assertEqual(b.read(key, flags=4), gallery.OWN)
        self.assertEqual(b.detail, (VISIT, 0, 0, 0))
        self.assertEqual((b.book, b.notes), (bytes(7), bytes(32)))
        self.assertFalse(b.visible)
        for p in (c, d):
            self.assertEqual(p.read(key), 0x4D001000 | gallery.DUCK)
            self.assertEqual(p.visible, {a.seat, c.seat, d.seat})
            self.assertEqual((p.book[-1], p.notes[0]), (1, 63))
        self.assertEqual(b.act(CANCEL, 0x84, key, pose=cards.INSIDE,
                               dial=host.ROOM | host.PRESSINGS), 1)
        self.shared(a, c, d)
        self.assertEqual(b.read(key), gallery.OWN)

    def test_wall_taps_have_per_guest_sequences_and_one_shared_cooldown(self):
        a, b, c, d = self.seats()
        key = self.gather(b, c, d)
        for p in (b, c, d):
            p.flat()
        host_wall = 0x4E000000 | gallery.DUCK
        visitor_wall = 0x4D000000 | gallery.DUCK
        self.assertEqual(a.read(key, gallery.DUCK), host_wall)
        self.assertEqual(c.read(key ^ 1, gallery.tap(1)), gallery.OWN)
        self.assertEqual(c.read(key, gallery.LAST), visitor_wall)
        self.assertEqual(c.read(key, gallery.tap(1)), visitor_wall | gallery.ring(1))
        self.assertEqual(b.read(key, gallery.tap(1)), visitor_wall | gallery.ring(1))
        self.assertEqual(a.read(key, gallery.DUCK), host_wall | gallery.ring(1))
        self.clock.now += .75
        self.assertEqual(c.read(key, gallery.tap(1)), visitor_wall)
        self.assertEqual(b.read(key, gallery.tap(1)), visitor_wall)
        self.assertEqual(d.read(key, gallery.tap(1)), visitor_wall | gallery.ring(2))
        self.assertEqual(a.read(key, gallery.DUCK), host_wall | gallery.ring(2))
        self.assertEqual(c.read(key), visitor_wall | gallery.ring(2))

    def test_only_host_edits_furniture_picture_and_roll_no_group_duet(self):
        a, b, c, d, outsider = self.seats(5)
        for i, person in enumerate((a, b, c, d, outsider)):
            self.earn(person, 1 << i)
            for op, item, target in (
                (BUY, 5, 0), (PLACE, 5, 0), (ARRANGE, 5, i),
                (PUNCH, 0, 11 + i), (CARD_SHOW, i, 0),
            ):
                self.assertEqual(person.flat(op, item, target), 1)
            person.view()
        key = self.gather(b, c, d)
        for p in (a, b, c, d):
            p.flat()
        for p in (a, b, c, d):
            self.assertNotEqual(p.flat(HARMONY, 1, key), 1)
        self.assertEqual(a.flat(ARRANGE, 5, 14), 1)
        self.assertEqual(a.flat(PUNCH, 0, 63), 1)
        for p in (b, c, d):
            saved = p.home[:5]
            for op, item, target in (
                (BUY, 0, 0), (ARRANGE, 5, 7), (PACK, 5, 0), (PUNCH, 0, 62), (CARD_SHOW, 5, 0),
            ):
                self.assertNotEqual(p.flat(op, item, target), 1)
            p.read(key)
            self.assertEqual(p.home[:5], saved)
            self.assertEqual(p.detail[:3], (VISIT, 1, 32))
            self.assertEqual(p.layout, 0x4BE77777)
            self.assertEqual(p.music, 4)
            self.assertEqual(p.notes, bytes([63]) + bytes(31))
            self.assertEqual(p.book[-1], 1)
        outsider.read(key)
        self.assertEqual(outsider.book[-1], 0)
        self.assertEqual(outsider.layout, 0x4B477777)
        self.assertEqual(outsider.notes, bytes([15]) + bytes(31))
        self.assertEqual(a.flat(CANCEL, a.home[7], key), 1)
        for i, p in enumerate((b, c, d), 1):
            p.read(key)
            self.assertEqual(p.layout, 0x4B077777 | i << 20)
            self.assertEqual(p.notes, bytes([11 + i]) + bytes(31))
            self.assertEqual(p.book[5:], bytes([i + 1, 0]))
            self.assertFalse(p.visible)
        self.empty(a, b, c, d)

    def test_trades_refused_and_membership_changes_revoke_an_outstanding_offer(self):
        a, b, c, d = self.seats()
        for p in (a, b):
            self.earn(p, 1, 1)
            self.assertEqual(p.act(BUY, 0), 1)
        self.gather(b)
        for p in (a, b):
            for op in (GIVE, CARD_GIVE, INVITE):
                self.assertNotEqual(p.act(op, target=d.seat), 1)
            self.assertEqual(p.book[0], 2)
        invitation = self.invite(c, 3)
        b.view()
        self.assertEqual(b.home[7], 0x8A)
        self.assertNotEqual(a.act(GATHER, target=d.seat), 1)
        self.assertEqual(b.act(CANCEL, b.home[7], self.room), 1)
        self.assertNotEqual(c.act(ACCEPT, *invitation), 1)
        self.empty(a, b, c, d)
        self.assertEqual(b.act(GIVE, target=d.seat), 1)

    def test_blocks_between_guests_prevent_joins_and_revoke_shared_access(self):
        a, b, c, d, other = self.seats(5)
        key = self.gather(b)
        self.assertEqual(b.act(BLOCK, target=other.seat), 9)
        self.assertNotEqual(a.act(GATHER, target=other.seat), 1)
        proposal = self.invite(c, 3)
        self.assertEqual(c.act(BLOCK, target=b.seat), 9)
        self.assertNotEqual(c.act(ACCEPT, *proposal), 1)
        self.assertNotEqual(a.act(GATHER, target=c.seat), 1)
        self.assertEqual(d.act(ACCEPT, *self.invite(d, 3)), 1)
        for p in (a, b, d):
            p.flat()
        self.shared(a, b, d)
        self.assertEqual(d.flat(BLOCK, target=b.seat), 9)
        self.assertEqual(d.read(key), gallery.OWN)
        self.assertFalse(d.visible)
        self.shared(a, b)
        self.assertEqual(a.flat(BLOCK, target=b.seat), 9)
        self.assertEqual(b.read(key), gallery.OWN)
        self.empty(a, b, c, d)

    def test_first_guest_disconnect_and_reconnect_cannot_inherit_access(self):
        a, b, c, d = self.seats()
        key = self.gather(b, c, d)
        for p in (a, b, c, d):
            p.flat()
        self.shared(a, b, c, d)
        b.sock.close()
        self.wait_leave(b.seat)
        self.shared(a, c, d)
        self.assertEqual(a.home[8], c.seat)
        again = self.connect(2, returning=True)
        again.view(cmd=PARLOUR)
        self.assertNotEqual(again.seat, b.seat)
        self.assertEqual(again.read(key), gallery.OWN)
        self.assertFalse(again.visible)
        self.assertEqual(c.flat(CANCEL, c.home[7], key), 1)
        self.shared(a, d)
        self.assertEqual(c.read(key), gallery.OWN)
        self.assertFalse(c.visible)
        a.sock.close()
        self.wait_leave(a.seat)
        self.assertEqual(d.read(key), gallery.OWN)
        self.assertFalse(d.visible)
        self.empty(d, again)

    def test_leaving_the_flat_releases_guest_or_closes_entire_visit_for_host(self):
        a, b, c, d = self.seats()
        key = self.gather(b, c, d)
        for p in (b, c, d, a):
            p.flat()
        d.view()
        self.shared(a, b, c)
        self.assertEqual(d.read(key), gallery.OWN)
        self.assertFalse(d.visible)
        a.view()
        self.empty(a, b, c, d)
        new = self.gather(b, c, d)
        self.assertNotEqual(new, key)
        self.assertNotEqual(c.act(CANCEL, 0x84, key), 1)
        self.assertEqual(a.act(CANCEL, 0x84, new), 1)
        self.empty(a, b, c, d)


if __name__ == "__main__":
    unittest.main()
