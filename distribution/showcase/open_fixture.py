"""Opt-in loopback rehearsal. Always use an isolated records folder."""

from pathlib import Path
import subprocess
import sys
import time


def main():
    folder, release = map(Path, sys.argv[1:])
    with subprocess.Popen(
        [sys.executable, "-B", str(release / "orison_club.py"),
         "--open-house", "--records", str(folder / "records")],
        stdout=subprocess.PIPE, text=True,
    ) as server:
        try:
            banner = server.stdout.readline()
            if "Open House" not in banner or "127.0.0.1" not in banner:
                raise RuntimeError("Missing local Open House")
            (folder / "invite").write_text("local")
            limit = time.monotonic() + 660.
            while not (folder / "end").exists() and time.monotonic() < limit:
                if server.poll() is not None:
                    raise RuntimeError("Open House exited early")
                time.sleep(.2)
        finally:
            if server.poll() is None:
                server.terminate()
                server.wait(6)


if __name__ == "__main__":
    main()
