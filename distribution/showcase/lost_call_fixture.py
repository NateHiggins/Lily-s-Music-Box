"""Stage a lost final exposure on a fresh local Open House before the Windows test."""
from pathlib import Path
import sys
import threading
import time

from paper_gallery import check
from public_call_party import Guest


def prepare(folder, kit):
    check(not (folder / "records").exists() and not (folder / "lost.key").exists(), "fresh run only")
    sys.path.insert(0, str(kit))
    import orison_club as host
    from test_club_dreams import ASK, HELPER, STRIKE, DONE
    check(Path(host.__file__).parent == kit, "server package")
    club = host.Club(folder / "records", open_house=True)
    server = host.Server(club, "127.0.0.1", 0)
    server.daemon_threads = False
    port = server.server_address[1]
    thread = threading.Thread(target=server.serve_forever, args=(.04,))
    thread.start()
    peers = []
    try:
        for index, name in enumerate(("lost.key", "partner.key")):
            peers.append(Guest(port, folder / name, False, index))
        caller, partner = peers
        waiting = caller.call(5, ASK, 0, 1)
        line = partner.call(5, ASK | HELPER, 0, 1)
        caller.call(5, 0, waiting.generation, 2)
        generation = line.generation
        seq = 2
        start = time.monotonic()
        while line.age < 0:
            check(time.monotonic() - start < 5, "no count-in")
            seq += 1
            caller.call(5, 0, generation, seq)
            line = partner.call(5, HELPER, generation, seq)
        seq += 1
        shutter = partner.call(5, HELPER | STRIKE, generation, seq)
        check(shutter.count == 2, "partner shutter")
        caller.call(5, STRIKE, generation, seq, interrupt=True)
        result = partner.call(5, HELPER, generation, seq + 1)
        check(result.flags & DONE and partner.wallet == 7, "second exposure")
    finally:
        for peer in peers:
            peer.sock.close()
        server.shutdown()
        thread.join()
        server.server_close()
        club.house.db.close()


if __name__ == "__main__":
    prepare(Path(sys.argv[1]), Path(sys.argv[2]))
