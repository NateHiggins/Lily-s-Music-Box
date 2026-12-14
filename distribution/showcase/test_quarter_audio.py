"""Run without Godot or the offline voice workshop."""
import json
from pathlib import Path
import re
import unittest

SCENE = Path(__file__).resolve().parents[2] / "game/showcase"


class QuarterAudio(unittest.TestCase):
    def test_seats(self):
        rows = json.loads((SCENE / "quarter_lines.json").read_bytes())
        source = (SCENE / "quarter.gd").read_text()
        names = re.findall(r'"([^"]+)"', source.split("const NAMES = [")[1].split("]")[0])
        self.assertEqual(names, [r["name"] for r in rows])
        self.assertEqual(len(set(names)), 45)
        self.assertEqual(set(range(12)), {r["item"] for r in rows})
        clips = set()
        lips = json.loads((SCENE / "quarter_lips.json").read_bytes())
        self.assertEqual(len(lips), 135)
        for seat, row in enumerate(rows):
            self.assertEqual(len(set(row["lines"])), 3)
            for n, words in enumerate(row["lines"]):
                self.assertTrue(words.strip())
                self.assertNotRegex(words.lower(), r"\b(mist|barrier|perimeter)\b")
                key = f"{seat}_{n}"
                self.assertRegex(lips[key], "^[a-f0-9]{6,96}$")
                self.assertIn("f", lips[key])
                clips.add(key)
            clips.add(f"{seat}_cue")
        for clip in clips:
            data = (SCENE / "quarter_voice" / (clip + ".ogg")).read_bytes()
            self.assertEqual(data[:4], b"OggS")
            self.assertIn(b"vorbis", data[:64])


if __name__ == "__main__":
    unittest.main()
