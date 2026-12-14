"""Regressions for the ten short interactive performances."""
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SONGS = json.loads((ROOT / "game/showcase/season.json").read_bytes())
FEATURES = json.loads(Path(__file__).with_name("season_features.json").read_bytes())


class SeasonTests(unittest.TestCase):
    def test_shipped_direction_matches_source(self):
        import numpy as np
        from season_direction import EDITS, PHRASES, perform
        self.assertEqual(set(FEATURES), set(EDITS))
        self.assertEqual(set(FEATURES), set(PHRASES))
        for song, features in FEATURES.items():
            with self.subTest(song=song):
                direction = perform(song, np.array(features["envelope"])/100)
                for field, expected in direction.items():
                    self.assertEqual(SONGS[song][field], expected)

    def test_voicing_and_silence(self):
        self.assertEqual(len(FEATURES), 10)
        for song, features in FEATURES.items():
            with self.subTest(song=song):
                row = SONGS[song]
                self.assertEqual(features["master"], row["sha256"])
                self.assertTrue(row["voices"]["adela_voss"])
                self.assertEqual(bool(row["voices"]["lily"]), song in {
                    "stripes_of_velvet", "a_threat_in_the_blue", "golden_hour_blinds",
                    "amber_rivers", "kindness_for_the_unseen"})
                for cast, cues in row["voices"].items():
                    previous = 0
                    for cue in cues:
                        a,b = cue["start"], cue["end"]
                        self.assertTrue(previous <= a < b <= row["duration"])
                        self.assertIn(cue["value"], list("ABCDEFGH"))
                        self.assertTrue(0 < cue["strength"] <= 1)
                        self.assertLessEqual(b-a,.152)
                        self.assertGreater(max(features["envelope"][max(0,int(100*a)-5):int(100*b)+2]),0)
                        previous = b
                previous = 0
                for caption in row["captions"]:
                    self.assertTrue(previous <= caption["start"] < caption["end"] <= row["duration"])
                    self.assertTrue(any(caption["text"]))
                    previous = caption["end"]
                self.assertEqual(bool(row["captions"]), song not in {"under_the_canopy","glass_orchard"})

    def test_camera_and_score(self):
        unique = set()
        director = (ROOT/"game/showcase/live_set.gd").read_text(encoding="utf8")
        for song in FEATURES:
            with self.subTest(song=song):
                row = SONGS[song]
                self.assertTrue(all(a<b for a,b in zip(row["wash"],row["wash"][1:])))
                self.assertLessEqual(row["wash"][-1],row["duration"])
                cuts = row["cuts"]
                unique.add(tuple(shot for _,shot in cuts))
                self.assertNotEqual(cuts[-1][1],"floor")
                walks = []
                for (a,shot),(b,_) in zip(cuts,cuts[1:]+[[row["duration"],"end"]]):
                    self.assertIn('"'+shot+'"',director)
                    self.assertGreater(b-a,.9)
                    if shot=="floor": walks.append(b-a)
                self.assertGreaterEqual(max(walks),3.5)
                for side in ["left","right"]:
                    notes = [n for n in row["attacks"] if n["instrument"]=="piano" and n["side"]==side]
                    self.assertTrue(notes)
                    self.assertTrue(all(24<=n["midi"]<=96 for n in notes))
                self.assertTrue(all(28<=n["midi"]<=55 for n in row["bass_notes"]))
        self.assertEqual(len(unique),10)

    def test_counter_inserts(self):
        prop_shots = {"till", "toast", "smoke", "fizz", "permit", "dance", "fan"}
        staged = set()
        for song in FEATURES:
            shots = [shot for _, shot in SONGS[song]["cuts"]]
            self.assertTrue(prop_shots.intersection(shots), song)
            staged.update(prop_shots.intersection(shots))
        self.assertEqual(staged, prop_shots)
        pack = (ROOT/"distribution/showcase/build.py").read_text(encoding="utf8")
        for stock in ["ink_band.glb","ink_band.gd","ink_band.gdshader","ink_line.gdshader"]:
            self.assertIn('"'+stock+'"',pack)
            self.assertTrue((ROOT/"game/showcase"/stock).is_file())

    def test_pickups_and_overlap(self):
        def active(song, who, t):
            return any(c["start"] <= t < c["end"] for c in SONGS[song]["voices"][who])
        for t in [0,3,7.89,14.2,22.21,28.5]:
            self.assertFalse(active("glass_orchard","adela_voss",t))
        for t in [6.6,15.5,24.21]:
            self.assertTrue(active("bloom_in_the_quiet","adela_voss",t))
        for t in [2.4,10,18.1,27]:
            self.assertFalse(active("bloom_in_the_quiet","adela_voss",t))
        self.assertTrue(active("amber_rivers","adela_voss",26.2))
        self.assertTrue(active("amber_rivers","lily",26.2))
        self.assertFalse(active("kindness_for_the_unseen","adela_voss",25.6))
        self.assertTrue(active("kindness_for_the_unseen","lily",25.6))
