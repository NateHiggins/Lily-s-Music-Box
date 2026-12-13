import hashlib
import io
import json
import tempfile
import unittest
from pathlib import Path

from distribution.showcase.programme import BASE, SHELF, SCENE, change, lights, validate

NEXT = Path(__file__).with_name("last_tram.json")


class ProgrammeTests(unittest.TestCase):
    def test_cabinet_pack(self):
        from distribution.showcase.build import append_member, pack_cabinet_media

        out = io.BytesIO()
        index = []
        pack_cabinet_media(SCENE, lambda path, stream: index.append(append_member(out, path, stream)))
        self.assertEqual(len(set(m.path for m in index)), 26)
        for member in index:
            source = SCENE / member.path.removeprefix("res://showcase/")
            out.seek(member.offset)
            self.assertEqual(out.read(member.size), source.read_bytes())

    def test_lily_midway(self):
        self.assertEqual(validate(BASE.read_bytes()), validate(Path(__file__).with_name("lily_midway.json").read_bytes()))
        sample = Path(__file__).with_name("lily_midway.json")
        bill = validate(sample.read_bytes())
        entry = next(m for m in bill["machines"] if m["game"] == "lily")
        self.assertEqual((entry["bay"], entry["rounds"]), ("east", [3]))
        entry["rounds"] = [1]
        validate(json.dumps(bill).encode())
        for invalid in ([], [True], [2], [3, 3], [1.0], None):
            entry["rounds"] = invalid
            with self.assertRaises(ValueError):
                validate(json.dumps(bill).encode())
        for pose in ("jump_f_1", "fall_f_1", *(f"walk_f_{i}" for i in range(6))):
            header = (SCENE / "midway" / f"lily_{pose}.png").read_bytes()[:24]
            self.assertEqual(header[:8], b"\x89PNG\r\n\x1a\n")
            self.assertEqual(int.from_bytes(header[20:24], "big"), 48)
        self.assertEqual((SCENE / "midway/bell.wav").read_bytes()[8:12], b"WAVE")

    def test_paper_jam(self):
        bill = validate(BASE.read_bytes())
        table = next(m for m in bill["machines"] if m["game"] == "pinball")
        self.assertEqual((table["bay"], table["rounds"]), ("west", [3]))
        for name in ("nwc_cast.png", "nwc_click.ogg", "paper_jam.gd", "nwc/waltz.ogg",
                     "nwc/key.ogg", "nwc/card.ogg", "nwc/paper.ogg", "nwc/spring.ogg"):
            self.assertGreater((SCENE / name).stat().st_size, 1024)
        table["rounds"] = [5]
        validate(json.dumps(bill).encode())
        for invalid in ([4], [3, 3], [], [True]):
            table["rounds"] = invalid
            with self.assertRaises(ValueError):
                validate(json.dumps(bill).encode())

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
        opening = validate(Path(__file__).with_name("opening_night.json").read_bytes())
        for board in opening["machines"][0]["rounds"]:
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

    def test_midway_rollback_and_invalid_backup(self):
        midway = Path(__file__).with_name("lily_midway.json")
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            for name in ("Orison.exe", "Orison.pck", "Hushbreakers.pck"):
                (folder / name).touch()
            active = folder / "Vantry.json"
            backup = folder / "Vantry.previous"
            change(folder, NEXT)
            change(folder, midway)
            change(folder, midway)
            self.assertEqual(active.read_bytes(), midway.read_bytes())
            self.assertEqual(backup.read_bytes(), NEXT.read_bytes())
            change(folder)
            self.assertEqual(active.read_bytes(), NEXT.read_bytes())
            backup.write_bytes(b"{")
            with self.assertRaises(ValueError):
                change(folder)
            self.assertEqual(active.read_bytes(), NEXT.read_bytes())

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
