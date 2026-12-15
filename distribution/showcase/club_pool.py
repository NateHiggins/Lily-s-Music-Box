"""Harukiya's one public rack. Run inside the music club's exchange lock."""

import math
import struct

# local invitation, target seat, match, last observed shot, aim, power, draw/strike
CUE = struct.Struct("<IIIIffB")
IDLE = bytes(CUE.size)
# match, players, echoed invitation, stroke, turn index, aim, power,
# rolling/drawing/paused, then five triples (table x, z, drop fraction)
FELT = struct.Struct("<IIIIIBffB15f")
EMPTY = bytes(FELT.size)
CENTRE = (-8.4, -2.0275, 21.455)
BAR = 4
START = ((-0.22, 0.12), (0.13, -0.18), (0.43, 0.17), (0.73, -0.28), (-0.02, -0.43))
DT = 1 / 240


class Rack:
    """Replicate the five-ball practice rules in metres and seconds."""

    def __init__(self):
        self.xy = [complex(x, z) for x, z in START]
        self.vel = [0j] * 5
        self.drop = [0.0] * 5
        self.turn = self.shots = 0
        self.angle = self.power = self.remainder = 0.0
        self.rolling = self.drawing = False

    def aim(self, angle, power, flags):
        if self.rolling or all(self.drop[1:]):
            return
        self.angle, self.power, self.drawing = angle, power, flags == 1
        if flags == 2 and power >= 0.059:
            self.vel[0] = complex(math.cos(angle), math.sin(angle)) * (
                0.22 + 2.03 * power
            )
            self.shots += 1
            self.rolling = True

    def advance(self, elapsed):
        if not self.rolling:
            return
        self.remainder += elapsed
        while self.remainder >= DT:
            self.remainder -= DT
            self.step()
            if not any(self.vel) and not any(0 < n < 1 for n in self.drop):
                if self.drop[0]:
                    self.respot()
                self.rolling = False
                self.power = self.remainder = 0.0
                self.turn ^= 1
                break

    def respot(self):
        p = complex(*START[0])
        for i in range(33):
            if all(
                self.drop[j] or abs(p - self.xy[j]) >= 0.0275 * 2.1 for j in range(1, 5)
            ):
                break
            p = complex(-0.63 + 0.14 * (i % 10), -0.30 + 0.15 * (i // 10))
        self.xy[0], self.drop[0] = p, 0.0

    def step(self):
        for i, v in enumerate(self.vel):
            if self.drop[i]:
                self.drop[i] = min(1.0, self.drop[i] + DT * 4)
                continue
            if not v:
                continue
            x, z = (self.xy[i] + v * DT).real, (self.xy[i] + v * DT).imag
            hole = complex(
                0 if abs(x) < 0.3 else math.copysign(0.84, x), math.copysign(0.49, z)
            )
            if abs(complex(x, z) - hole) <= 0.058:
                self.xy[i], self.drop[i], self.vel[i] = hole, 0.001, 0j
                continue
            v *= max(0.0, 1 - 0.42 * DT / abs(v))
            if abs(x) > 0.8225:
                x = math.copysign(0.8225, x)
                v = complex(-math.copysign(v.real * 0.82, x), v.imag)
            if abs(z) > 0.4725:
                z = math.copysign(0.4725, z)
                v = complex(v.real, -math.copysign(v.imag * 0.82, z))
            self.xy[i], self.vel[i] = complex(x, z), v
        for i in range(5):
            if self.drop[i]:
                continue
            for j in range(i + 1, 5):
                gap = self.xy[j] - self.xy[i]
                distance = abs(gap)
                if self.drop[j] or not 0.000001 < distance < 0.055:
                    continue
                normal = gap / distance
                correction = normal * (0.055 - distance) * 0.5
                self.xy[i] -= correction
                self.xy[j] += correction
                impact = ((self.vel[i] - self.vel[j]) * normal.conjugate()).real
                if impact > 0:
                    self.vel[i] -= normal * impact * 0.97
                    self.vel[j] += normal * impact * 0.97

    def state(self):
        return [
            n for i, p in enumerate(self.xy) for n in (p.real, p.imag, self.drop[i])
        ]


class Table:
    def __init__(self):
        self.match = 0
        self.players = ()
        self.offers = {}
        self.used = {}

    def leave(self, seat):
        if seat in self.players:
            for player in self.players:
                self.offers.pop(player, None)
            self.players = ()
        self.offers.pop(seat, None)

    def separate(self, a, b):
        if a in self.players and b in self.players:
            self.leave(a)
        for sender, target in ((a,b), (b,a)):
            if self.offers.get(sender, (0,0))[1] == target:
                self.offers.pop(sender, None)

    def disconnect(self, seat):
        self.leave(seat)
        self.used.pop(seat, None)
        for player, (_, target) in list(self.offers.items()):
            if target == seat:
                self.offers.pop(player, None)

    @staticmethod
    def near(club, seat, now):
        row = club.rows.get(seat)
        return (
            row
            and row[5] == BAR
            and now - club.last[seat] < 3
            and math.dist(CENTRE, row[1:4]) <= 4
        )

    def exchange(self, club, seat, raw, now):
        token, target, match, shot, angle, power, flags = CUE.unpack(raw)
        if not abs(angle) <= 3.15 or not 0 <= power <= 1 or flags > 2:
            raise ValueError("invalid cue")
        for player in self.players:
            if not self.near(club, player, now):
                self.leave(player)
                break
        if not self.near(club, seat, now):
            self.leave(seat)
            return EMPTY
        if not token or target == seat or self.offers.get(seat) != (token, target):
            self.leave(seat)
        if not self.players:
            if (
                token
                and token > self.used.get(seat, 0)
                and target != seat
                and target in club.rows
                and not club.house.apart(seat, target)
            ):
                self.offers[seat] = (token, target)
                other = self.offers.get(target)
                if other and other[1] == seat and self.near(club, target, now):
                    self.match += 1
                    self.players = (target, seat)
                    self.used.update({seat: token, target: other[0]})
                    self.rack = Rack()
                    self.last = now
                    self.deadline = now + 90
                    self.offers = {n: self.offers[n] for n in self.players}
            if not self.players:
                sender = next(
                    (
                        n
                        for n, (_, t) in self.offers.items()
                        if t == seat and self.near(club, n, now)
                    ),
                    0,
                )
                return FELT.pack(0, sender, 0, token, 0, 0, 0.0, 0.0, 0, *([0.0] * 15))
        if now >= self.deadline:
            self.leave(self.players[0])
            return EMPTY
        if any(club.house.apart(seat, p) for p in self.players):
            return EMPTY
        rack = self.rack
        paused = any(club.rows[n][6] & 4 for n in self.players)
        if not paused:
            rack.advance(max(0.0, now - self.last))
            if (
                seat == self.players[rack.turn]
                and match == self.match
                and shot == rack.shots
            ):
                before = rack.shots
                rack.aim(angle, power, flags)
                if rack.shots != before:
                    self.deadline = now + 90
        self.last = now
        status = int(rack.rolling) | (2 * int(rack.drawing)) | (4 * int(paused))
        return FELT.pack(
            self.match,
            *self.players,
            token,
            rack.shots,
            rack.turn,
            rack.angle,
            rack.power,
            status,
            *rack.state(),
        )
