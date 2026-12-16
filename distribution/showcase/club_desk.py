"""The club host's local report book. No network endpoint or in-game staff role."""

import argparse
from contextlib import closing
from datetime import datetime, timezone
import hashlib
from pathlib import Path
import sqlite3
import time


REASONS = {
    1: "Unwanted contact",
    2: "Disruptive play",
    3: "Unfair dealing",
    4: "Offensive conduct",
}
# V4 plaza.gd PLACES. Collapse all other locations, including private rooms.
VENUES = (
    "Orison Roof",
    "Street",
    "Half Baked",
    "Vantry Arcade",
    "Harukiya",
    "Overlook",
    "Observation Car",
    "Conservatory",
    "Left Luggage",
)
HOUR = 3600
DAY = 24 * HOUR
RETENTION = 30 * DAY
MAX_MINUTES = 7 * 24 * 60


def _tag(identity):
    # Never copy the login identifier or the household secret into a case.
    return hashlib.sha256(b"Orison desk\0" + identity).digest()


def _prune(db, now):
    db.execute(
        "DELETE FROM desk_case WHERE filed <= ? AND until_time <= ?",
        (now - RETENTION, now),
    )


def install(db):
    """At club startup, inside the caller's transaction. Keep existing collections."""
    db.execute("""
        CREATE TABLE IF NOT EXISTS desk_case (
            number INTEGER PRIMARY KEY AUTOINCREMENT,
            filed INTEGER NOT NULL,
            reporter BLOB NOT NULL,
            subject BLOB NOT NULL CHECK(subject != reporter),
            source_seat INTEGER NOT NULL,
            target_seat INTEGER NOT NULL,
            reason INTEGER NOT NULL CHECK(reason BETWEEN 1 AND 4),
            venue INTEGER,
            decision TEXT NOT NULL DEFAULT 'Open'
                CHECK(decision IN ('Open', 'Suspended', 'Lifted', 'Dismissed')),
            decided INTEGER,
            until_time INTEGER NOT NULL DEFAULT 0
        )
    """)
    db.execute("CREATE INDEX IF NOT EXISTS desk_expiry ON desk_case(filed)")
    db.execute("CREATE INDEX IF NOT EXISTS desk_inbox ON desk_case(reporter, filed)")
    db.execute("CREATE INDEX IF NOT EXISTS desk_door ON desk_case(subject, until_time)")
    _prune(db, int(time.time()))


def submit(db, reporter, subject, reporter_seat, subject_seat, reason, zone):
    """File only. The caller validates the encounter and commits the block and case."""
    if (
        reporter == subject
        or any(
            type(value) is not int for value in (reporter_seat, subject_seat, reason)
        )
        or reporter_seat == subject_seat
        or not 0 < reporter_seat <= 0xFFFFFFFF
        or not 0 < subject_seat <= 0xFFFFFFFF
        or reason not in REASONS
    ):
        raise ValueError("Invalid club report")
    now = int(time.time())
    # This first write takes the writer lock before counting the rolling windows.
    _prune(db, now)
    source, target = _tag(reporter), _tag(subject)
    day, hour, duplicate = db.execute(
        """SELECT COUNT(*), SUM(filed > ?), MAX(subject = ?)
           FROM desk_case WHERE reporter = ? AND filed > ?""",
        (now - HOUR, target, source, now - DAY),
    ).fetchone()
    if duplicate:
        return "duplicate"
    if day >= 12 or (hour or 0) >= 5:
        return "limit"
    venue = zone if type(zone) is int and 0 <= zone < len(VENUES) else None
    db.execute(
        """INSERT INTO desk_case(filed, reporter, subject, source_seat, target_seat,
                                 reason, venue) VALUES (?,?,?,?,?,?,?)""",
        (now, source, target, reporter_seat, subject_seat, reason, venue),
    )
    return "filed"


def suspended(db, identity):
    """Read-only door check. A lift clears only its own case."""
    return (
        db.execute(
            "SELECT 1 FROM desk_case WHERE subject = ? AND until_time > ? LIMIT 1",
            (_tag(identity), int(time.time())),
        ).fetchone()
        is not None
    )


