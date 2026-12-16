"""Loopback outage and restart for v4_return.gd. Run in a fresh QA folder."""

from contextlib import closing, suppress
from pathlib import Path
import secrets
import socket
import sys
import threading
import time

if __name__ == "__main__":
    sys.path.insert(0, sys.argv[2])

from orison_club import Club, Server, PORT


def publish(path, value):
    tmp = path.with_suffix(".tmp")
    tmp.write_text(value, encoding="ascii")
    tmp.replace(path)


def interrupt(conn):
    # On Windows shutdown alone can leave a silent peer blocked in recv.
    with suppress(OSError):
        conn.shutdown(socket.SHUT_RDWR)
    conn.close()


class ReturnClub(Club):
    first = None

    def join(self):
        seat = super().join()
        if seat == 1:
            with self.lock:
                self.first = self.worker.conn
        return seat


class ReturnServer(Server):
    daemon_threads = False
    timeout = 0.03

    def get_request(self):
        conn, address = super().get_request()
        with self.club.lock:
            self.connections.add(conn)
        return conn, address

    def finish_request(self, request, client_address):
        self.club.worker.conn = request
        super().finish_request(request, client_address)

    def shutdown_request(self, request):
        try:
            super().shutdown_request(request)
        finally:
            with self.club.lock:
                self.connections.discard(request)

    def server_close(self):
        # Stop even a peer partway through admission. Join the workers
        # before the next club opens the same database.
        with self.club.lock:
            for conn in self.connections:
                interrupt(conn)
        super().server_close()

    def __init__(self, club, port, restarting):
        self.connections = set()
        self.allow_reuse_address = restarting
        club.worker = threading.local()
        super().__init__(club, "127.0.0.1", port)


def host(folder, port=PORT, timeout=850):
    if (folder / "end").exists():
        return
    records = folder / "records"
    records.mkdir()  # Never reuse an existing household.
    until = time.monotonic() + timeout
    previous = None
    for marker in ("invite", "second"):
        club = ReturnClub(records)
        with closing(club.house.db), ReturnServer(
            club, port, previous is not None
        ) as server:
            port = server.server_address[1]
            while club.code == previous:
                club.code = f"{secrets.randbelow(100000000):08d}"
            publish(folder / marker, club.code)
            dropping = False
            while not (folder / "end").exists():
                if time.monotonic() >= until:
                    raise TimeoutError("Club return test expired")
                server.handle_request()
                if previous is not None:
                    continue
                if (folder / "drop").exists() and not (folder / "dropped").exists():
                    with club.lock:
                        if not dropping and club.first in server.connections:
                            interrupt(club.first)
                            dropping = True
                        elif (
                            dropping
                            and club.first not in server.connections
                            and 1 not in club.rows
                        ):
                            publish(folder / "dropped", "1")
                    continue
                if (folder / "restart").exists():
                    previous = club.code
                    break
            else:
                return


if __name__ == "__main__":
    build = Path(sys.argv[2]).resolve()
    for name in ("orison_club", "club_pool", "club_house"):
        if Path(sys.modules[name].__file__).resolve().parent != build:
            raise RuntimeError("Expected packaged server modules")
    host(Path(sys.argv[1]))
