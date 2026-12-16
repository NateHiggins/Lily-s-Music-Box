"""The venue sets the date. The service clock still runs trains and scores games."""

import datetime as dt
from functools import lru_cache
import json
import math
from pathlib import Path

import club_outings as outings


def minute_at(local):
    return (outings.day_index(local) * 1440 + local.hour * 60 + local.minute
            + (local.second + local.microsecond / 1e6) / 60)


@lru_cache(maxsize=1)
def stops():
    source = Path(__file__).resolve()
    path = source.with_name("outing_stops.json")
    if not path.is_file():
        path = source.parents[2] / "game/showcase/v4/outing_stops.json"
    return json.loads(path.read_text(encoding="utf-8"))


@lru_cache(maxsize=365)
def score(day):
    zone = outings.ROUTE[day % len(outings.ROUTE)]
    before = sum(outings.ROUTE[n % len(outings.ROUTE)] == zone for n in range(day))
    choices = stops()[zone]
    spot = choices[before % len(choices)]
    # A change of key by season, six variable beats and a return to the tonic.
    # The multiplier is odd, so the middle phrase never repeats in a year.
    code = (day * 1579 + 937) % 4096
    notes = (day % 4, *((code >> (n * 2)) & 3 for n in range(6)), 0)
    return zone, spot, notes


class Almanac:
    def __init__(self, club):
        self.book = outings.Outings(club)
        self.parts = {}
        self.today = None
        self.local = dt.datetime.now

    def drop(self, seat):
        self.book.drop(seat)
        self.parts.pop(seat, None)

    def play(self, club, seat, button, today, now):
        if button not in range(10):
            raise ValueError("bad outing input")
        if self.today != today:
            self.parts.clear()
            self.today = today
        # STAMP is never forwarded from the wire until the phrase is complete.
        control = button if button in (1, 2, 3, 5) else 0
        answer = self.book.answer(club, seat, control, today, now)
        peer, phase, flags, _, _ = outings.REPLY.unpack(answer)
        zone, spot, notes = score(outings.day_index(today))

        def there(n):
            row = club.rows.get(n)
            return (row and row[5] == zone and not row[6] & 4
                    and math.dist(row[1:4], spot["target"]) <= spot["radius"])

        arrival = int(bool(there(seat)))
        if peer and arrival and there(peer) and club.house.near(club, seat, peer, now):
            arrival = 2
        # A fresh pairing cannot inherit notes from an earlier encounter.
        pair = self.book.pairs.get(seat)
        old, step = self.parts.get(seat, (None, 0))
        if pair is not old:
            step = 0
        if phase in (4, 5):
            step = 8
        ready = (phase == 3 and arrival == 2) if peer else arrival == 1

        def turn():
            if not ready or step >= len(notes):
                return 0
            return 1 if not peer or (seat < peer) == (step % 2 == 0) else 2

        feedback = 0
        if button >= 6:
            if turn() != 1:
                feedback = 3
            elif button - 6 == notes[step]:
                step += 1
            else:
                feedback = 1
        elif button == 4:
            if ready and step == 8:
                answer = self.book.answer(club, seat, 4, today, now, spot=spot)
                if not answer[5] & 4:
                    feedback = 3
            else:
                feedback = 2
        self.parts[seat] = pair, step
        if peer:
            self.parts[peer] = pair, step
        return answer + bytes([step, turn(), arrival, feedback])
