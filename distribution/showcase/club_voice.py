"""Consent and bounded in-memory live voice relay for two nearby club seats."""

from collections import deque
from dataclasses import dataclass, field
import math
import secrets
import struct

VOICE = 38
LENGTH = struct.Struct("<H")
REPLY = struct.Struct("<BIIH")
QUIET = bytes(REPLY.size)
RATE = 16000 * 2  # bytes/s, mono signed 16-bit little-endian
MAX_BYTES = 4800
RANGE = 12.
HEARTBEAT = .85
MAX_AGE = .22
WAIT = 20.


def validate(chunk):
    if len(chunk) > MAX_BYTES or len(chunk) % 2:
        raise ValueError("invalid voice frame")


def read_frame(conn, read):
    size, = LENGTH.unpack(read(conn, LENGTH.size))
    if size > MAX_BYTES or size % 2:
        raise ValueError("invalid voice length")
    return read(conn, size)


@dataclass
class End:
    target: int
    token: int
    started: float
    touched: float
    live: bool = False
    budget: float = MAX_BYTES
    queue: deque = field(default_factory=deque)

    def prune(self, now):
        while self.queue and now - self.queue[0][0] >= MAX_AGE:
            self.queue.popleft()

    def deliver(self, chunk, now):
        self.prune(now)
        self.queue.append((now, chunk))
        # Keep at most one reply of speech per recipient. When overloaded,
        # prefer dropping old samples to a delayed conversation.
        excess = sum(len(part) for _, part in self.queue) - MAX_BYTES
        while excess > 0:
            stamp, part = self.queue.popleft()
            if excess < len(part):
                self.queue.appendleft((stamp, part[excess:]))
            excess -= len(part)

    def drain(self, now):
        self.prune(now)
        pcm = b"".join(part for _, part in self.queue)
        self.queue.clear()
        return pcm


class Lines:
    def __init__(self):
        self.ends = {}

    def hang_up(self, seat):
        own = self.ends.pop(seat, None)
        if own:
            peer = self.ends.get(own.target)
            if peer and peer.target == seat:
                del self.ends[own.target]

    def available(self, club, seat, target, now):
        left, right = club.rows.get(seat), club.rows.get(target)
        return (
            seat != target
            and seat in club.house.people
            and target in club.house.people
            and left is not None
            and right is not None
            and left[5] == right[5] < 254
            and not (left[6] | right[6]) & 4
            and not club.house.apart(seat, target)
            and max(now - club.last[seat], now - club.last[target]) < HEARTBEAT
            and math.dist(left[1:4], right[1:4]) <= RANGE
            and seat not in club.billiards.players
            and target not in club.billiards.players
            and not any(
                seat in show.members or target in show.members
                for show in club.shows.values()
            )
        )

    def trim(self, club, now):
        for seat, end in list(self.ends.items()):
            end.prune(now)
            if (
                now - end.touched >= HEARTBEAT
                or not end.live and now - end.started >= WAIT
                or not self.available(club, seat, end.target, now)
            ):
                self.hang_up(seat)

    def route(self, club, seat, request, chunk, now):
        validate(chunk)
        _, kind, token, target = request
        end = self.ends.get(seat)
        if kind == 0:
            if end and token == end.token and target == end.target:
                self.hang_up(seat)
            return QUIET
        if not self.available(club, seat, target, now):
            self.hang_up(seat)
            return QUIET
        if kind == 1 and not token and not chunk:
            if end:
                # A repeated ring cannot extend a wait or alter a live call.
                if end.target != target or end.live:
                    self.hang_up(seat)
                    return QUIET
            else:
                end = End(target, secrets.randbelow(2**32 - 1) + 1, now, now)
                self.ends[seat] = end
        elif kind != 2 or not end or token != end.token or end.target != target:
            return QUIET

        peer = self.ends.get(target)
        credit = end.budget + (now - end.touched) * RATE
        end.budget = min(MAX_BYTES * 2, credit)
        end.touched = now
        if not peer or peer.target != seat:
            return REPLY.pack(1, end.token, target, 0)
        # Only the owner of a live acknowledgement can send, and only
        # after both endpoints have selected each other. No pre-roll.
        if end.live and chunk and len(chunk) <= end.budget:
            peer.deliver(chunk, now)
            end.budget -= len(chunk)
        end.live = True
        received = end.drain(now)
        return REPLY.pack(2, end.token, target, len(received)) + received