def _stamp(at):
    return datetime.fromtimestamp(at, timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")


def _summary(row, now):
    decision = row["decision"]
    if decision == "Suspended" and row["until_time"] <= now:
        decision = "Expired"
    place = VENUES[row["venue"]] if row["venue"] is not None else "Private"
    lines = [
        f"#{row['number']}  {decision}  /  {REASONS[row['reason']]}  /  {place}",
        f"    {_stamp(row['filed'])}   Seat {row['source_seat']} reported seat {row['target_seat']}",
    ]
    if decision in ("Suspended", "Expired"):
        lines.append(f"    Suspension ends {_stamp(row['until_time'])}")
    elif row["decided"] is not None:
        lines.append(f"    Reviewed {_stamp(row['decided'])}")
    return "\n".join(lines)


def _case(db, number):
    row = db.execute("SELECT * FROM desk_case WHERE number=?", (number,)).fetchone()
    if row is None:
        raise ValueError("Case unavailable. Use list --all to find a current number.")
    return row


def _review(db, args):
    # Inspection can run alongside a game read. Acquire a writer lock only
    # for an actual decision or pruning and release it before console output.
    now = int(time.time())
    if db.execute(
        "SELECT 1 FROM desk_case WHERE filed <= ? AND until_time <= ? LIMIT 1",
        (now - RETENTION, now),
    ).fetchone():
        with db:
            _prune(db, now)
    if args.action in ("list", "inspect"):
        db.execute("BEGIN")
    else:
        db.execute("BEGIN IMMEDIATE")
        now = int(time.time())
    if args.action == "list":
        rows = db.execute(
            """SELECT * FROM desk_case
               WHERE ? OR decision='Open' OR until_time > ? ORDER BY number""",
            (args.all, now),
        )
        return "\n\n".join(_summary(r, now) for r in rows) or "No cases in this view."

    row = _case(db, args.number)
    if args.action != "inspect":
        if args.action == "lift":
            if row["until_time"] <= now:
                raise ValueError("This case has no active suspension.")
            decision, until = "Lifted", 0
        elif row["decision"] != "Open":
            raise ValueError(
                "Already reviewed. Inspect the case for its current status."
            )
        elif args.action == "suspend":
            if not 1 <= args.minutes <= MAX_MINUTES:
                raise ValueError(f"Choose 1 to {MAX_MINUTES} whole minutes.")
            decision, until = "Suspended", now + 60 * args.minutes
        else:
            decision, until = "Dismissed", 0
        db.execute(
            """UPDATE desk_case SET decision=?, decided=?, until_time=?
               WHERE number=?""",
            (decision, now, until, args.number),
        )
        row = _case(db, args.number)
    result = _summary(row, now)
    overlapping = db.execute(
        """SELECT number FROM desk_case
           WHERE subject=? AND number != ? AND until_time > ? ORDER BY number""",
        (row["subject"], args.number, now),
    )
    others = ", ".join(f"#{r[0]}" for r in overlapping)
    if others:
        result += (
            f"\n    Other active suspensions for this household remain in {others}."
        )
    if row["decision"] == "Open":
        result += "\n    Awaiting review. A report alone does not restrict entry."
    return result


def main(argv=None):
    parser = argparse.ArgumentParser(
        description="Orison | Local club desk. Run on the host computer.",
        epilog="Use python club_desk.py suspend 12 60 for a one-hour suspension on case 12.",
    )
    parser.add_argument(
        "--records",
        type=Path,
        default=Path.home() / "OrisonClub",
        help="Use the same records folder as the club server.",
    )
    actions = parser.add_subparsers(dest="action")
    parser.set_defaults(action="list", all=False)
    listing = actions.add_parser("list", help="Show open cases and live suspensions.")
    listing.add_argument("--all", action="store_true", help="Include closed cases.")
    for name, help_text in [
        ("inspect", "Check one case."),
        ("dismiss", "Close an open case without restricting entry."),
        ("suspend", "Temporarily refuse the reported household entry."),
        ("lift", "End only this case's suspension early."),
    ]:
        action = actions.add_parser(name, help=help_text)
        action.add_argument("number", type=int, help="Case number from list.")
        if name == "suspend":
            action.add_argument("minutes", type=int, help=f"1 to {MAX_MINUTES}.")
    args = parser.parse_args(argv)
    if args.action != "list" and not 0 < args.number < 1 << 63:
        parser.error("Use a positive case number from list.")
    uri = (args.records / "house.sqlite").resolve().as_uri() + "?mode=rw"
    try:
        with closing(sqlite3.connect(uri, uri=True, timeout=2)) as db, db:
            db.row_factory = sqlite3.Row
            output = _review(db, args)
    except sqlite3.Error:
        parser.error(
            "Cannot open the desk. Check the club version and records folder, then retry."
        )
    except ValueError as exc:
        parser.error(str(exc))
    print("ORISON  /  LOCAL CLUB DESK\n")
    print(output)
    print("\nSeats refer to the session at filing. Use the case number for decisions.")
    if args.action == "list":
        print("Use inspect NUMBER to review a report or --help for all actions.")


if __name__ == "__main__":
    main()
