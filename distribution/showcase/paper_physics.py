"""One club Paper Jam playfield. Positions and velocities use the 1.8 mm
drawing units of game/showcase/paper_jam.gd. The club owns the clock and
credit, so this simulation never reads player profiles or accepts a score.
"""

import math

HZ = 240
DT = 1 / HZ
RAILS = ((192, 350), (192, 94), (240, 46), (470, 46), (516, 92),
         (516, 470), (482, 470), (482, 109))
PINS = ((272, 146), (402, 146), (337, 228))
HINGES = ((250, 397), (424, 397))
SERVE = (499., 426.)

# Wire stamps, visible while bonus > 0. The client supplies lettering.
NONE, EARLY_BIRD, CHAIN, FILED, SURPLUS, PTO, ELIMINATED, RETURN = range(8)


class Table:
    def __init__(self):
        self.balls = 3
        self.points = self.lights = self.shift = 0
        self.rescued = False
        self.returns = 0  # bits 0 and 1 record genuine upward returns this credit
        self.spin = self.bonus = 0.
        self.stamp = NONE
        self.held = [False, False]
        self.lift = [0., 0.]
        self._spring = False
        self._serve()

    def _serve(self):
        self.x, self.y = self._slow = SERVE
        self.vx = self.vy = 0.
        self.waiting = True
        self.pulling = self.gate_open = self.skill = False
        self.charge = self.overtime = self._stranded = 0.
        self._previous = -1
        self.streak = 0
        self._combo = 0.
        self.flash = [0., 0., 0.]
        self.sling = [0., 0.]

    def _message(self, stamp):
        self.stamp = stamp
        self.bonus = 1.35

    def _stamp(self, i):
        self.flash[i] = .16
        self.streak = min(4, self.streak + 1) if self._combo > 0 and self._previous != i else 1
        self._previous = i
        self._combo = 1.6
        self.points += self.streak * (200 if self.overtime else 100)
        if self.skill and i == 0:
            self.points += 500
            self._message(EARLY_BIRD)
        elif self.streak > 1:
            self._message(CHAIN)
        self.skill = False
        self.lights |= 1 << i
        if self.lights != 7:
            return
        self.lights = 0
        self.shift += 1
        if self.overtime:
            self.points += 3000
            self._message(SURPLUS)
            if not self.rescued:
                self.rescued = True
                self.balls += 1
                self._message(PTO)
            self.overtime = 0.
        else:
            self.points += 1000
            self._message(FILED)
            self.overtime = 10.

    def _bounce(self, a, b, radius, omega=0., elasticity=.72):
        # Project on the finite edge. Each end is rounded, including the
        # flipper tip. Resolve the collision in the moving surface's frame.
        ax, ay = a
        dx, dy = b[0] - ax, b[1] - ay
        along = ((self.x - ax) * dx + (self.y - ay) * dy) / (dx * dx + dy * dy)
        t = min(1., max(0., along))
        arm_x, arm_y = dx * t, dy * t
        cx, cy = ax + arm_x, ay + arm_y
        x, y = self.x - cx, self.y - cy
        if x*x + y*y >= radius*radius:
            return False
        length = math.hypot(x, y)
        nx, ny = (x / length, y / length) if length else (0., -1.)
        self.x, self.y = cx + nx * radius, cy + ny * radius
        closing = (self.vx + arm_y * omega) * nx + (self.vy - arm_x * omega) * ny
        if closing >= 0:
            return False
        self.vx -= (1 + elasticity) * closing * nx
        self.vy -= (1 + elasticity) * closing * ny
        if omega and ny < -.2:
            self.skill = False
        return closing < -45

    def _flippers(self):
        for i, (x, y) in enumerate(HINGES):
            self.sling[i] = max(0., self.sling[i] - DT)
            old = self.lift[i]
            lift = min(1., old + 14 * DT) if self.held[i] else max(0., old - 10 * DT)
            self.lift[i] = lift
            if not self.waiting:
                sign = 1 - 2*i
                angle = .475 - .865 * lift
                tip = (x + math.cos(angle) * 73 * sign, y + math.sin(angle) * 73)
                omega = (lift - old) * -.865 * sign / DT
                hit = self._bounce((x, y), tip, 16, omega, .49)
                if hit and lift > old and self.vy < -45:
                    self.returns |= 1 << i

    def _limit(self):
        speed = math.hypot(self.vx, self.vy)
        if speed > 1100:
            self.vx *= 1100 / speed
            self.vy *= 1100 / speed

    def _contact(self):
        for i in range(len(RAILS) - 1):
            self._bounce(RAILS[i], RAILS[i+1], 12)
        if self.y < 96:
            self.gate_open = False
        if not self.gate_open:
            self._bounce((482, 109), (516, 109), 12)
        for i, sign in enumerate((1, -1)):
            x = 192 + 290*i
            self._bounce((x, 350), HINGES[i], 14)
            low = x + sign*72
            if self._bounce((x + sign*38, 290), (low, 357), 14) and not self.sling[i]:
                self.sling[i] = .18
                if (self.x - low) * sign > -12:
                    self.vx += sign * 165
                    self.vy -= 130
                    self.points += 25
        for i, (x, y) in enumerate(PINS):
            dx, dy = self.x - x, self.y - y
            if dx*dx + dy*dy >= 35*35:
                continue
            length = math.hypot(dx, dy)
            nx, ny = (dx / length, dy / length) if length else (0., -1.)
            self.x, self.y = x + nx*35, y + ny*35
            approach = self.vx * nx + self.vy * ny
            if approach < 0:
                self.vx = (self.vx - 2 * approach * nx) * .84
                self.vy = (self.vy - 2 * approach * ny) * .84
                if not self.flash[i]:
                    self.vx += nx * 248
                    self.vy += ny * 248
                    self._stamp(i)

    def tick(self, left: bool, right: bool, pull: bool):
        """Advance 1/240 second from three held switches. Release fires."""
        if not self.balls:
            return
        self.held[:] = left, right
        if self.waiting:
            if pull and not self._spring:
                self.pulling = True
            elif not pull and self.pulling:
                self.pulling = False
                self.waiting = False
                self.gate_open = True
                self.skill = .55 <= self.charge <= .72
                self.vy = -865. - self.charge * 200
                self.charge = 0.
        self._spring = pull
        self.bonus = max(0., self.bonus - DT)
        self._combo = max(0., self._combo - DT)
        self.overtime = max(0., self.overtime - DT)
        for i in range(3):
            self.flash[i] = max(0., self.flash[i] - DT)
        self._flippers()
        if self.waiting:
            if self.pulling:
                self.charge = min(1., self.charge + DT * 1.45)
            self.y = SERVE[1] + self.charge * 20
            return

        self.vy += (720 + min(self.shift, 4) * 22) * DT
        self._limit()
        self.x += self.vx * DT
        self.y += self.vy * DT
        self.spin = math.fmod(self.spin + self.vx * DT / 8, math.tau)
        self._contact()
        self._limit()
        if self.y > 519:
            self.balls -= 1
            self._serve()
            self._message(ELIMINATED)
            return
        # A cradle is deliberate. A ball stuck above the flippers, or an
        # unsuccessful launch rolling back down the lane, costs no ball.
        if math.hypot(self.x - self._slow[0], self.y - self._slow[1]) > 10 or (
            self.y > 354 and (left or right)
        ):
            self._slow = self.x, self.y
            self._stranded = 0.
        else:
            self._stranded += DT
        if self._stranded > 1.65 or (self.gate_open and self.x > 482 and
                                     118 < self.y < 470 and self.vy > 0):
            self._serve()
            self._message(RETURN)
