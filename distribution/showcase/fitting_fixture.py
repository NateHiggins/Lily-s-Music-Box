"""Fresh local 4B rehearsal. Never add money to an existing visitor."""
import hashlib
import hmac
from pathlib import Path
import secrets
import sys

import open_fixture


def prepare(folder, release):
    # The boot script has already created an isolated profile. Never open
    # records from a previous run, or a profile containing a real club key.
    if not (folder / "profile").is_dir() or any((folder / "profile").iterdir()):
        raise ValueError("Fresh fitting profile required")
    records = folder / "records"
    records.mkdir(exist_ok=False)
    sys.path.insert(0, str(release.resolve(strict=True)))
    from orison_club import Club
    club = Club(records, open_house=True)
    local = secrets.token_bytes(32)
    key = hmac.digest(local, club.code.encode() + club.house.salt, "sha256")
    try:
        seat = club.join()
        club.house.register(seat, hashlib.sha256(key).digest(), key, b"")
        for venue in range(4):
            club.house.royalty([seat], venue)
        assert club.house.stats(seat)[1:4] == (12, 0, 0)
    finally:
        club.house.db.close()
    with (folder / "seed").open("xb") as file:
        file.write(local)


if __name__ == "__main__":
    prepare(*map(Path, sys.argv[1:]))
    open_fixture.main()
