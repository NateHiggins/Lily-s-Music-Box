"""Isolated loopback fixture. Earn cards before either test player signs in."""
from contextlib import closing
import hashlib
import hmac
import os
from pathlib import Path
import secrets
import subprocess
import sys
import time


def prepare(folder, release):
    profile = folder / "profile"
    if (folder.resolve() != Path(os.environ["ORISON_SHOWCASE_QA"]).resolve()
            or not profile.is_dir() or any(profile.iterdir())):
        raise ValueError("Use a new isolated card test profile")
    records = folder / "records"
    records.mkdir(exist_ok=False)
    sys.path.insert(0, str(release.resolve(strict=True)))
    from club_house import House

    house = House(records)
    with closing(house.db) as db:
        for seat, name in enumerate(("moon.seed", "sun.seed"), start=1):
            # This is the private household flow. Only Open House uses a domain prefix.
            local = secrets.token_bytes(32)
            secret = hmac.digest(local, house.salt, "sha256")
            house.register(seat, hashlib.sha256(secret).digest(), secret, b"")
            with (folder / name).open("xb") as file:
                file.write(local)
        with db:
            for flag in (1, 2, 4, 8, 16):
                house.add_honor([1, 2], flag)
                house.add_honor([1, 2], flag)
                house.add_honor([1], flag)
        if any(house.honors(seat) != 31 for seat in (1, 2)):
            raise RuntimeError("Expected all five honors on both disposable accounts")
    return records


def run(folder, release):
    records = prepare(folder, release)
    with subprocess.Popen(
        [sys.executable, "-B", str(release / "orison_club.py"),
         "--bind", "127.0.0.1", "--records", str(records)],
        stdout=subprocess.PIPE, text=True,
    ) as server:
        try:
            banner = server.stdout.readline()
            code = banner.strip().split()[-1] if banner.strip() else ""
            if "127.0.0.1" not in banner or len(code) != 8 or not code.isdecimal():
                raise RuntimeError("Private rehearsal club did not start")
            (folder / "invite").write_text(code, encoding="ascii")
            limit = time.monotonic() + 850.
            while not (folder / "end").exists():
                if server.poll() is not None or time.monotonic() >= limit:
                    raise RuntimeError("Rehearsal club stopped early or exceeded time limit")
                time.sleep(.1)
        finally:
            if server.poll() is None:
                server.terminate()
                server.wait(5)


if __name__ == "__main__":
    run(*map(Path, sys.argv[1:]))
