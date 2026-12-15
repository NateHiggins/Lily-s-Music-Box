"""A real, short-lived, loopback-only club for the two rendered freight workers."""

import sys
import time
from pathlib import Path


def host(folder, build):
    sys.path.insert(0, str(build))
    import orison_club

    assert Path(orison_club.__file__).parent == build
    club = orison_club.Club(folder / "records")
    trace = folder / "freight.log"
    cancel = club.house.cancel

    def record_end(seat):
        # Only collect the geometry and age of the two QA seats. Omit credentials.
        job = club.house.pending.get(seat)
        if job and job.freight:
            now = time.monotonic()
            f = sys._getframe(1)
            with trace.open("a") as log:
                print("end", seat, job.kind, job.item, job.expires - now, f.f_code.co_name, f.f_lineno, file=log)
                for n in [job.sender, job.receiver]:
                    print(n, now - club.last[n], club.rows[n][1:7], file=log)
        return cancel(seat)

    club.house.cancel = record_end
    with orison_club.Server(club, "127.0.0.1") as server:
        server.timeout = 0.25
        (folder / "invite").write_text(club.code)
        deadline = time.monotonic() + 835
        while not (folder / "done").exists():
            if time.monotonic() > deadline:
                raise TimeoutError("No end marker")
            server.handle_request()


if __name__ == "__main__":
    host(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve())
