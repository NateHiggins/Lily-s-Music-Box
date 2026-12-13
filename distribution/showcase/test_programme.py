import hashlib
import json
import tempfile
import unittest
from pathlib import Path

from distribution.showcase.programme import BASE, SHELF, SCENE, change, lights, validate

NEXT = Path(__file__).with_name("last_tram.json")


class ProgrammeTests(unittest.TestCase):
    def test_editions(self):
        opening, tram = (validate(p.read_bytes()) for p in (BASE, NEXT))
        self.assertFalse(set(opening["records"]) & set(tram["records"]))
        self.assertNotEqual(opening["patrons"][0], tram["patrons"][0])
        catalogue = json.loads((SCENE.parent / "data/music_catalog.json").read_bytes())["tracks"]
        for record in SHELF:
            audio = SCENE.parent / catalogue[record]["path"].removeprefix("res://")
            self.assertIn("loop=false", Path(str(audio) + ".import").read_text())

    def test_cloudburst(self):
        score = json.loads((SCENE / "cloudburst.json").read_bytes())
        source = SCENE.parent / "assets/audio/music/library" / (score["master"] + ".ogg")
        self.assertEqual(hashlib.sha256(source.read_bytes()).hexdigest(), score["sha256"])
        self.assertEqual(score["samples"] / score["rate"], score["duration"])
        self.assertEqual(len(score["beats"]), len(score["energy"]))
        self.assertEqual(score["beats"], sorted(set(score["beats"])))
        self.assertFalse(score["voices"]["lily"])
        for sequence in (score["captions"], score["voices"]["adela_voss"]):
            end = 0
            for row in sequence:
                self.assertLessEqual(end, row["start"])
                self.assertLess(row["start"], row["end"])
                self.assertLessEqual(row["end"], score["duration"])
                end = row["end"]
        for shape in score["voices"]["adela_voss"]:
            self.assertTrue(any(c["start"] <= shape["start"] < shape["end"] <= c["end"]
                                for c in score["captions"]))
        for note in score["bass_notes"]:
            self.assertIn(note["midi"], range(28, 56))
            self.assertLessEqual(note["seconds"] + note["duration"], score["duration"])
        for hit in score["attacks"]:
            self.assertLess(hit["time"], score["duration"])
            if hit["instrument"] == "piano":
                self.assertIn(hit["midi"], range(24, 97))
                self.assertIn(hit["side"], ["left", "right"])

    def test_switches(self):
        self.assertEqual(lights(1), 19)
        self.assertEqual(lights(8), 140)
        for board in validate(BASE.read_bytes())["machines"][0]["rounds"]:
            state = lights(board)
            for n in range(16):
                if board & (1 << n):
                    state ^= lights(1 << n)
            self.assertEqual(state, 0)

    def test_reject(self):
        bill = validate(NEXT.read_bytes())
        machine, tram = bill["machines"]
        for bad in ({"month": "2027-19"}, {"schema": True}, {"url": "x"},
                    {"performance": "unknown"}, {"patrons": []},
                    {"records": ["glass_orchard"] * 8}, {"records": ["../test"] + bill["records"][1:]},
                    {"machines": [machine, tram | {"bay": machine["bay"]}]},
                    {"machines": [tram | {"rounds": [10]}]}, {"machines": [machine | {"rounds": [0]}]},
                    {"machines": [machine | {"id": "../outside"}]}):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                validate(json.dumps(bill | bad).encode())

    def test_install_restore(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            for name in ("Orison.exe", "Orison.pck", "Hushbreakers.pck"):
                (folder / name).touch()
            active = folder / "Vantry.json"
            change(folder, NEXT)
            change(folder, NEXT)
            with self.assertRaises(ValueError):
                change(folder, folder / "Orison.pck")
            self.assertEqual(active.read_bytes(), NEXT.read_bytes())
            change(folder)
            self.assertEqual(active.read_bytes(), BASE.read_bytes())


if __name__ == "__main__":
    unittest.main()
