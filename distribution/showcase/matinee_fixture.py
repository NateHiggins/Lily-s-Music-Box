"""Start at the April booking window on the first connection. Real time thereafter."""

import sys
import time
from pathlib import Path


def host(folder, build):
    sys.path.insert(0, str(build))
    import orison_club

    assert Path(orison_club.__file__).parent == build
    class April(orison_club.Club):
        def join(self):
            if self.next_id == 1:
                self.start = time.monotonic() - 510.0
            return super().join()

    club = April(folder / "records")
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
