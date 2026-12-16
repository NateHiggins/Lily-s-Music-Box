"""Loopback partner + one dropped terminal frame for v4_phone_recovery.gd.

Run with the fresh QA folder and the packaged club directory as arguments.
Use the shipped server and database unchanged. Discard exactly one completed
exchange between the club settling it and the socket returning it to Godot.
"""
import configparser
import hashlib
from pathlib import Path
import socket
import sys
import threading
import time

sys.path.insert(0, str(Path(sys.argv[2]).resolve()))
from orison_club import Club, Server, HEADER, OBSERVE, PORT, ROW, SHOW, proof, read_exact
from club_dreams import HELPER, HELD, JOIN, OFF, OP, REPLY, STRIKE
from club_house import ACTION, DETAIL, HOME, NONE
from club_pool import FELT, IDLE

folder = Path(sys.argv[1]).resolve()
RECEIPT = 112
PROBE = ACTION.pack(OP, RECEIPT, 0, 0)
DONE = 4


def wait(name, seconds=60):
    until = time.monotonic() + seconds
    while not (folder / name).exists():
        if (folder / "end").exists():
            return False
        if time.monotonic() >= until:
            raise TimeoutError(name)
        time.sleep(.035)
    return True


class ObservedClub(Club):
    generation = 0
    player = None
    restored = False
    acked = False
    private_frames = 0
    leak = False

    def exchange(self, seat, row, command, cue, ticket, pcm, social):
        # Observe the real disk checkpoint BEFORE the server interprets an ACK.
        ack = False
        if seat != 2 and self.generation and command[0] == OP:
            ack = command == ACTION.pack(OP, RECEIPT, self.generation, 0)
            if ack:
                path = Path((folder / "save-path").read_text(encoding="utf-8")).resolve()
                assert path.is_relative_to(folder) and path.name == "v4_calls.cfg"
                saved = configparser.ConfigParser()
                saved.read(path, encoding="utf-8")
                assert dict(saved["calls"]) == {"completed": "0", "pending": "0"}
                assert self.restored and not self.acked and (folder / "retry").exists()
            else:
                assert command == PROBE and not self.restored
        if seat != 2 and self.acked and (folder / "answering").exists():
            # No answer, case, gesture, microphone or location piggybacked on
            # the local reconsideration. Only hidden, empty heartbeats.
            self.private_frames += 1
            self.leak |= not (
                row[4:21] == bytes(16) + bytes([255]) and command == NONE
                and cue == IDLE and ticket == OBSERVE and not pcm and not social
            )
        result = super().exchange(seat, row, command, cue, ticket, pcm, social)
        if seat == 2 or command[0] != OP:
            return result
        payload = result[-REPLY.size:]
        frame = REPLY.unpack(payload)
        with self.lock:
            owner = self.house.people[seat]
            if not self.generation and frame[6] & DONE:
                assert seat == 1 and frame[7] == 3 and self.house.stats(seat)[1] == 7
                self.generation = frame[0]
                self.player = owner
                (folder / "lost").write_text(str(self.generation))
                raise ConnectionResetError("discarding the committed call before delivery")
            if self.generation:
                assert owner == self.player and seat != 1 and len(self.house.people) == 1
                assert self.house.stats(seat)[1] == 7
                if not ack:
                    assert payload == REPLY.pack(self.generation, 0, 3, 0, 0, 0, DONE, 0, 1, 0, 0, 0)
                    self.restored = True
                    (folder / "recovered").write_text(str(frame[0]))
                else:
                    assert payload == OFF
                    assert self.dreams.delivery(self.house, seat, 0, 0) == OFF
                    self.acked = True
                    (folder / "acked").write_text(str(self.generation))
        return result


def helper(club):
    # A second authenticated client, using only the public call protocol.
    with socket.create_connection(("127.0.0.1", PORT), timeout=5) as sock:
        nonce = read_exact(sock, 40)
        sock.sendall(proof(club.code, nonce, b"visitor"))
        assert read_exact(sock, 32) == proof(club.code, nonce, b"band")
        key = bytes([2]) * 32
        sock.sendall(hashlib.sha256(key).digest())
        assert read_exact(sock, 1) == bytes([1])
        sock.sendall(key)
        row = ROW.pack(0, -3., -80.58, -4., 0, 253, 0, 0, 255, 0, 0, 0, 0)

        def call(command):
            sock.sendall(row + command + IDLE + OBSERVE)
            header = HEADER.unpack(read_exact(sock, HEADER.size))
            assert header[0] == 2 and not header[2]
            read_exact(sock, HOME.size + DETAIL.size + FELT.size + SHOW.size)
            return read_exact(sock, REPLY.size)

        frame = REPLY.unpack(call(ACTION.pack(OP, JOIN | HELPER, 0, 1)))
        assert frame[2:5] == (3, 0, 1)
        for seq in range(2, 640):
            time.sleep(.045)
            bits = HELPER
            if frame[9] >= 0 and frame[5] < 3:
                bits |= HELD | STRIKE
            frame = REPLY.unpack(call(ACTION.pack(OP, bits, frame[0], seq)))
            if frame[6] & DONE:
                break
        assert frame[6] & DONE and frame[7] == 3
        # A veteran earned the club payment, but has no private question due.
        assert call(PROBE) == OFF
    until = time.monotonic() + 6
    while time.monotonic() < until:
        with club.lock:
            if club.generation and not club.house.people:
                (folder / "helper-gone").write_text("1")
                return
        time.sleep(.04)
    raise TimeoutError("both connections must close before redial")


def main():
    if (folder / "invite").exists() or any((folder / "records").glob("*")):
        raise RuntimeError("Use a fresh isolated QA folder")
    club = ObservedClub(folder / "records")
    with Server(club) as server:
        thread = threading.Thread(target=server.serve_forever, args=(.05,), daemon=True)
        thread.start()
        try:
            (folder / "invite").write_text(club.code)
            if not wait("offer", 950):
                return
            helper(club)
            if wait("answered"):
                with club.lock:
                    assert club.acked and club.private_frames >= 3 and not club.leak
                    assert len(club.house.people) == 1
                    seat = next(iter(club.house.people))
                    assert club.house.stats(seat)[1] == 7
                    assert club.dreams.delivery(club.house, seat, 0, 0) == OFF
                    (folder / "quiet").write_text(str(club.private_frames))
                wait("end")
        finally:
            server.shutdown()
            thread.join()


if __name__ == "__main__":
    main()
