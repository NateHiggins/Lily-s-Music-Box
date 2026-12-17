"""Cross-check the two serial Windows walkthroughs against the local club's ledger."""
import argparse
import configparser
import json
from pathlib import Path
import sqlite3
from paper_gallery import check, digest


def verify(online, offline):
    counts = []
    diagnostics = []
    for folder, solo in ((online, False), (offline, True)):
        results = json.loads((folder / "runtime_contract.json").read_text(encoding="utf8"))
        check(results["suite"] == "v4_lost_call" and results["offline"] == solo, "wrong phase")
        check(results["probe"] == digest(folder / "play.gd"), "walkthrough script changed")
        check(results["status"] == "PASS" and results["checks"]
              and all(row["passed"] for row in results["checks"]), "walkthrough failed")
        claims = {row["claim"] for row in results["checks"]}
        check({"offstage clothes collected", "exit during pedestrian shift"} <= claims,
              "walkthrough missed shift interruption")
        receipt = json.loads((folder / "play.log.receipt.json").read_text(encoding="utf-8-sig"))
        execution = receipt["execution"]
        check(execution["completed"] and not execution["timed_out"] and execution["exit_code"] == 0,
              "game did not finish normally")
        counts.append(len(results["checks"]))
        for name in ("engine.log", "play.log.stderr", "play.log"):
            log = (folder / name).read_text(encoding="utf8", errors="replace")
            for line in log.splitlines():
                if "SCRIPT ERROR" in line or "leaked at exit" in line or line.startswith("ERROR:"):
                    diagnostics.append([folder.name, name, line])
        config = configparser.ConfigParser()
        config.read(folder / "profile/OrisonV4Private/v4_calls.cfg", encoding="utf-8-sig")
        expected = {"completed": "6"} if solo else {"completed": "5", "pending": "5"}
        check(config.sections() == ["calls"] and dict(config["calls"]) == expected, "local save")
    check(digest(online / "play.gd") == digest(offline / "play.gd"), "different probes")
    check(not (offline / "records").exists(), "offline phase created club records")
    database = online / "records/open-house/house.sqlite"
    db = sqlite3.connect(database.resolve().as_uri() + "?mode=ro", uri=True)
    try:
        check(db.execute("SELECT episode,pending FROM dream_delivery").fetchall() == [(5, 0)],
              "one caller, no question still due")
        check(db.execute("SELECT episode FROM dream_prize").fetchall() == [(5,), (5,)],
              "incorrect prize count")
        check(db.execute("SELECT pennies FROM resident").fetchall() == [(7,), (7,)], "wallets")
        check(db.execute("SELECT COUNT(*) FROM dream_balance").fetchone() == (0,), "unpaid")
    finally:
        db.close()
    return dict(status="FAIL" if diagnostics else "PASS", recovery="PASS",
                diagnostics=diagnostics, checks=counts, episode=5, completed=6, wallets=[7, 7],
                pending=0, probe=digest(online / "play.gd"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("online", type=Path)
    parser.add_argument("offline", type=Path)
    args = parser.parse_args()
    result = verify(args.online, args.offline)
    print(json.dumps(result, indent=2))
    raise SystemExit(int(result["status"] != "PASS"))
