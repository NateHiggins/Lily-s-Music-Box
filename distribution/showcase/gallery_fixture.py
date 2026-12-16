"""Loopback only. Seed all five pins on the first *test* identity in a new club."""
from contextlib import closing
import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import time


def run(folder, build):
    if folder.resolve() != Path(os.environ["ORISON_SHOWCASE_QA"]).resolve():
        raise ValueError("Use a fresh test folder")
    records = folder / "records"
    records.mkdir(exist_ok=False)
    with subprocess.Popen(
        [sys.executable, "-B", str(build / "orison_club.py"), "--records", str(records)],
        stdout=subprocess.PIPE, text=True,
    ) as server:
        try:
            code = server.stdout.readline().strip().split()[-1]
            assert len(code) == 8 and code.isdecimal()
            (folder / "honors").write_text("31")
            (folder / "invite").write_text(code)
            end = time.monotonic() + 850
            seeded = False
            with closing(sqlite3.connect(records / "house.sqlite")) as db:
                while not (folder / "end").exists():
                    if server.poll() is not None or time.monotonic() >= end:
                        raise RuntimeError("Test server stopped or exceeded its time limit")
                    if not seeded:
                        with db:
                            seeded = db.execute(
                                "INSERT INTO midway_honor(owner,flags) "
                                "SELECT id,31 FROM resident ORDER BY rowid LIMIT 1"
                            ).rowcount == 1
                    time.sleep(.1)
        finally:
            if server.poll() is None:
                server.terminate()
                server.wait()


if __name__ == "__main__":
    run(Path(sys.argv[1]), Path(sys.argv[2]))
