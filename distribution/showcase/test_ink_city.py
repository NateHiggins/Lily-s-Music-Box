"""Portable-show invariants for the four mechanical music sources."""
import json
import re
import struct
import unittest
from pathlib import Path

SHOW = Path(__file__).resolve().parents[2] / "game" / "showcase"


class InkCityTest(unittest.TestCase):
    def test_record_changes_have_clocks_and_key_cues(self):
        director = (SHOW / "ink_city.gd").read_text()
        slots = json.loads(director.split("const TRACKS = ")[1].split("var sides")[0])
        self.assertEqual(len(slots), 4)
        songs = json.loads((SHOW / "season.json").read_text(encoding="utf-8"))
        records = [name for room in slots for name in room]
        self.assertCountEqual(records, [k for k, v in songs.items() if "beats" in v])
        for name in records:
            with self.subTest(name=name):
                self.assertTrue((SHOW.parent / "assets/audio/music/library" / (name + ".ogg")).is_file())
                item = songs[name]
                beats = item["beats"]
                self.assertGreater(len(beats), 1)
                self.assertEqual(beats, sorted(set(beats)))
                piano = [hit for hit in item["attacks"] if hit["instrument"] == "piano"]
                self.assertTrue(piano)
                self.assertTrue(all(0 <= x["midi"] < 128 for x in piano))
                self.assertEqual(piano, sorted(piano, key=lambda x: x["time"]))

    def test_castings_and_pack(self):
        raw = (SHOW / "ink_city.glb").read_bytes()
        self.assertEqual(struct.unpack_from("<4sII", raw), (b"glTF", 2, len(raw)))
        model = json.loads(raw[20:20 + struct.unpack_from("<I", raw, 12)[0]])
        materials = {"Pearl", "Black", "Nickel", "Gold"}
        parts = set()
        for node in model["nodes"]:
            part, finish = node["name"].split("_")
            parts.add(part)
            self.assertIn(finish, materials)
            for prim in model["meshes"][node["mesh"]]["primitives"]:
                self.assertLessEqual({"POSITION", "NORMAL", "TANGENT", "TEXCOORD_0"}, set(prim["attributes"]))
        self.assertLessEqual({"Hat", "Organ", "Eyes", "Clock", "Mitt", "Parasol", "Tank",
                              "Lantern", "Pipe", "Whiskers", "Quaver", "Bellows", "Wheel",
                              "Paver", "Cup", "Pendant", "Passkey", "Cornet", "Slats",
                              "Seat", "Scissor", "Gazette", "Hull", "Sail"}, parts)
        build = Path(__file__).with_name("build.py").read_text()
        self.assertIn('"ink_city.glb"', build)
        for part in ("city", "stage", "roof", "skyline", "arcade", "street"):
            filename = "ink_" + part + ".gd"
            self.assertIn('"' + filename + '"', build)
            source = (SHOW / filename).read_text(encoding="utf-8")
            if part not in ("city", "stage"):
                self.assertEqual(len(re.findall(r"^\s+instrument\(", source, re.M)), 1)

    def test_city_script_dependencies_ship(self):
        build = Path(__file__).with_name("build.py").read_text()
        visited = set()
        pending = ["ink_city.gd"]
        while pending:
            name = pending.pop()
            if name in visited:
                continue
            visited.add(name)
            self.assertIn('"' + name + '"', build)
            source = (SHOW / name).read_text(encoding="utf-8")
            pending.extend(re.findall(r'res://showcase/(ink_\w+\.gd)"', source))
        self.assertIn("ink_tread.gd", visited)

    def test_ink_follows_the_deformed_surface(self):
        def deformation(part):
            shader = (SHOW / f"ink_{part}.gdshader").read_text()
            body = shader.split("void vertex()", 1)[1].split("}", 1)[0]
            return [line.strip() for line in body.splitlines()
                    if line.strip().startswith(("VERTEX.", "NORMAL.", "float u ="))]

        paint = deformation("band")
        self.assertTrue(any("arc" in line for line in paint))
        self.assertEqual(paint, deformation("line"))

    def test_counter_castings_have_independent_pivots(self):
        raw = (SHOW / "ink_band.glb").read_bytes()
        model = json.loads(raw[20:20 + struct.unpack_from("<I", raw, 12)[0]])
        groups = {node["name"].split("_")[0] for node in model["nodes"]}
        self.assertLessEqual({"Ice", "IceEcho", "Cherry", "Ripple", "Drawer"}, groups)
        self.assertLessEqual({f"Slip{i}" for i in range(6)}, groups)
