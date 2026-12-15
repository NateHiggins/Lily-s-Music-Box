"""Persistent, server-owned 4B collections. The club lock serializes commands."""

import hashlib
import hmac
import math
import secrets
import sqlite3
import struct

# op, item, expected personal revision, target seat or exact offer id
ACTION = struct.Struct("<BBII")
# revision, wallet, owned, installed, stamp mask, result, direction, item, peer, offer
HOME = struct.Struct("<IBBBBBBBII")
NONE = ACTION.pack(0, 0, 0, 0)
BUY, PLACE, PACK, GIVE, ACCEPT, CANCEL = range(1, 7)


class House:
    def __init__(self, path):
        self.db = sqlite3.connect(path / "house.sqlite", check_same_thread=False)
        self.db.executescript("""
            CREATE TABLE IF NOT EXISTS club(id INTEGER PRIMARY KEY, salt BLOB);
            CREATE TABLE IF NOT EXISTS resident(
                id BLOB PRIMARY KEY, secret BLOB NOT NULL, rev INTEGER DEFAULT 0,
                pennies INTEGER DEFAULT 4 CHECK(pennies>=0), owned INTEGER DEFAULT 0,
                placed INTEGER DEFAULT 0 CHECK((placed & owned)=placed), stamps INTEGER DEFAULT 0);
        """)
        with self.db:
            self.db.execute(
                "INSERT OR IGNORE INTO club VALUES(1,?)", (secrets.token_bytes(16),)
            )
        self.salt = self.db.execute("SELECT salt FROM club WHERE id=1").fetchone()[0]
        self.people = {}
        self.pending = {}

    def key(self, identity):
        row = self.db.execute(
            "SELECT secret FROM resident WHERE id=?", (identity,)
        ).fetchone()
        return row[0] if row else None

    def register(self, seat, identity, answer, nonce):
        key = self.key(identity)
        if identity in self.people.values():
            raise ValueError("already seated")
        if key is None:
            if not hmac.compare_digest(hashlib.sha256(answer).digest(), identity):
                raise ValueError("registration")
            with self.db:
                self.db.execute(
                    "INSERT INTO resident(id,secret) VALUES(?,?)", (identity, answer)
                )
        elif not hmac.compare_digest(hmac.digest(key, nonce, "sha256"), answer):
            raise ValueError("return")
        self.people[seat] = identity

    def stats(self, seat):
        return self.db.execute(
            "SELECT rev,pennies,owned,placed,stamps FROM resident WHERE id=?",
            (self.people[seat],),
        ).fetchone()

    def royalty(self, group, zone):
        with self.db:
            for seat in group:
                if seat in self.people:
                    self.db.execute(
                        "UPDATE resident SET pennies=pennies+2, stamps=stamps|?, rev=rev+1 WHERE id=? AND (stamps & ?)=0",
                        (1 << zone, self.people[seat], 1 << zone),
                    )

    def cancel(self, seat):
        gift = self.pending.pop(seat, None)
        if gift:
            self.pending.pop(gift[1] if gift[0] == seat else gift[0], None)

    @staticmethod
    def near(club, a, b, now):
        left, right = club.rows.get(a), club.rows.get(b)
        return (
            left
            and right
            and left[5] == right[5] != 255
            and not ((left[6] | right[6]) & 4)
            and max(now - club.last[a], now - club.last[b]) < 1.0
            and math.dist(left[1:4], right[1:4]) <= 4.0
        )

    def command(self, club, seat, raw, now):
        op, i, rev, target = ACTION.unpack(raw)
        gift = self.pending.get(seat)
        if gift and (now >= gift[4] or not self.near(club, gift[0], gift[1], now)):
            self.cancel(seat)
        result = 0
        if op:
            with self.db:
                result = self.apply(club, seat, op, i, rev, target, now)
        gift = self.pending.get(seat)
        if not gift:
            return HOME.pack(*self.stats(seat), result, 0, 0, 0, 0)
        a, b, item, serial, _ = gift
        return HOME.pack(
            *self.stats(seat),
            result,
            1 if seat == a else 2,
            item,
            b if seat == a else a,
            serial
        )

    def apply(self, club, seat, op, i, rev, target, now):
        version, coins, owned, placed, _ = self.stats(seat)
        if op in (PLACE, PACK) and club.rows[seat][5] != 255:
            return 2
        if i >= 6 or rev != version:
            return 2
        bit = 1 << i
        identity = self.people[seat]
        gift = self.pending.get(seat)
        if op == CANCEL and gift and target == gift[3]:
            self.cancel(seat)
        elif (
            op == ACCEPT
            and gift
            and gift[1] == seat
            and gift[2] == i
            and gift[3] == target
        ):
            sender = gift[0]
            _, _, stock, installed, _ = self.stats(sender)
            if owned & bit or not stock & bit or installed & bit:
                return 2
            self.db.execute(
                "UPDATE resident SET owned=owned-?,rev=rev+1 WHERE id=?",
                (bit, self.people[sender]),
            )
            self.db.execute(
                "UPDATE resident SET owned=owned+?,rev=rev+1 WHERE id=?",
                (bit, identity),
            )
            self.cancel(seat)
            return 1
        elif gift:
            return 3
        elif op == GIVE:
            if (
                seat == target
                or target not in self.people
                or target in self.pending
                or not self.near(club, seat, target, now)
                or not owned & bit
                or placed & bit
            ):
                return 4
            if self.stats(target)[2] & bit:
                return 5
            self.pending[seat] = self.pending[target] = (
                seat,
                target,
                i,
                secrets.randbelow(2**32 - 1) + 1,
                now + 20,
            )
        elif op == BUY and not owned & bit:
            if coins < 2:
                return 6
            self.db.execute(
                "UPDATE resident SET pennies=pennies-2,owned=owned|? WHERE id=?",
                (bit, identity),
            )
        elif op == PLACE and owned & bit and not placed & bit:
            self.db.execute(
                "UPDATE resident SET placed=placed|? WHERE id=?", (bit, identity)
            )
        elif op == PACK and placed & bit:
            self.db.execute(
                "UPDATE resident SET placed=placed-? WHERE id=?", (bit, identity)
            )
        else:
            return 2
        self.db.execute("UPDATE resident SET rev=rev+1 WHERE id=?", (identity,))
        return 1
