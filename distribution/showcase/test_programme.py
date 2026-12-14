import hashlib
import io
import json
import tempfile
import unittest
import zipfile
from pathlib import Path

from distribution.showcase.programme import BASE, SHELF, SCENE, change, lights, release_zip, validate, verified_update, qualify

NEXT = Path(__file__).with_name("last_tram.json")


def fixture_install(folder, default=BASE, lily=True):
    from distribution.showcase.build import HEADER, ENTRY, UINT32, field, append_member
    from windows_release_pck import WINDOWS_FORMAT
    for name in ("Orison.exe", "Hushbreakers.pck"):
        (folder / name).touch()
    sources = {"programme.json": default, "record_shelf.json": SCENE / "record_shelf.json",
               "guest_cabinet.gd": SCENE / "guest_cabinet.gd", "paper_jam.gd": SCENE / "paper_jam.gd"}
    for name in ("jukebox.gd", "live_set.gd", "cloudburst.json"):
        sources[name] = SCENE / name
    if lily:
        sources.update({key: SCENE / key for key in ("lily_midway.gd", "midway_track.gd")})
    with (folder / "Orison.pck").open("wb") as out:
        out.write(bytes(HEADER.size))
        entries = [append_member(out, "showcase/" + name, io.BytesIO(path.read_bytes()))
                   for name, path in sources.items()]
        directory = out.tell()
        out.write(UINT32.pack(len(entries)))
        for m in entries:
            out.write(field(m.path.encode()))
            out.write(ENTRY.pack(m.offset - HEADER.size, m.size, m.checksum, 0))
        out.seek(0)
        out.write(HEADER.pack(*WINDOWS_FORMAT, HEADER.size, directory))


