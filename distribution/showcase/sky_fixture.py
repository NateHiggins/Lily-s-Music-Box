"""One loopback club and a second listener for v4_sky.gd. Use the packaged server."""

import json
from pathlib import Path
import sys
import threading
import time

sys.path.insert(0, sys.argv[2])
from orison_club import Club, Server, SLOT, ROW
from radio_fixture import peer, exchange, wait

folder = Path(sys.argv[1])
club = Club(folder / "records")
with Server(club) as server:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        (folder / "invite").write_text(club.code)
        if wait("cue"):
            # Stage the first shot eight seconds before a real slot boundary.
            with club.lock:
                club.start = time.monotonic() - (9 * SLOT - 8)
            if wait("listen"):
                with peer(2) as sock:
                    row = ROW.pack(0, 0, 19, 0, 0, 0, 0, 0, 42, 4, 2, 0, 0)
                    deadline = time.monotonic() + 155
                    stage = 10
                    while time.monotonic() < deadline and not (folder / "end").exists():
                        if stage <= 15 and (folder / f"skip{stage}").exists():
                            with club.lock:
                                club.start = time.monotonic() - (stage * SLOT + 4)
                            stage += 1
                        h = exchange(sock, row)
                        assert h[9] == int(h[6] // SLOT)
                        assert abs(h[7] - (1140 + h[6])) < 0.001
                        if h[9] == 9 and not (folder / "heard").exists():
                            (folder / "packet").write_text(json.dumps([h[9], h[6], h[7]]))
                            (folder / "packet").rename(folder / "heard")
                        time.sleep(0.08)
        assert wait("end")
    finally:
        server.shutdown()
