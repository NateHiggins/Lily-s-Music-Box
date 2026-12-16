"""Local host workflow against a second connection to a scratch club."""

from contextlib import redirect_stderr, redirect_stdout
import io
from pathlib import Path
import sqlite3
import tempfile
import unittest
from unittest.mock import patch

import club_desk as desk


class TestDesk(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="Club #5 ")
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)
        self.db = sqlite3.connect(self.folder / "house.sqlite")
        self.addCleanup(self.db.close)
        self.now = 1_800_000_000
        clock = patch.object(desk.time, "time", side_effect=lambda: self.now)
        clock.start()
        self.addCleanup(clock.stop)
        with self.db:
            desk.install(self.db)
        self.a, self.b, self.c = (bytes([n]) * 32 for n in (65, 66, 67))

    def send(self, reporter=None, subject=None, reason=1, zone=3):
        with self.db:
            return desk.submit(
                self.db, reporter or self.a, subject or self.b, 17, 28, reason, zone
            )

    def cli(self, *args, error=False):
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            argv = ["--records", str(self.folder), *map(str, args)]
            if error:
                with self.assertRaises(SystemExit) as stopped:
                    desk.main(argv)
                self.assertNotEqual(stopped.exception.code, 0)
                self.assertNotIn("Traceback", err.getvalue())
                return err.getvalue()
            desk.main(argv)
        self.assertEqual(err.getvalue(), "")
        return out.getvalue()

    def test_additive_setup_and_caller_owned_transaction(self):
        with self.db:
            self.db.execute("CREATE TABLE legacy (value INTEGER)")
            self.db.execute("INSERT INTO legacy VALUES(12)")
        self.db.execute("UPDATE legacy SET value=33")
        desk.install(self.db)
        desk.submit(self.db, self.a, self.b, 1, 2, 1, 0)
        self.db.rollback()
        self.assertEqual(self.db.execute("SELECT value FROM legacy").fetchone(), (12,))
        self.assertIn("No cases", self.cli())
        self.assertEqual(self.send(), "filed")
        with self.db:
            desk.install(self.db)
        self.assertIn("#1  Open", self.cli())

    def test_no_stored_login_identifiers_or_private_room_details(self):
        for i, zone in enumerate((254, 255, -1, 9, 999), 1):
            self.assertEqual(self.send(subject=bytes([i]) * 32, zone=zone), "filed")
        self.assertEqual(self.cli("list").count("Private"), 5)
        # Keep a game read cursor open while a separate connection reviews.
        rows = self.db.execute(
            "SELECT reporter,subject,venue FROM desk_case ORDER BY number"
        )
        for i, (reporter, subject, zone) in enumerate(rows, 1):
            target = bytes([i]) * 32
            self.assertNotEqual(reporter, self.a)
            self.assertNotEqual(subject, target)
            self.assertIsNone(zone)
            text = self.cli("inspect", i)
            for value in (reporter, subject, self.a, target):
                self.assertNotIn(value.hex(), text)

    def test_report_and_dismiss_are_not_sanctions(self):
        self.assertEqual(self.send(), "filed")
        for phrase in (
            "#1  Open",
            "Unwanted contact",
            "UTC",
            "Vantry Arcade",
            "Seat 17 reported seat 28",
        ):
            self.assertIn(phrase, self.cli("inspect", 1))
        self.assertFalse(desk.suspended(self.db, self.b))
        self.assertIn("#1  Dismissed", self.cli("dismiss", 1))
        self.assertIn("No cases", self.cli("list"))
        self.assertIn("#1  Dismissed", self.cli("list", "--all"))
        for args in [("dismiss", 1), ("suspend", 1, 5), ("lift", 1)]:
            self.cli(*args, error=True)
        self.assertFalse(desk.suspended(self.db, self.b))

    def test_duplicate_follows_identities_across_reason_and_seat_changes(self):
        self.send()
        self.cli("dismiss", 1)
        self.now += desk.DAY - 1
        with self.db:
            result = desk.submit(self.db, self.a, self.b, 7, 5, 4, 0)
        self.assertEqual(result, "duplicate")
        self.assertEqual(self.send(self.b, self.a), "filed")
        self.now += 1
        self.assertEqual(self.send(reason=4), "filed")
        self.assertIn("Offensive conduct", self.cli("inspect", 3))

    def test_rate_windows_include_reviewed_cases_and_exclude_denied_attempts(self):
        def attempt(i):
            return self.send(subject=bytes([i]) * 32)

        for i in range(5):
            self.assertEqual(attempt(i), "filed")
        self.cli("dismiss", 1)
        self.now += desk.HOUR - 1
        self.assertEqual(attempt(5), "limit")
        self.assertEqual(attempt(0), "duplicate")
        self.assertEqual(self.send(self.c, self.b), "filed")
        self.now += 1
        for i in range(5, 10):
            self.assertEqual(attempt(i), "filed")
        self.now += desk.HOUR
        for i in (10, 11):
            self.assertEqual(attempt(i), "filed")
        self.now += 22 * desk.HOUR - 1
        self.assertEqual(attempt(12), "limit")
        self.now += 1
        self.assertEqual(attempt(12), "filed")

    def test_reused_seats_and_overlapping_suspensions(self):
        self.send(reason=2)
        self.send(self.c, self.b, reason=3)
        self.assertIn("#1  Suspended", self.cli("suspend", 1, 15))
        self.assertIn("#2  Suspended", self.cli("suspend", 2, 60))
        self.assertIn("Unfair dealing", self.cli("inspect", 2))
        self.assertTrue(desk.suspended(self.db, self.b))
        for other in (self.a, self.c):
            self.assertFalse(desk.suspended(self.db, other))
        for args in [("dismiss", 1), ("suspend", 1, 1)]:
            self.cli(*args, error=True)
        lifted = self.cli("lift", 2)
        self.assertIn("#2  Lifted", lifted)
        self.assertIn("#1", lifted)
        self.assertTrue(desk.suspended(self.db, self.b))
        self.cli("lift", 1)
        self.assertFalse(desk.suspended(self.db, self.b))
        self.cli("lift", 1, error=True)

    def test_duration_survives_reinstall_and_expires_at_deadline(self):
        self.send()
        self.cli("suspend", 1, 1)
        self.now += 59
        with self.db:
            desk.install(self.db)
        self.assertTrue(desk.suspended(self.db, self.b))
        self.assertIn("#1  Suspended", self.cli("list"))
        self.now += 1
        self.assertFalse(desk.suspended(self.db, self.b))
        self.assertIn("No cases", self.cli())
        self.assertIn("#1  Expired", self.cli("list", "--all"))
        self.cli("lift", 1, error=True)

    def test_retention_never_revokes_live_decisions_or_recycles_numbers(self):
        self.send()
        self.send(subject=self.c)
        self.now += desk.RETENTION - 1
        self.cli("suspend", 1, desk.MAX_MINUTES)
        self.now += 1
        rows = self.cli("list", "--all")
        self.assertIn("#1  Suspended", rows)
        self.assertNotIn("#2", rows)
        self.assertTrue(desk.suspended(self.db, self.b))
        self.now += 7 * desk.DAY
        self.assertEqual(self.send(), "filed")
        rows = self.cli("list", "--all")
        self.assertIn("#3  Open", rows)
        self.assertNotIn("#1", rows)
        self.cli("suspend", 1, 10, error=True)
        self.assertFalse(desk.suspended(self.db, self.b))

    def test_invalid_decisions_leave_book_unchanged(self):
        self.send()
        for minutes in (0, -2, 10081, "4.5"):
            self.cli("suspend", 1, minutes, error=True)
        for case in (0, -2, 2, 2**63):
            self.cli("suspend", case, 1, error=True)
        self.assertFalse(desk.suspended(self.db, self.b))
        self.assertIn("#1  Open", self.cli())

    def test_retention_applies_even_to_stale_case_requests(self):
        self.send()
        self.now += desk.RETENTION
        self.cli("suspend", 1, 10, error=True)
        self.assertEqual(
            self.db.execute("SELECT count(*) FROM desk_case").fetchone()[0], 0
        )

    def test_wrong_folder_creates_no_database(self):
        self.folder = self.folder / "wrong"
        self.folder.mkdir()
        self.cli("list", error=True)
        self.assertFalse((self.folder / "house.sqlite").exists())

    def test_reject_invalid_report_inputs(self):
        for args in [
            (self.a, self.a, 1, 2, 1),
            (self.a, self.b, 1, 1, 1),
            (self.a, self.b, 0, 2, 1),
            (self.a, self.b, 1, 2, 5),
            (self.a, self.b, 1, 2, 0),
        ]:
            with self.assertRaises(ValueError):
                desk.submit(self.db, *args, 1)
        self.assertIn("No cases", self.cli())


if __name__ == "__main__":
    unittest.main()
