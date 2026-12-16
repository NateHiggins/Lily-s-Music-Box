"""Check a stopped, four-launch Songpost run without reading client credentials.

Give the maker, buyer, returning maker and returning buyer directories in order.
See V4.md for the fixture, the two independent profiles and the capture order.
This verifies existing runtime receipts. It cannot produce a passing receipt.
"""
import argparse
import hashlib
import json
import sqlite3
from contextlib import closing
from pathlib import Path


def require(test, problem):
    if not test:
        raise ValueError(problem)


def check(legs):
    roles = ("maker", "buyer", "return", "replay")
    require(len(legs) == len(roles), "four consecutive launches required")
    expected = hashlib.sha256(Path(__file__).with_name("v4_songpost.gd").read_bytes()).hexdigest()
    end = ""
    checks = 0
    tune = None
    for directory, role in zip(legs, roles):
        run = json.loads((directory / "runtime_contract.json").read_text("utf-8"))
        suite = json.loads((directory / "play.log.receipt.json").read_text("utf-8-sig"))
        execute = suite["execution"]
        require(execute["completed"] and execute["exit_code"] == 0, f"{role} did not exit cleanly")
        require(run["role"] == role and run["suite"] == "v4_songpost", f"wrong client for {role}")
        require(run["kind"] == "runtime_contract" and run["schema_version"] == 2, role)
        require(run["source"]["probe"] == expected, f"{role} used another probe")
        require(run["status"] == "PASS" and run["checks"] and all(
            row["passed"] is True for row in run["checks"]
        ), f"failed {role} run")
        require(run["pid"] > 0 and execute["started_utc"] >= end, "legs out of order")
        end = execute["finished_utc"]
        require(not execute["timed_out"], f"{role} timed out")
        checks += len(run["checks"])
        database = (directory / "records/house.sqlite").resolve().as_uri() + "?mode=ro"
        with closing(sqlite3.connect(database, uri=True)) as db:
            require(db.execute("PRAGMA quick_check").fetchall() == [("ok",)], role)
            balances = db.execute("SELECT pennies FROM resident ORDER BY pennies").fetchall()
            listing = db.execute("SELECT tune FROM songpost").fetchall()
            owned = db.execute(
                "SELECT pennies,tune FROM resident r JOIN keepsake k ON r.id=k.owner"
            ).fetchall()
        if role == "maker":
            require(balances == [(4,)] and len(listing) == 1 and not owned, "incorrect filing")
            tune = listing[0][0]
            require(tune == 11299226, "expected the two-key edit")
        else:
            require(balances == [(3,), (5,)], f"unbalanced payment after {role}")
            require(owned == [(3, tune)] and not listing, f"wrong delivery after {role}")
    return checks


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("legs", nargs=4, type=Path)
    print("Songpost checks across four launches:", check(parser.parse_args().legs))
