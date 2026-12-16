"""Keep the short printed signs in sync with the in-game picture book."""
import json
from pathlib import Path
import re
import tempfile
import unittest

import build


class ParkSigns(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.base = Path(__file__).resolve().parents[2] / "game/showcase/v4"
        cls.pages = json.loads((cls.base / "park_rides.json").read_text("utf8"))
        cls.stops = json.loads((cls.base / "outing_stops.json").read_text("utf8"))
        art = (cls.base / "park_signs.gd").read_text("utf8")
        cls.signs = {shape for line in art.splitlines() if line.strip().endswith('":')
                     for shape in re.findall(r'"([a-z]+)"', line)}

    def test_book(self):
        self.assertEqual(len(self.pages), 30)
        self.assertEqual(len(set(p[0] for p in self.pages)), 30)
        for page, *rows in self.pages:
            with self.subTest(page=page):
                self.assertEqual(len(rows), 4)
                for sign, name, first, second in rows:
                    self.assertIn(sign, self.signs)
                    self.assertTrue(name.strip())
                    for words in (first, second):
                        self.assertTrue(words.strip())
                        self.assertLessEqual(len(words), 44)
                        self.assertLessEqual(len(words.split()), 12)

    def test_directions(self):
        points = [s for place in self.stops for s in place]
        self.assertEqual(len({s["spot"] for s in points}), 43)
        for point in points:
            with self.subTest(spot=point["spot"]):
                self.assertIn(point["sign"], self.signs)
                self.assertTrue(point["invitation"].startswith("Find "))
                self.assertLessEqual(len(point["lead"]), 48)
        self.assertEqual(points[19]["spot"], "Milk shelf")
        self.assertEqual(points[19]["sign"], "milk")

    def test_printed_guide(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder)
            build.copy_play_guide(path)
            guide = (path / "How to play.txt").read_text("utf-8-sig")
            for title, *rows in self.pages:
                self.assertIn(title, guide)
                for row in rows:
                    for line in row[1:]:
                        self.assertIn(line, guide)
            self.assertIn("29440", (path / "Club and control reference.txt").read_text("utf8"))