class ProgrammeTests(unittest.TestCase):
    def test_calendar_and_poster_stock(self):
        from distribution.showcase.programme import calendar_bill, SEASON
        base = validate(BASE.read_bytes())
        alternate = validate(NEXT.read_bytes())
        art = set()
        for i, (song, row) in enumerate(SEASON.items(), 1):
            month = f"2027-{i:02d}"
            bill = calendar_bill(base, month)
            self.assertEqual(song, bill["performance"])
            self.assertEqual(bill, validate(json.dumps(bill).encode()))
            self.assertEqual(bill["records"], calendar_bill(alternate, month)["records"])
            self.assertNotIn(song, bill["records"])
            data = (SCENE / "posters" / f"{song}.webp").read_bytes()
            self.assertEqual(data[8:12], b"WEBP")
            art.add(hashlib.sha256(data).digest())
            if song in {"pull_up_a_chair", "waiting_for_the_cloudburst"}:
                continue
            recording = (SCENE.parent / "assets/audio/music/library" / f"{song}.ogg").read_bytes()
            self.assertEqual(hashlib.sha256(recording).hexdigest(), row["sha256"])
            marks = [at for at, _ in row["cuts"]]
            self.assertEqual(marks[0], 0)
            self.assertEqual(marks, sorted(set(marks)))
            self.assertLess(marks[-1], row["duration"])
            self.assertIn("floor", [shot for _, shot in row["cuts"]])
        self.assertEqual(len(art), 12)
        self.assertEqual(calendar_bill(base, "2026-12")["performance"], "pull_up_a_chair")
        self.assertEqual(calendar_bill(base, "2027-01")["performance"], "glass_orchard")

    def test_release_requires_tested_pair(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            fixture_install(folder)
            receipt = folder / "test.json"
            dest = folder / "edition.zip"
            source = {"bill": validate(BASE.read_bytes()), "performance": "Pull Up a Chair"}
            for key, name in {"table": "paper_jam.gd", "midway": "lily_midway.gd",
                              "scripts": "jukebox.gd", "edit": "live_set.gd",
                              "score": "cloudburst.json"}.items():
                source[key] = hashlib.sha256((SCENE / name).read_bytes()).hexdigest()
            source["player_sha256"] = {name: hashlib.sha256((folder / name).read_bytes()).hexdigest()
                                       for name in ("Orison.exe", "Orison.pck", "Hushbreakers.pck")}
            checks = [{"claim": label, "passed": True} for label in [
                "shared edition The Clockwork Midway", "back to arcade", "post-show floor",
                "saw all shots", "headline selection", "cabinet 7", "keyboard jump earns a note",
                "cabinet 8", "draw spring on glass"]]
            data = dict(kind="runtime_contract", schema_version=2, suite="VantryHub",
                        production_runtime=True, status="PASS", source=source, checks=checks)
            for bad in [data | {"status": "FAIL"}, data | {"checks": checks[:-1]},
                        data | {"source": source | {"edit": "old"}},
                        data | {"source": source | {"bill": validate(NEXT.read_bytes())}}]:
                receipt.write_text(json.dumps(bad))
                with self.assertRaises(ValueError):
                    release_zip(folder, BASE, receipt, dest)
                self.assertFalse(dest.exists())
            receipt.write_text(json.dumps(data))
            digest = release_zip(folder, BASE, receipt, dest)
            self.assertEqual(digest, release_zip(folder, BASE, receipt, folder / "retry.zip"))
            with self.assertRaises(FileExistsError):
                release_zip(folder, BASE, receipt, dest)
            street = folder / "route.json"
            route_source = dict(bill=source["bill"], player_sha256=source["player_sha256"],
                                expected_sha256=hashlib.sha256(BASE.read_bytes()).hexdigest())
            labels = ["weather catalogue", "Vantry interaction", "jump clears the front parapet",
                      "rubber landing complete", "walk from landing to east frontage", "walk past former street boundary",
                      "arrive at red leaf on foot", "free walk before show", "complete bill after restart",
                      "stage agrees with street", "bar to arcade", "arcade to bar before show"]
            labels.extend("street advertises " + m["title"] for m in source["bill"]["machines"])
            route = data | dict(suite="VantryRoute", selector="v2", source=route_source,
                                checks=[dict(claim=c, passed=True) for c in labels])
            for mismatch in [route | {"checks": route["checks"][:-1]},
                             route | {"source": route_source | {"player_sha256": {}}},
                             route | {"source": route_source | {"expected_sha256": "wrong"}},
                             route | {"source": route_source | {"bill": validate(NEXT.read_bytes())}}]:
                street.write_text(json.dumps(mismatch))
                with self.assertRaises(ValueError):
                    qualify(folder, dest, receipt, street)
            street.write_text(json.dumps(route))
            self.assertEqual(qualify(folder, dest, receipt, street), digest)
            (folder / "Orison.exe").write_bytes(b"another build")
            with self.assertRaisesRegex(ValueError, "changed since playtest"):
                release_zip(folder, BASE, receipt, folder / "other.zip")
            with zipfile.ZipFile(dest) as archive:
                self.assertEqual(archive.namelist(), ["Vantry.json", "README.txt", "build.json"])
                self.assertEqual(archive.read("Vantry.json"), BASE.read_bytes())

    def test_zip_install_verify_and_refusal_leave_restore_point_intact(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            fixture_install(folder)
            active, backup = folder / "Vantry.json", folder / "Vantry.previous"
            update = folder / "January.zip"
            bill = validate(NEXT.read_bytes())
            hashes = {name: hashlib.sha256((folder / name).read_bytes()).hexdigest()
                      for name in ("Orison.exe", "Orison.pck", "Hushbreakers.pck")}
            manifest = dict(month=bill["month"], edition=bill["edition"], player_sha256=hashes,
                            programme_sha256=hashlib.sha256(NEXT.read_bytes()).hexdigest(),
                            house_sha256=hashlib.sha256(BASE.read_bytes()).hexdigest())
            items = {"Vantry.json": NEXT.read_bytes(), "README.txt": b"Note",
                     "build.json": json.dumps(manifest).encode()}

            def pack(entries):
                with zipfile.ZipFile(update, "w") as z:
                    for name, data in entries.items():
                        z.writestr(name, data)
                return hashlib.sha256(update.read_bytes()).hexdigest()

            digest = pack(items)
            self.assertEqual(verified_update(folder, update, digest.upper())[0], NEXT.read_bytes())
            self.assertFalse(active.exists() or backup.exists())
            change(folder, update, digest)
            change(folder, update, digest)
            self.assertEqual(active.read_bytes(), NEXT.read_bytes())
            self.assertEqual(backup.read_bytes(), BASE.read_bytes())
            with self.assertRaisesRegex(ValueError, "SHA-256"):
                change(folder, update, "0" * 64)
            for bad in (items | {"../unwanted": b"x"}, items | {"Vantry.json": BASE.read_bytes()},
                        items | {"README.txt": b"x" * 16385}, items | {"build.json": b"{}"},
                        items | {"build.json": json.dumps(manifest | {"player_sha256": {}}).encode()}):
                with self.assertRaises(ValueError):
                    change(folder, update, pack(bad))
                self.assertEqual(active.read_bytes(), NEXT.read_bytes())
                self.assertEqual(backup.read_bytes(), BASE.read_bytes())
            update.write_bytes(b"not an archive")
            with self.assertRaises(ValueError):
                change(folder, update)
            self.assertEqual(change(folder), BASE.read_bytes())
            self.assertFalse(active.exists())

    def test_fallback_comes_from_older_player(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            old = NEXT.with_name("opening_night.json")
            fixture_install(folder, old, lily=False)
            with self.assertRaisesRegex(ValueError, "unavailable"):
                change(folder, BASE)
            self.assertFalse((folder / "Vantry.previous").exists())
            change(folder, NEXT)
            self.assertEqual((folder / "Vantry.previous").read_bytes(), old.read_bytes())
            self.assertEqual(change(folder), old.read_bytes())
            self.assertFalse((folder / "Vantry.json").exists())

    def test_cabinet_pack(self):
        from distribution.showcase.build import append_member, pack_cabinet_media

        out = io.BytesIO()
        index = []
        pack_cabinet_media(SCENE, lambda path, stream: index.append(append_member(out, path, stream)))
        self.assertEqual(len(set(m.path for m in index)), 7)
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
        blob = (SCENE / "arcade_works.glb").read_bytes()
        self.assertEqual(blob[:4], b"glTF")
        length = int.from_bytes(blob[12:16], "little")
        names = {n["name"].split("_")[0] for n in json.loads(blob[20:20+length])["nodes"]}
        self.assertTrue({"Deck", "Stapler", "Cam", "Doll", "Slat", "Tram", "Blind", "Passenger", "Valve"} <= names)
        self.assertEqual((SCENE / "midway/bell.wav").read_bytes()[8:12], b"WAVE")

    def test_paper_jam(self):
        bill = validate(BASE.read_bytes())
        table = next(m for m in bill["machines"] if m["game"] == "pinball")
        self.assertEqual((table["bay"], table["rounds"]), ("west", [3]))
        for name in ("arcade_works.glb", "nwc_click.ogg", "paper_jam.gd", "nwc/waltz.ogg",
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
            fixture_install(folder)
            active = folder / "Vantry.json"
            backup = folder / "Vantry.previous"
            change(folder, NEXT)
            change(folder, midway)
            change(folder, midway)
            self.assertFalse(active.exists())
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
            fixture_install(folder)
            active = folder / "Vantry.json"
            change(folder, NEXT)
            change(folder, NEXT)
            with self.assertRaises(ValueError):
                change(folder, folder / "Orison.pck")
            self.assertEqual(active.read_bytes(), NEXT.read_bytes())
            change(folder)
            self.assertFalse(active.exists())


if __name__ == "__main__":
    unittest.main()
