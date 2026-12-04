"""The mystery drafts pass their own checker, and the checker can fail."""
from __future__ import annotations

import json
import pathlib
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
import check_mystery_dialogue as checker  # noqa: E402


class MysteryDialogueTests(unittest.TestCase):
    def setUp(self):
        self._dir = tempfile.TemporaryDirectory()
        self.folder = pathlib.Path(self._dir.name) / "drafts"
        shutil.copytree(checker.DRAFTS, self.folder)

    def tearDown(self):
        self._dir.cleanup()

    def edit(self, name, change):
        path = self.folder / f"{name}.json"
        doc = json.loads(path.read_text(encoding="utf8"))
        change(doc)
        path.write_text(json.dumps(doc), encoding="utf8")

    def failures(self):
        return "\n".join(checker.run(self.folder)[0])

    def test_the_drafts_pass(self):
        self.assertEqual(checker.run()[0], [])

    def test_mystery_presenter_needs_the_thread_cast_and_speaker_label(self):
        def change(tree):
            tree["nodes"]["mk_b5"]["presenter"] = "adela_voss"
            tree["nodes"]["mk_b5"].pop("speaker")
        self.edit("mae_kessler", change)
        failures = self.failures()
        self.assertIn("mae_kessler: node mk_b5 presenter is outside its thread cast", failures)
        self.assertIn("mae_kessler: node mk_b5 presenter needs a visible speaker label", failures)

    def test_unknown_delivery_is_rejected(self):
        self.edit("nadia_quell", lambda doc: doc["nodes"]["nq_c5"].update(delivery="silnet"))
        self.assertIn("nadia_quell: node nq_c5 has unsupported line delivery", self.failures())

    def test_a_resident_may_not_call_the_player_sir(self):
        self.edit("cam_ortiz", lambda d: d["nodes"]["co_e2"].update(line="Yes, sir."))
        self.assertIn("misaddresses the player", self.failures())

    def test_a_modern_term_fails(self):
        data = self.folder.parent / "data"
        (data / "dialogue").mkdir(parents=True)
        (data / "dialogue" / "x.json").write_text('{"line": "She was transgender."}', encoding="utf8")
        self.assertIn("transgender", "\n".join(checker.check_modern_terms(data)))

    def test_the_game_text_has_no_modern_terms(self):
        self.assertEqual(checker.check_modern_terms(checker.ROOT / "game/data"), [])

    def test_a_flag_nothing_grants_fails(self):
        self.edit("cam_ortiz", lambda d: d["threads"][0].update(requires=["m_nobody_grants_this"]))
        self.assertIn("m_nobody_grants_this", self.failures())

    def test_a_witness_visit_requires_a_carrier_and_an_authored_outcome(self):
        self.edit("carriers", lambda doc: doc["carriers"].pop("m_window_log"))
        self.edit("adela_voss", lambda doc: doc["nodes"]["av_w4"].pop("flag"))
        failures = self.failures()
        self.assertIn("temporal:owen_window has no physical carrier for m_window_log", failures)
        self.assertIn("temporal:owen_window has no authored dialogue granting m_adela_wants_roof", failures)

    def test_an_unused_carrier_is_still_rejected(self):
        self.edit("carriers", lambda doc: doc["carriers"].update(m_unused_notice="A note no one uses"))
        self.assertIn("carrier m_unused_notice is required by nothing", self.failures())

    def test_a_living_thread_may_not_speak_from_after_her_death(self):
        self.edit("adela_voss", lambda d: d["nodes"]["av_d3"].update(line="They found the body."))
        self.assertIn("speaks from after her death", self.failures())

    def test_two_threads_may_not_share_a_root(self):
        self.edit("adela_voss", lambda d: next(t for t in d["threads"] if t["id"] == "av_bridge").update(root="av_a1"))
        self.assertIn("shares root av_a1", self.failures())

    def test_a_withheld_bank_line_fails(self):
        self.edit("rhea_sato", lambda d: d["nodes"]["rs_s2"].update(bank="JF027-A01"))
        self.assertIn("excluded bank line", self.failures())

    def test_guests_keep_the_mirror_story_for_the_player_who_asks(self):
        tree = json.loads((checker.DRAFTS / "transient_guests.json").read_text(encoding="utf8"))
        nodes = tree["nodes"]
        rumor = nodes[tree["entries"]["tg_rumor"]]
        mirror = next(choice for choice in rumor["choices"] if choice["goto"] == "tg_r2")
        self.assertEqual(mirror["requires"], ["m_mirror_seen"])
        followup = next(thread for thread in tree["threads"] if thread["root"] == mirror["goto"])
        self.assertEqual(tree["entries"][followup["id"]], mirror["goto"])
        self.assertEqual(followup["requires"], ["m_mirror_seen"])
        self.assertEqual(mirror["unless"], ["mt:" + followup["id"]])
        quiet = rumor["silence_goto"]
        visited = set()
        while quiet:
            self.assertNotIn(quiet, visited)
            self.assertNotEqual(quiet, mirror["goto"])
            visited.add(quiet)
            quiet = nodes[quiet].get("silence_goto")

    def test_unless_requires_a_list_of_flag_names(self):
        self.edit("transient_guests", lambda tree: tree["nodes"]["tg_r1"]["choices"][0].update(unless="mt:tg_mirror"))
        self.assertIn("unless needs a nonempty list of flag names", self.failures())

    def test_a_choice_without_silence_fails(self):
        self.edit("cam_ortiz", lambda d: d["nodes"]["co_e1"].pop("silence_goto"))
        self.assertIn("no authored silence", self.failures())

    def test_a_requirement_cycle_is_caught(self):
        self.edit("cam_ortiz", lambda d: next(t for t in d["threads"] if t["id"] == "co_route").update(requires=["m_route_book"]))
        self.assertIn("can never open", self.failures())

    def test_the_letter_needs_the_route_book(self):
        def strip(doc):
            for node in doc["nodes"].values():
                if node.get("flag") == "m_route_book":
                    del node["flag"]
        self.edit("cam_ortiz", strip)
        self.assertIn("m_route_book", self.failures())

    def test_silence_may_not_lead_past_a_price(self):
        def silence_to_the_paid_hour(doc):
            doc["nodes"]["lfa_r1"]["silence_goto"] = "lfa_r2"
        self.edit("lily", silence_to_the_paid_hour)
        self.assertIn("silence reaches the paid node lfa_r2", self.failures())

    def test_silence_may_not_grant_what_a_question_must_earn(self):
        self.edit("mr_ewald", lambda d: d["nodes"]["ew_l1"].update(silence_goto="ew_l2"))
        self.assertIn("silence grants the gated node ew_l2", self.failures())


if __name__ == "__main__":
    unittest.main()
