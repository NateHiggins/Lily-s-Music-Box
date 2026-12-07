#!/usr/bin/env python3
"""Focused self-tests for tools/audit_orison_v2_completeness.py.

Runs against synthetic fixtures (a mini repo copied to a temp dir per
mutating test) plus a small read-only live-repository smoke section.
Production files are never modified.  Execute with:

    python tools/tests/test_orison_v2_completeness.py
"""

from __future__ import annotations

import io
import json
import shutil
import subprocess
import sys
import tempfile
import unittest

NL = chr(10)
from contextlib import redirect_stdout, redirect_stderr
from pathlib import Path
from unittest.mock import patch

TOOLS_DIR = Path(__file__).resolve().parents[1]
REPO_ROOT = TOOLS_DIR.parent
sys.path.insert(0, str(TOOLS_DIR))

import audit_orison_v2_completeness as audit  # noqa: E402

MINI_REPO = Path(__file__).resolve().parent / "fixtures" / \
    "v2_completeness" / "mini_repo"


def run_main(*argv):
    out, err = io.StringIO(), io.StringIO()
    with redirect_stdout(out), redirect_stderr(err):
        code = audit.main(list(argv))
    return code, out.getvalue(), err.getvalue()


def run_payload(root, *extra):
    code, out, err = run_main("--root", str(root), "--json", *extra)
    payload = json.loads(out) if out.strip().startswith("{") else {}
    return code, payload, err


def req(payload, rid):
    hits = [r for r in payload["requirements"] if r["id"] == rid]
    return hits[0] if hits else None


class TempRepo:
    def __enter__(self) -> Path:
        self._dir = tempfile.mkdtemp(prefix="v2_completeness_")
        self.root = Path(self._dir) / "repo"
        shutil.copytree(MINI_REPO, self.root)
        return self.root

    def __exit__(self, *exc):
        shutil.rmtree(self._dir, ignore_errors=True)


def edit_v2(root: Path, mutate):
    path = root / "game/data/orison_v2_blockout.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    mutate(data)
    path.write_text(json.dumps(data), encoding="utf-8")


def make_slice_complete(root: Path) -> None:
    """Mutate the fixture so FIRST_SLICE_TECHNICAL has zero blockers
    while the whole building stays obviously incomplete."""
    def mutate(data):
        data["levels"].append({"id": "B1", "y": -3.2})
        data["levels"].append({"id": "F04", "y": 9.6})
        data["spaces"] += [
            {"id": "F04_B_ALCOVE", "level": "F04", "class": "private",
             "rect": [-10, 5, -5, 9], "purpose": "player sleeping "
             "context"},
            {"id": "B1_SERVICE_HALL", "level": "B1", "class": "service",
             "rect": [0, -3, 4, 0], "purpose": "staff and maintenance "
             "route"},
            {"id": "B1_BOILER", "level": "B1", "class": "service",
             "rect": [4, -3, 9, 2],
             "purpose": "heat production, boiler firing and gauge "
                        "maintenance"},
            {"id": "F02_B_MAIN", "level": "F02", "class": "private",
             "rect": [5, 0, 10, 5], "purpose": "Lena living and rest"},
        ]
        data["doors"] += [
            {"id": "B1_SERVICE_DOOR", "level": "B1", "center": [4, -1],
             "width": 0.91, "connects": ["B1_SERVICE_HALL", "B1_BOILER"]},
            {"id": "F02_B_DOOR", "level": "F02", "center": [5, 0.5],
             "width": 0.91, "connects": ["F02_WEST_HALL", "F02_B_MAIN"]},
        ]
        data["anchors"] += [
            {"id": "F01_WATCHMAN_DETECTOR", "level": "F01",
             "position": [-8.0, 1.1, -2.0], "kind": "interaction"},
            {"id": "F01_NIGHT_REGISTER", "level": "F01",
             "position": [-7.5, 1.1, -2.0], "kind": "interaction"},
            {"id": "F01_SIGNAL_REGISTER", "level": "F01",
             "position": [-7.0, 1.1, -2.0], "kind": "interaction"},
            {"id": "F01_TOUR_KEY_GUARD", "level": "F01",
             "position": [-6.5, 1.1, -2.0], "kind": "interaction"},
            {"id": "F02_B_RADIATOR_01", "level": "F02",
             "position": [9.5, 0.4, 4.0], "kind": "interaction"},
            {"id": "B1_BOILER_01", "level": "B1",
             "position": [6.0, 1.0, 0.0], "kind": "interaction"},
            {"id": "F04_B_BED", "level": "F04",
             "position": [-8.0, 0.55, 7.0], "kind": "semantic"},
            {"id": "F04_B_BEDSIDE_RETURN", "level": "F04",
             "position": [-7.0, 0.0, 7.0], "kind": "clearance"},
        ]
    edit_v2(root, mutate)
    write_spatial_checkpoint(root)
    write_composition_proof(root)
    write_spatial_acceptance(root)


def write_spatial_checkpoint(root: Path) -> None:
    """Later spatial construction: an M08E-class SPATIAL checkpoint."""
    (root / "design" /
     "ORISON_V2_MINI_M08E_SPATIAL_OWNERS_CHECKPOINT_2026-08-28.md"
     ).write_text(
        "# Mini M08E spatial owners checkpoint (synthetic fixture)\n\n"
        "Status: AUTOMATED SPATIAL PROOF COMPLETE (fixture).\n\n"
        "Built `F01_WATCHMAN_DETECTOR`, `F01_NIGHT_REGISTER`, "
        "`F01_SIGNAL_REGISTER`, `F01_TOUR_KEY_GUARD`, `F02_B_MAIN`, "
        "`F02_B_DOOR`, `F02_B_RADIATOR_01`, `B1_SERVICE_HALL`, "
        "`B1_BOILER`, `B1_SERVICE_DOOR`, `B1_BOILER_01`, "
        "`F04_B_ALCOVE`, `F04_B_BED` and `F04_B_BEDSIDE_RETURN`.\n",
        encoding="utf-8")


def write_composition_proof(root: Path) -> None:
    """Synthetic executed-contract receipt; never production runtime proof."""
    packet = root / "art/renders/orison_v2/mini_m08f_composition"
    packet.mkdir(parents=True, exist_ok=True)
    source = root / "game/tests/mini_runtime_contract_test.gd"
    source.parent.mkdir(parents=True, exist_ok=True)
    source.write_text("# Synthetic audit fixture; not a production test.\n",
                      encoding="utf-8")
    (packet / "runtime_authority_receipt.json").write_text(json.dumps({
        "schema_version": 2,
        "evidence_kind": "runtime_contract",
        "production_runtime": True,
        "selector": "v2",
        "source": {"test_path": source.relative_to(root).as_posix(),
                   "test_sha256": audit.sha256_file(source),
                   "runtime_inputs_sha256": audit.runtime_inputs_sha256(root),
                   "repository_head": "1" * 40},
        "execution": {"completed": True, "exit_code": 0, "timed_out": False},
        "contracts": {
            "production_composition": {"executed": True, "status": "PASS",
                "identities": ["F01_WATCHMAN_DETECTOR", "F01_NIGHT_REGISTER",
                    "F01_SIGNAL_REGISTER", "F01_TOUR_KEY_GUARD",
                    "F02_B_RADIATOR_01", "B1_BOILER_01"]},
            "save_reconstruction": {"executed": True, "status": "PASS"},
            "premature_action_denial": {"executed": True, "status": "PASS"},
            "teardown": {"executed": True, "status": "PASS",
                "measurement_scope": "runtime_owned", "retained_nodes": 0,
                "retained_resources": 0, "retained_playbacks": 0},
        }}), encoding="utf-8")
    rows = [
        ("Watchman detector", "WatchmanClockProp",
         "F01_WATCHMAN_DETECTOR", "FirstShiftDirector observes"),
        ("Night register", "NightRegisterProp", "F01_NIGHT_REGISTER",
         "Register receipt in RealityState"),
        ("Signal register", "WatchRegisterProp", "F01_SIGNAL_REGISTER",
         "Session signal facts only"),
        ("Tour key", "TourKeyGuardProp", "F01_TOUR_KEY_GUARD",
         "Transient guard custody"),
        ("2B radiator", "RadiatorProp", "F02_B_RADIATOR_01",
         "WorkOrders job facts"),
        ("B1 boiler", "BoilerProp", "B1_BOILER_01",
         "WorkOrders comparison facts"),
    ]
    table = "\n".join(
        f"| {name} | `{cls}` | Same class at `{ident}` | {owner} | "
        f"Mounted prop |" for name, cls, ident, owner in rows)
    (root / "design" /
     "ORISON_V2_MINI_M08F_RUNTIME_COMPOSITION_CHECKPOINT_2026-08-28.md"
     ).write_text(
        "# Mini M08F runtime-composition checkpoint (synthetic)\n\n"
        "Status: TECHNICAL PASS (fixture).\n\n"
        "| Contract | v1 composition | v2 composition | Durable/save "
        "owner | Teardown owner |\n|---|---|---|---|---|\n" + table +
        "\n\nEvidence packet: "
        "art/renders/orison_v2/mini_m08f_composition/\n",
        encoding="utf-8")


def write_spatial_acceptance(root: Path) -> None:
    """Later human acceptance matching the curated grant pattern."""
    (root / "design" /
     "ORISON_V2_MINI_M08E_A_HUMAN_ACCEPTANCE_RECEIPT_2026-08-28.md"
     ).write_text(
        "# Mini M08E-A human acceptance receipt (synthetic fixture)\n\n"
        "- Verdict: **PASS for the gray-box spatial contract**\n"
        "- Owner statement: fixture acceptance of the ritual station, "
        "2B stance and B1 route.\n", encoding="utf-8")


def add_golden_acceptance(root: Path) -> None:
    (root / "design" /
     "ORISON_V2_MINI_GOLDEN_HUMAN_ACCEPTANCE_2026-08-28.json").write_text(
        json.dumps({
            "schema_version": 1,
            "receipt_type": "orison_v2_golden_shift_acceptance",
            "reviewed_commit": "fixture0",
            "verdict": "PASS",
            "scope": "Eleven golden-shift beats under explicit v2 "
                     "selection.",
            "authorization": {"m09": False, "production_cutover": False},
        }), encoding="utf-8")


class UntouchedFixtureTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.code, cls.payload, _ = run_payload(MINI_REPO)

    def test_untouched_building_is_blocked_not_clean(self):
        self.assertEqual(self.code, 2)
        self.assertTrue(
            self.payload["blockers_by_scope"]["PRODUCTION_CUTOVER"])

    def test_missing_apartment(self):
        record = req(self.payload, "unit.2B")
        self.assertEqual(record["status"], "ABSENT")
        self.assertIn("FIRST_SLICE_TECHNICAL", record["blocking_scopes"])
        self.assertIn("PRODUCTION_CUTOVER", record["blocking_scopes"])

    def test_missing_floor_blocks_dependents(self):
        record = req(self.payload, "floor.B1")
        self.assertEqual(record["status"], "ABSENT")
        boiler = req(self.payload, "b1.boiler_room")
        self.assertIn("floor B1 absent from v2", boiler["blocked_by"])

    def test_shell_only_room(self):
        record = req(self.payload, "circ.F02.public_landing")
        self.assertEqual(record["status"], "SHELL_ONLY")

    def test_room_without_entrance_drags_floor(self):
        record = req(self.payload, "floor.F01")
        self.assertEqual(record["status"], "SHELL_ONLY")
        self.assertIn("F01_DEAD_STORE", record["provenance"][0])

    def test_anchor_without_room(self):
        anchors = [a["anchor"] for a in self.payload["anchor_only"]]
        self.assertEqual(anchors, ["FLOATING_ANCHOR"])

    def test_unit_minimums_proven_via_purpose_not_id(self):
        for func in ("entry", "living", "cooking", "sanitary", "sleep",
                     "storage"):
            record = req(self.payload, f"unit.2A.{func}")
            self.assertIsNotNone(record, func)
            self.assertGreaterEqual(
                audit.RANK[record["status"]],
                audit.RANK["SPATIALLY_PROVEN"], func)

    def test_missing_service_connection(self):
        heat = req(self.payload, "service.heat_stack")
        self.assertEqual(heat["status"], "SHELL_ONLY")
        telephone = req(self.payload, "service.telephone_riser")
        self.assertEqual(telephone["status"], "ABSENT")

    def test_preserved_v1_fallback(self):
        record = req(self.payload, "save.bedside_return")
        self.assertEqual(record["status"], "ABSENT")
        self.assertTrue(record["temporary_v1_fallback"])
        self.assertIn("V1_RETIREMENT", record["blocking_scopes"])

    def test_runtime_only_identity(self):
        record = req(self.payload, "interaction.LobbyPorterBoard")
        self.assertEqual(record["status"], "RUNTIME_PROVEN")
        self.assertEqual(record["blocking_scopes"], [])

    def test_checkpointed_then_removed_room_is_stale(self):
        tokens = [s["token"]
                  for s in self.payload["stale_checkpoint_ids"]]
        self.assertIn("F02_GONE_ROOM", tokens)

    def test_human_accepted_but_runtime_incomplete(self):
        record = req(self.payload, "human.route_readability")
        self.assertEqual(record["status"], "HUMAN_ACCEPTED")
        self.assertEqual(self.code, 2)

    def test_screenshot_receipt_is_not_acceptance(self):
        record = req(self.payload, "human.whole_building_navigation")
        self.assertEqual(record["status"], "ABSENT")
        receipts = req(self.payload, "evidence.receipts")
        self.assertEqual(receipts["status"], "RUNTIME_PROVEN")

    def test_alias_handling(self):
        coverage = self.payload["v1_room_coverage"]
        self.assertIn({"v1": "F01_OFFICE", "v2": "F01_WATCH"},
                      coverage["aliased"])
        self.assertIn("F01_HALL", coverage["unrepresented"])

    def test_pseudo_room_exclusion(self):
        coverage = self.payload["v1_room_coverage"]
        self.assertIn("F01_NAVIGATION",
                      coverage["pseudo_rooms_excluded"])
        self.assertNotIn("F01_NAVIGATION", coverage["unrepresented"])

    def test_case_blocked_by_missing_unit(self):
        record = req(self.payload, "case.juno_feedback_tetris")
        self.assertIn("unit 2C absent from v2", record["blocked_by"])

    def test_keyed_case_definitions_keep_their_identity_and_origin(self):
        with TempRepo() as root:
            case_path = root / "game/data/reality_cases.json"
            case_path.write_text(json.dumps({
                "mina_caption_crisis": {
                    "unit": "2A", "origin_node": "F02_A_MONITOR_01", "enabled": True,
                },
                "juno_feedback_tetris": {"unit": "2C", "enabled": False},
            }), encoding="utf-8")
            _, keyed, _ = run_payload(root)
            for case_id in ("mina_caption_crisis", "juno_feedback_tetris"):
                rid = f"case.{case_id}"
                self.assertEqual(req(keyed, rid), req(self.payload, rid), rid)
            self.assertEqual(req(keyed, "save.unit_rect_facts"),
                             req(self.payload, "save.unit_rect_facts"))

    def test_queue_starts_with_m08e(self):
        queue = self.payload["queue"]
        self.assertEqual(queue[0]["id"], "M08E-f01-rituals-2b-b1")
        for item in queue:
            for field in ("scope", "prerequisite", "blocked_consumers",
                          "required_ids", "automated_proof",
                          "human_evidence", "files_change",
                          "files_forbidden", "exit"):
                self.assertIn(field, item)

    def test_queue_places_default_flip_after_full_building_proof(self):
        ids = [item["id"] for item in self.payload["queue"]]
        m09 = ids.index("M09-production-cutover-proposal")
        self.assertGreater(m09, ids.index(
            "M16-whole-building-performance-navigation"))
        self.assertGreater(m09, ids.index(
            "M15-whole-building-runtime-matrix"))
        self.assertGreater(m09, ids.index("M11-structural-floors"))
        self.assertGreater(m09, ids.index(
            "M12-apartments-by-case-dependency"))
        self.assertEqual(ids[-1], "M18-v1-retirement")

    def test_production_blockers_include_whole_building_gaps(self):
        production = set(
            self.payload["blockers_by_scope"]["PRODUCTION_CUTOVER"])
        first_slice = set(
            self.payload["blockers_by_scope"]["FIRST_SLICE_TECHNICAL"])
        self.assertTrue(first_slice <= production)
        for gap in ("floor.F05", "floor.F06", "floor.ROOF", "unit.2C",
                    "acoustic.v2_rederivation", "case.juno_feedback_"
                    "tetris", "service.electrical_riser"):
            self.assertIn(gap, production, gap)

    def test_fallbacks_block_retirement_superset(self):
        retirement = set(
            self.payload["blockers_by_scope"]["V1_RETIREMENT"])
        production = set(
            self.payload["blockers_by_scope"]["PRODUCTION_CUTOVER"])
        self.assertTrue(production <= retirement)
        self.assertIn("retirement.authorization", retirement)

    def test_no_percentage_anywhere(self):
        text = json.dumps(self.payload["summary"])
        self.assertNotIn("percent", text.lower())
        self.assertNotIn("%", text)

    def test_no_git_metadata_needed(self):
        self.assertFalse((MINI_REPO / ".git").exists())


class DomesticMinimumWordSetTests(unittest.TestCase):
    """DEV-GUARD-1 Part B: the domestic minimums are a word-set predicate.

    Phrase containment made the entry minimum depend on English word
    order and punctuation, so a comma inside "privacy, coat storage and
    distribution" reported a built and accepted vestibule as ABSENT.
    """

    ENTRY = audit.UNIT_FUNCTIONS["entry"]["word_groups"]
    SLEEP = audit.UNIT_FUNCTIONS["sleep"]["word_groups"]
    STORAGE = audit.UNIT_FUNCTIONS["storage"]["word_groups"]

    def entry_matches(self, purpose, space_id="X"):
        return audit.match_purpose_words(
            {"id": space_id, "purpose": purpose}, self.ENTRY)

    def test_the_real_2b_vestibule_string(self):
        self.assertTrue(self.entry_matches(
            "2B privacy, coat storage and distribution"))

    def test_decorated_phrasing(self):
        for purpose in (
                "privacy and distribution",           # the plain phrase
                "privacy, coat storage and distribution",   # comma
                "privacy and parcel distribution",    # inserted word
                "distribution and privacy",           # reordered
                "Privacy And Distribution",           # case
                "distribution of post; privacy for 5A",     # punctuation
                "weather lock",                       # the alternative
                "lock against the weather",           # reordered alt
        ):
            self.assertTrue(self.entry_matches(purpose), purpose)

    def test_one_keyword_alone_does_not_satisfy_a_two_word_group(self):
        for purpose in (
                "coat storage and distribution",      # no privacy
                "privacy screen and coat rail",       # no distribution
                "weather-facing apron",               # no lock
                "lock-up store",                      # no weather
                "cooking and washing",                # neither
        ):
            self.assertFalse(self.entry_matches(purpose), purpose)

    def test_authored_inflections_still_count(self):
        # Requiring whole-word equality would have regressed the three
        # 4B spaces that say "sleeping"; prefix matching is deliberate.
        for purpose in ("player sleeping context",
                        "closet and sleeping-alcove distribution",
                        "bath and sleeping-zone distribution",
                        "sleep and clothes storage"):
            self.assertTrue(audit.match_purpose_words(
                {"id": "X", "purpose": purpose}, self.SLEEP), purpose)

    def test_matching_reads_purpose_never_the_id(self):
        loud_id = {"id": "F09_A_PRIVACY_DISTRIBUTION_VESTIBULE",
                   "purpose": "coal delivery"}
        self.assertFalse(audit.match_purpose_words(loud_id, self.ENTRY))
        self.assertFalse(audit.match_purpose_words(loud_id, self.STORAGE))
        # ...and a bare id with no purpose at all satisfies nothing.
        self.assertFalse(audit.match_purpose_words(
            {"id": "F09_A_SLEEP"}, self.SLEEP))

    def test_class_fallback_survives_for_sanitary(self):
        spec = audit.UNIT_FUNCTIONS["sanitary"]
        wet = {"id": "X", "class": "wet", "purpose": "tiled room"}
        self.assertTrue(audit.match_purpose_words(
            wet, spec["word_groups"], spec["class_any"]))
        dry = {"id": "X", "class": "private", "purpose": "tiled room"}
        self.assertFalse(audit.match_purpose_words(
            dry, spec["word_groups"], spec["class_any"]))

    def test_decorated_vestibule_satisfies_the_unit_entry_minimum(self):
        """End to end: the ledger, not just the predicate."""
        with TempRepo() as root:
            def mutate(data):
                for space in data["spaces"]:
                    if space["id"] == "F02_A_VESTIBULE":
                        space["purpose"] = ("2A privacy, coat storage "
                                            "and distribution")
            edit_v2(root, mutate)
            _, payload, _ = run_payload(root)
            record = req(payload, "unit.2A.entry")
            self.assertNotEqual(record["status"], "ABSENT")
            self.assertIn("F02_A_VESTIBULE", " ".join(record["provenance"]))

    def test_a_decoy_room_inside_the_unit_does_not_satisfy_entry(self):
        """One keyword in an unrelated room is not a vestibule."""
        with TempRepo() as root:
            def mutate(data):
                for space in data["spaces"]:
                    if space["id"] == "F02_A_VESTIBULE":
                        # No longer an entry: only one of the two words.
                        space["purpose"] = "2A coat and parcel storage"
                data["spaces"].append(
                    {"id": "F02_A_DECOY", "level": "F02", "class": "private",
                     "rect": [20, 20, 24, 24],
                     "purpose": "privacy screen for the bath door"})
                data["doors"].append(
                    {"id": "F02_A_DECOY_DOOR", "level": "F02",
                     "center": [20, 22], "width": 0.8,
                     "connects": ["F02_A_MAIN", "F02_A_DECOY"]})
            edit_v2(root, mutate)
            _, payload, _ = run_payload(root)
            record = req(payload, "unit.2A.entry")
            self.assertEqual(record["status"], "ABSENT")
            self.assertIn("No entry purpose", record["notes"])


class ServiceRouteConnectionTests(unittest.TestCase):
    """A service route is the typed direct hall/core transfer."""

    @staticmethod
    def add_f02_decoy_crossing(data, direct=False):
        data["spaces"] += [
            {"id": "F02_SERVICE_HALL", "level": "F02",
             "class": "service", "rect": [20, 0, 24, 3],
             "purpose": "staff and maintenance route"},
            {"id": "F02_SERVICE_CROSSING", "level": "F02",
             "class": "service", "rect": [20, -2, 24, 0],
             "purpose": "controlled public threshold across the service "
                        "spine"},
            {"id": "F02_SERVICE_CORE", "level": "F02", "class": "core",
             "rect": [24, 0, 27, 3],
             "purpose": "service lift and stair"},
        ]
        data["openings"] += [
            {"id": "F02_HALL_CROSSING", "level": "F02",
             "connects": ["F02_SERVICE_HALL", "F02_SERVICE_CROSSING"]},
            {"id": "F02_CROSSING_CORE", "level": "F02",
             "connects": ["F02_SERVICE_CROSSING", "F02_SERVICE_CORE"]},
        ]
        if direct:
            data["openings"].append(
                {"id": "F02_SERVICE_HALL_CORE_OPENING", "level": "F02",
                 "center": [24, 1.5], "width": 1.2, "height": 2.4,
                 "axis": "z", "shared_wall_owner": "F02_SERVICE_CORE",
                 "connects": ["F02_SERVICE_HALL", "F02_SERVICE_CORE"]})

    def test_decoy_crossing_path_does_not_satisfy_service_route(self):
        with TempRepo() as root:
            edit_v2(root, self.add_f02_decoy_crossing)
            _, payload, _ = run_payload(root)
            record = req(payload, "circ.F02.service_route")
            self.assertEqual(record["status"], "SHELL_ONLY")
            self.assertEqual(record["scope"]["space"],
                             "F02_SERVICE_HALL")
            self.assertNotIn("F02_SERVICE_CROSSING",
                             record["scope"].values())
            self.assertIn("No direct door or cased opening",
                          record["notes"])

    def test_direct_hall_core_edge_promotes_shell_to_programmed(self):
        with TempRepo() as root:
            edit_v2(root, self.add_f02_decoy_crossing)
            _, before, _ = run_payload(root)
            self.assertEqual(req(before, "circ.F02.service_route")["status"],
                             "SHELL_ONLY")

            def add_direct(data):
                data["openings"].append(
                    {"id": "F02_SERVICE_HALL_CORE_OPENING",
                     "level": "F02",
                     "center": [24, 1.5], "width": 1.2,
                     "height": 2.4, "axis": "z",
                     "shared_wall_owner": "F02_SERVICE_CORE",
                     "connects": ["F02_SERVICE_HALL",
                                  "F02_SERVICE_CORE"]})

            edit_v2(root, add_direct)
            _, after, _ = run_payload(root)
            record = req(after, "circ.F02.service_route")
            self.assertEqual(record["status"], "PROGRAMMED")
            self.assertEqual(record["scope"]["connection"],
                             "F02_SERVICE_HALL_CORE_OPENING")

    def test_geometryless_direct_record_remains_shell_only(self):
        with TempRepo() as root:
            edit_v2(root, lambda data:
                    self.add_f02_decoy_crossing(data, direct=True))

            def strip_geometry(data):
                edge = next(row for row in data["openings"]
                            if row["id"] ==
                            "F02_SERVICE_HALL_CORE_OPENING")
                for key in ("center", "width", "height", "axis"):
                    edge.pop(key)

            edit_v2(root, strip_geometry)
            _, payload, _ = run_payload(root)
            record = req(payload, "circ.F02.service_route")
            self.assertEqual(record["status"], "SHELL_ONLY")
            self.assertNotIn("connection", record["scope"])

    def test_cardinal_door_yaw_derives_shared_boundary_axis(self):
        with TempRepo() as root:
            edit_v2(root, self.add_f02_decoy_crossing)

            def add_door(data):
                data["doors"].append(
                    {"id": "F02_SERVICE_HALL_CORE_DOOR",
                     "level": "F02", "center": [24, 1.5],
                     "width": 0.91, "height": 2.13,
                     "yaw": 1.5707963,
                     "connects": ["F02_SERVICE_HALL",
                                  "F02_SERVICE_CORE"]})

            edit_v2(root, add_door)
            _, payload, _ = run_payload(root)
            record = req(payload, "circ.F02.service_route")
            self.assertEqual(record["status"], "PROGRAMMED")
            self.assertEqual(record["scope"]["connection"],
                             "F02_SERVICE_HALL_CORE_DOOR")

    def test_axisless_yaw_opening_cannot_masquerade_as_a_door(self):
        with TempRepo() as root:
            edit_v2(root, lambda data:
                    self.add_f02_decoy_crossing(data, direct=True))

            def replace_axis_with_yaw(data):
                edge = next(row for row in data["openings"]
                            if row["id"] ==
                            "F02_SERVICE_HALL_CORE_OPENING")
                edge.pop("axis")
                edge["yaw"] = 1.5707963

            edit_v2(root, replace_axis_with_yaw)
            _, payload, _ = run_payload(root)
            record = req(payload, "circ.F02.service_route")
            self.assertEqual(record["status"], "SHELL_ONLY")
            self.assertNotIn("connection", record["scope"])

    def test_direct_route_preserves_exact_spatial_evidence_tier(self):
        with TempRepo() as root:
            edit_v2(root, lambda data:
                    self.add_f02_decoy_crossing(data, direct=True))
            (root / "design" /
             "ORISON_V2_MINI_SERVICE_ROUTE_CHECKPOINT_2026-08-28.md"
             ).write_text(
                "# Synthetic service route checkpoint\n\nBuilt "
                "`F02_SERVICE_HALL`, `F02_SERVICE_CORE` and "
                "`F02_SERVICE_HALL_CORE_OPENING`.\n", encoding="utf-8")
            _, payload, _ = run_payload(root)
            record = req(payload, "circ.F02.service_route")
            self.assertEqual(record["status"], "SPATIALLY_PROVEN")

    def test_endpoint_only_evidence_cannot_promote_an_unproved_edge(self):
        with TempRepo() as root:
            edit_v2(root, lambda data:
                    self.add_f02_decoy_crossing(data, direct=True))
            (root / "design" /
             "ORISON_V2_MINI_ENDPOINTS_CHECKPOINT_2026-08-28.md"
             ).write_text(
                "# Synthetic endpoint-only checkpoint\n\nBuilt and traversed "
                "`F02_SERVICE_HALL` and `F02_SERVICE_CORE`.\n",
                encoding="utf-8")
            _, payload, _ = run_payload(root)
            record = req(payload, "circ.F02.service_route")
            self.assertEqual(record["status"], "PROGRAMMED")

    def test_f03_style_core_without_lateral_hall_is_absent(self):
        with TempRepo() as root:
            def add_bare_core(data):
                data["levels"].append({"id": "F03", "y": 6.4})
                data["spaces"].append(
                    {"id": "F03_SERVICE_CORE", "level": "F03",
                     "class": "core", "rect": [24, 0, 27, 3],
                     "purpose": "intermediate service lift and stair "
                                "transfer"})
                data["stairs"].append(
                    {"id": "SERVICE_F02_F03", "kind": "u",
                     "from": "F02", "to": "F03",
                     "origin": [25, 1], "width": 1.2})

            edit_v2(root, add_bare_core)
            _, payload, _ = run_payload(root)
            self.assertEqual(req(payload, "circ.F03.service_core")["status"],
                             "PROGRAMMED")
            route = req(payload, "circ.F03.service_route")
            self.assertEqual(route["status"], "ABSENT")
            self.assertIn("No class=service lateral hall", route["notes"])


class ScopeAndModeTests(unittest.TestCase):
    def test_clean_scope_unit_2a(self):
        code, payload, _ = run_payload(MINI_REPO, "--unit", "2A")
        self.assertEqual(code, 0, [r["id"]
                                   for r in payload["requirements"]
                                   if r["blocking_scopes"]])

    def test_incomplete_scope_unit_2c_blocks_production(self):
        # An absent non-first-slice case unit blocks production cutover,
        # so even a scoped query is BLOCKED, not merely incomplete.
        code, payload, _ = run_payload(MINI_REPO, "--unit", "2C")
        self.assertEqual(code, 2)
        record = req(payload, "unit.2C")
        self.assertIn("PRODUCTION_CUTOVER", record["blocking_scopes"])
        self.assertNotIn("FIRST_SLICE_TECHNICAL",
                         record["blocking_scopes"])

    def test_retirement_only_scope_is_incomplete_not_blocked(self):
        with TempRepo() as root:
            make_slice_complete(root)
            code, payload, _ = run_payload(root, "--space", "F04_B_BED")
            ids = {r["id"] for r in payload["requirements"]}
            self.assertEqual(ids, {"save.bedside_return"})
            self.assertEqual(code, 1)

    def test_floor_filter(self):
        code, payload, _ = run_payload(MINI_REPO, "--floor", "F01")
        floors = {r["scope"].get("floor") for r in payload["requirements"]
                  if r["scope"].get("floor")}
        self.assertEqual(floors, {"F01"})

    def test_blockers_only_means_production_cutover(self):
        code, payload, _ = run_payload(MINI_REPO, "--blockers-only")
        self.assertEqual(code, 2)
        self.assertTrue(payload["requirements"])
        self.assertEqual(payload["queried_scopes"],
                         ["PRODUCTION_CUTOVER"])
        self.assertTrue(all("PRODUCTION_CUTOVER" in r["blocking_scopes"]
                            for r in payload["requirements"]))
        # The alias must be WIDE: more than the ten first-slice blockers.
        self.assertGreater(len(payload["requirements"]), 20)

    def test_blockers_for_first_slice_is_narrow(self):
        code, payload, _ = run_payload(MINI_REPO, "--blockers-for",
                                       "first-slice")
        self.assertEqual(code, 2)
        ids = {r["id"] for r in payload["requirements"]}
        self.assertLessEqual(len(ids), 12)
        self.assertIn("unit.2B", ids)
        self.assertNotIn("floor.F05", ids)
        self.assertNotIn("unit.2C", ids)

    def test_complete_first_slice_is_not_production_ready(self):
        with TempRepo() as root:
            make_slice_complete(root)
            code, payload, _ = run_payload(root, "--blockers-for",
                                           "first-slice")
            self.assertEqual(code, 0, [r["id"]
                                       for r in payload["requirements"]])
            self.assertEqual(payload["banner"],
                             audit.FIRST_SLICE_BANNER)
            code2, payload2, _ = run_payload(root, "--blockers-for",
                                             "production-cutover")
            self.assertEqual(code2, 2)
            production = {r["id"] for r in payload2["requirements"]}
            for gap in ("floor.F05", "floor.F06", "floor.ROOF",
                        "unit.2C", "acoustic.v2_rederivation"):
                self.assertIn(gap, production, gap)
            code3, _, _ = run_payload(root)
            self.assertEqual(code3, 2)

    def test_first_slice_banner_in_text_mode(self):
        with TempRepo() as root:
            make_slice_complete(root)
            code, out, _ = run_main("--root", str(root),
                                    "--blockers-for", "first-slice")
            self.assertEqual(code, 0)
            self.assertIn(audit.FIRST_SLICE_BANNER, out)

    def test_golden_shift_can_pass_while_full_building_blocked(self):
        with TempRepo() as root:
            make_slice_complete(root)
            add_golden_acceptance(root)
            code, payload, _ = run_payload(root, "--blockers-for",
                                           "golden-shift")
            self.assertEqual(code, 0, [r["id"]
                                       for r in payload["requirements"]])
            code2, _, _ = run_payload(root, "--blockers-for",
                                      "full-building")
            self.assertEqual(code2, 2)
            code3, _, _ = run_payload(root)
            self.assertEqual(code3, 2)

    def test_whole_building_exit_zero_is_completion(self):
        # The unfiltered command is the operational definition of the
        # completed rebuild: it must stay nonzero while any scope up to
        # PRODUCTION_CUTOVER is blocked, even with the slice and golden
        # shift clean.
        with TempRepo() as root:
            make_slice_complete(root)
            add_golden_acceptance(root)
            code, payload, _ = run_payload(root)
            self.assertEqual(code, 2)
            self.assertTrue(
                payload["blockers_by_scope"]["PRODUCTION_CUTOVER"])

    def test_markdown_mode(self):
        code, out, _ = run_main("--root", str(MINI_REPO), "--markdown")
        self.assertEqual(code, 2)
        self.assertIn("# Orison v2 completeness ledger", out)
        self.assertIn("## Recommended queue", out)

    def test_deterministic_output(self):
        _, first, _ = run_main("--root", str(MINI_REPO), "--json")
        _, second, _ = run_main("--root", str(MINI_REPO), "--json")
        self.assertEqual(first, second)

    def test_missing_floor_variant(self):
        with TempRepo() as root:
            def drop_f02(data):
                data["levels"] = [lv for lv in data["levels"]
                                  if lv["id"] != "F02"]
                data["spaces"] = [s for s in data["spaces"]
                                  if s["level"] != "F02"]
            edit_v2(root, drop_f02)
            code, payload, _ = run_payload(root)
            self.assertEqual(req(payload, "floor.F02")["status"],
                             "ABSENT")
            circ = req(payload, "circ.F02.public_core")
            self.assertIn("floor F02 absent from v2", circ["blocked_by"])

    def test_unit_missing_kitchen_minimum(self):
        with TempRepo() as root:
            def drop_kitchen(data):
                data["spaces"] = [s for s in data["spaces"]
                                  if s["id"] != "F02_A_KITCHEN"]
            edit_v2(root, drop_kitchen)
            code, payload, _ = run_payload(root, "--unit", "2A")
            record = req(payload, "unit.2A.cooking")
            self.assertEqual(record["status"], "ABSENT")
            self.assertIn("FULL_BUILDING_STRUCTURAL",
                          record["blocking_scopes"])
            self.assertEqual(code, 2)

    def test_evidence_present_but_no_acceptance(self):
        with TempRepo() as root:
            (root / "design" /
             "ORISON_V2_MINI_HUMAN_ACCEPTANCE_2026-08-28.json").unlink()
            code, payload, _ = run_payload(root)
            self.assertEqual(req(payload, "human.route_readability")
                             ["status"], "ABSENT")
            self.assertEqual(req(payload, "evidence.receipts")["status"],
                             "RUNTIME_PROVEN")

    def test_retirement_authorization_does_not_accept_route_readability(self):
        with TempRepo() as root:
            acceptance = root / "design/ORISON_V2_MINI_HUMAN_ACCEPTANCE_2026-08-28.json"
            acceptance.write_text(json.dumps({
                "schema_version": 1,
                "receipt_type": "orison_v2_v1_retirement_authorization",
                "verdict": "PASS",
                "scope": "V1 retirement authorization only.",
                "authorization": {"v1_retirement": True},
            }), encoding="utf-8")
            _, payload, _ = run_payload(root)
            self.assertEqual(req(payload, "retirement.authorization")["status"],
                             "HUMAN_ACCEPTED")
            self.assertEqual(req(payload, "human.route_readability")["status"],
                             "ABSENT")
            self.assertEqual(req(payload, "golden.eleven_beats")["status"],
                             "ABSENT")

    def test_changed_state_comparison(self):
        with TempRepo() as root:
            baseline = root / "baseline_v2.json"
            data = json.loads(
                (root / "game/data/orison_v2_blockout.json").read_text(
                    encoding="utf-8"))
            data["spaces"] = [s for s in data["spaces"]
                              if s["id"] != "F02_A_KITCHEN"]
            baseline.write_text(json.dumps(data), encoding="utf-8")
            code, payload, _ = run_payload(
                root, "--baseline", str(baseline))
            improved = [c["id"] for c in
                        payload["comparison"]["improved"]]
            self.assertIn("unit.2A.cooking", improved)
            self.assertEqual(payload["comparison"]["regressed"], [])


class OutputSafetyTests(unittest.TestCase):
    def test_refuses_game_art_design(self):
        with TempRepo() as root:
            for target in ("game/reports", "art/reports", "design"):
                code, _, err = run_main("--root", str(root), "--out",
                                        str(root / target))
                self.assertEqual(code, 3, target)
                self.assertIn("refusing", err)
                self.assertFalse(
                    (root / target /
                     "ORISON_V2_COMPLETENESS_LEDGER.json").exists())

    def test_safe_design_path_and_overwrite_refusal(self):
        with TempRepo() as root:
            safe = root / audit.SAFE_DESIGN_OUT
            code, _, _ = run_main("--root", str(root), "--out", str(safe))
            self.assertEqual(code, 2)  # writes reports; exit is audit state
            ledger = safe / "ORISON_V2_COMPLETENESS_LEDGER.json"
            self.assertTrue(ledger.is_file())
            before = ledger.read_bytes()
            code, _, err = run_main("--root", str(root), "--out",
                                    str(safe))
            self.assertEqual(code, 3)
            self.assertIn("refusing to overwrite", err)
            self.assertEqual(ledger.read_bytes(), before)
            code, _, _ = run_main("--root", str(root), "--out", str(safe),
                                  "--force")
            self.assertEqual(code, 2)

    def test_out_writes_json_and_markdown(self):
        with TempRepo() as root:
            out = root.parent / "reports"
            code, _, _ = run_main("--root", str(root), "--out", str(out))
            self.assertEqual(code, 2)
            self.assertTrue(
                (out / "ORISON_V2_COMPLETENESS_LEDGER.json").is_file())
            self.assertTrue(
                (out / "ORISON_V2_COMPLETENESS_LEDGER.md").is_file())
            leftovers = [p for p in out.iterdir()
                         if p.name.startswith(
                             "ORISON_V2_COMPLETENESS_LEDGER") and
                         p.suffix not in (".json", ".md")]
            self.assertEqual(leftovers, [])


class FailureModeTests(unittest.TestCase):
    def test_malformed_v2(self):
        with TempRepo() as root:
            (root / "game/data/orison_v2_blockout.json").write_text(
                "{ not json", encoding="utf-8")
            code, _, err = run_main("--root", str(root))
            self.assertEqual(code, 3)
            self.assertIn("malformed", err)

    def test_malformed_v2_shape(self):
        with TempRepo() as root:
            (root / "game/data/orison_v2_blockout.json").write_text(
                json.dumps({"schema_version": 1, "spaces": "nope"}),
                encoding="utf-8")
            code, _, err = run_main("--root", str(root))
            self.assertEqual(code, 3)

    def test_missing_root(self):
        code, _, err = run_main("--root", str(MINI_REPO / "nope"))
        self.assertEqual(code, 3)

    def test_bad_baseline(self):
        with TempRepo() as root:
            bogus = root / "bogus.json"
            bogus.write_text("{}", encoding="utf-8")
            code, _, err = run_main("--root", str(root), "--baseline",
                                    str(bogus))
            self.assertEqual(code, 3)
            self.assertIn("neither", err)

    def test_internal_failure_is_70(self):
        original = audit.run
        audit.run = lambda args: (_ for _ in ()).throw(
            RuntimeError("boom"))
        try:
            code, _, err = run_main("--root", str(MINI_REPO))
        finally:
            audit.run = original
        self.assertEqual(code, 70)
        self.assertIn("INTERNAL", err)


class ChronologyTests(unittest.TestCase):
    """Both sides of the evidence-precedence rule, on fixtures."""

    def ritual_status(self, root):
        _code, payload, _ = run_payload(root)
        return req(payload, "ritual.F01_NIGHT_REGISTER")

    def add_ritual_anchors(self, root):
        def mutate(data):
            data["anchors"] += [
                {"id": "F01_WATCHMAN_DETECTOR", "level": "F01",
                 "position": [-8.0, 1.1, -2.0], "kind": "interaction"},
                {"id": "F01_NIGHT_REGISTER", "level": "F01",
                 "position": [-7.5, 1.1, -2.0], "kind": "interaction"},
                {"id": "F01_SIGNAL_REGISTER", "level": "F01",
                 "position": [-7.0, 1.1, -2.0], "kind": "interaction"},
                {"id": "F01_TOUR_KEY_GUARD", "level": "F01",
                 "position": [-6.5, 1.1, -2.0], "kind": "interaction"},
            ]
        edit_v2(root, mutate)

    def write_absence_mention(self, root):
        # An M08D-class doc that backticks the id while it is a known
        # negative-evidence subject: a mention of absence.
        (root / "design" /
         # Checkpoint-shaped on purpose: this fixture is the vehicle for
         # the chronology rule below, so it has to be a document the
         # evidence allowlist actually admits.  Its epoch still comes
         # from the M08D marker.
         "ORISON_V2_MINI_M08D_PARITY_NOTE_CHECKPOINT_2026-08-28.md"
         ).write_text(
            "# Mini M08D parity note (synthetic fixture)\n\n"
            "Status: PARITY (fixture).\n\n"
            "`F01_NIGHT_REGISTER` and `B1_BOILER_01` are not present in "
            "the accepted v2 schema.\n", encoding="utf-8")

    def test_absence_mention_alone_grants_nothing(self):
        with TempRepo() as root:
            self.write_absence_mention(root)
            record = self.ritual_status(root)
            self.assertEqual(record["status"], "ABSENT")

    def test_absence_plus_later_spatial_grants_spatial_only(self):
        with TempRepo() as root:
            self.write_absence_mention(root)
            self.add_ritual_anchors(root)
            write_spatial_checkpoint(root)
            record = self.ritual_status(root)
            self.assertEqual(record["status"], "SPATIALLY_PROVEN")
            self.assertIn("FIRST_SLICE_TECHNICAL",
                          record["blocking_scopes"])

    def test_absence_plus_later_runtime_claims_grant_runtime(self):
        with TempRepo() as root:
            self.write_absence_mention(root)
            self.add_ritual_anchors(root)
            write_spatial_checkpoint(root)
            write_composition_proof(root)
            record = self.ritual_status(root)
            self.assertEqual(record["status"], "RUNTIME_PROVEN")
            self.assertIn("checkpoint:art/renders/orison_v2/mini_m08f_composition/runtime_authority_receipt.json",
                          record["provenance"])
            self.assertNotIn("FIRST_SLICE_TECHNICAL",
                             record["blocking_scopes"])

    def test_later_generic_backtick_mention_is_insufficient(self):
        with TempRepo() as root:
            self.add_ritual_anchors(root)
            (root / "design" /
             # Checkpoint-shaped on purpose: the rule under test is the
             # epoch CAP (a late generic mention reaches SPATIALLY_PROVEN
             # and no further), which needs a document that is admitted
             # as evidence in the first place.
             "ORISON_V2_MINI_M08F_SUMMARY_CHECKPOINT_2026-08-28.md"
             ).write_text(
                "# Mini M08F summary (synthetic fixture)\n\n"
                "Status: NOTES (fixture).\n\n"
                "This later document merely mentions "
                "`F01_NIGHT_REGISTER` with no composition table and no "
                "receipt.\n", encoding="utf-8")
            record = self.ritual_status(root)
            self.assertEqual(record["status"], "SPATIALLY_PROVEN")

    def test_composition_claims_need_a_passing_receipt(self):
        with TempRepo() as root:
            self.add_ritual_anchors(root)
            write_composition_proof(root)
            receipt = (root / "art/renders/orison_v2/"
                       "mini_m08f_composition/"
                       "runtime_authority_receipt.json")
            data = json.loads(receipt.read_text(encoding="utf-8"))
            data["contracts"]["save_reconstruction"]["status"] = "FAIL"
            receipt.write_text(json.dumps(data), encoding="utf-8")
            _c, payload, _ = run_payload(root)
            record = req(payload, "ritual.F01_NIGHT_REGISTER")
            self.assertNotEqual(record["status"], "RUNTIME_PROVEN")
            notes = {c["note"] for c in payload["evidence_conflicts"]}
            self.assertTrue(any("without a passing" in n for n in notes))

    def test_legacy_capture_only_receipt_cannot_clear_runtime_gate(self):
        """A successful screenshot set never executes the named contracts."""
        with TempRepo() as root:
            make_slice_complete(root)
            receipt = (root / "art/renders/orison_v2/"
                       "mini_m08f_composition/runtime_authority_receipt.json")
            receipt.write_text(json.dumps({
                "schema_version": 1, "production_runtime": True,
                "selector": "v2", "records": [
                    {"frame": "save_reconstruction_contract",
                     "save_phase": "closed", "capture": "PASS"},
                    {"frame": "premature_action_denied", "capture": "PASS"},
                    {"frame": "teardown_0_retained", "capture": "PASS"},
                ]}), encoding="utf-8")
            result = subprocess.run(
                [sys.executable, str(TOOLS_DIR / "audit_orison_v2_completeness.py"),
                 "--root", str(root), "--json", "--blockers-for", "first-slice"],
                text=True, capture_output=True, check=False)
            self.assertEqual(result.returncode, 2, result.stdout)
            payload = json.loads(result.stdout)
            self.assertIn("ritual.F01_NIGHT_REGISTER",
                          payload["blockers_by_scope"]["FIRST_SLICE_TECHNICAL"])
            self.assertNotIn("FIRST SLICE READY", payload.get("banner", ""))
            _, text_output, _ = run_main("--root", str(root), "--blockers-for", "first-slice")
            self.assertIn("runtime receipts rejected", text_output)
            self.assertIn("capture-only receipts", text_output)
            write_composition_proof(root)
            corrected = subprocess.run(result.args, text=True, capture_output=True, check=False)
            self.assertEqual(corrected.returncode, 0, corrected.stderr)
            self.assertEqual(json.loads(corrected.stdout)["blockers_by_scope"]["FIRST_SLICE_TECHNICAL"], [])

    def test_runtime_receipt_rejects_unexecuted_stale_and_retained_contracts(self):
        mutations = {
            "unexecuted_save": lambda data: data["contracts"]["save_reconstruction"].update(executed=False),
            "missing_denial": lambda data: data["contracts"].pop("premature_action_denial"),
            "nonzero_exit": lambda data: data["execution"].update(exit_code=2),
            "boolean_exit": lambda data: data["execution"].update(exit_code=False),
            "incomplete": lambda data: data["execution"].update(completed=False),
            "timeout": lambda data: data["execution"].update(timed_out=True),
            "stale_source": lambda data: data["source"].update(test_sha256="0" * 64),
            "external_source": lambda data: data["source"].update(test_path="../outside.gd"),
            "unscoped_identity": lambda data: data["contracts"]["production_composition"]["identities"].remove("F01_NIGHT_REGISTER"),
            "unmeasured_teardown": lambda data: data["contracts"]["teardown"].pop("retained_nodes"),
            "retained_resource": lambda data: data["contracts"]["teardown"].update(retained_resources=1),
            "retained_playback": lambda data: data["contracts"]["teardown"].update(retained_playbacks=1),
        }
        for name, mutate in mutations.items():
            with self.subTest(name=name), TempRepo() as root:
                make_slice_complete(root)
                receipt = root / "art/renders/orison_v2/mini_m08f_composition/runtime_authority_receipt.json"
                good = receipt.read_text(encoding="utf-8")
                data = json.loads(good)
                mutate(data)
                receipt.write_text(json.dumps(data), encoding="utf-8")
                code, payload, _ = run_payload(root, "--blockers-for", "first-slice")
                self.assertEqual(code, 2)
                self.assertIn("ritual.F01_NIGHT_REGISTER", payload["blockers_by_scope"]["FIRST_SLICE_TECHNICAL"])
                receipt.write_text(good, encoding="utf-8")
                code, payload, _ = run_payload(root, "--blockers-for", "first-slice")
                self.assertEqual(code, 0)
                self.assertEqual(payload["blockers_by_scope"]["FIRST_SLICE_TECHNICAL"], [])

    def test_rejected_composition_preserves_the_exact_m08d_census(self):
        with TempRepo() as root:
            make_slice_complete(root)
            receipt = root / "art/renders/orison_v2/mini_m08f_composition/runtime_authority_receipt.json"
            before = audit.Evidence(audit.Inputs(root, audit.build_parser().parse_args([])),
                                   audit.V2Model(json.loads((root / audit.DEFAULT_V2).read_text())))
            receipt.write_text(json.dumps({"schema_version": 1}), encoding="utf-8")
            after = audit.Evidence(audit.Inputs(root, audit.build_parser().parse_args([])),
                                  audit.V2Model(json.loads((root / audit.DEFAULT_V2).read_text())))
            census = lambda evidence: {token: [row for row in rows if row["channel"] == "census"]
                                       for token, rows in evidence.by_token.items()
                                       if any(row["channel"] == "census" for row in rows)}
            self.assertTrue(census(before))
            self.assertEqual(census(before), census(after))
            self.assertTrue(set(census(after)) <= set(audit.M08D_PROVEN_PARITY_IDS))

    def test_runtime_receipt_binds_declared_scene(self):
        with TempRepo() as root:
            make_slice_complete(root)
            receipt = root / "art/renders/orison_v2/mini_m08f_composition/runtime_authority_receipt.json"
            data = json.loads(receipt.read_text(encoding="utf-8"))
            scene = root / "game/tests/runtime_fixture.tscn"
            scene.write_text('[gd_scene format=3]\n[node name="Fixture" type="Node"]\n', encoding="utf-8")
            data["source"].update(test_scene_path=scene.relative_to(root).as_posix(),
                                  test_scene_sha256=audit.sha256_file(scene))
            self.assertEqual(audit.runtime_receipt_errors(data, root), [])
            original = scene.read_bytes()
            scene.write_bytes(original + b"\n# Scene composition changed.\n")
            self.assertIn("test-scene SHA-256 is stale", audit.runtime_receipt_errors(data, root))
            scene.write_bytes(original)
            for bad in ["../outside.tscn", "game/tests/missing.tscn", "game/data/maintenance_jobs.json"]:
                with self.subTest(path=bad):
                    changed = json.loads(json.dumps(data))
                    changed["source"]["test_scene_path"] = bad
                    self.assertIn("actual root-relative game/tests scene and SHA-256 required",
                                  audit.runtime_receipt_errors(changed, root))
            data["source"].pop("test_scene_sha256")
            self.assertIn("actual root-relative game/tests scene and SHA-256 required",
                          audit.runtime_receipt_errors(data, root))

    def test_runtime_receipt_rejects_changed_production_with_unchanged_test(self):
        with TempRepo() as root:
            make_slice_complete(root)
            test_source = root / "game/tests/mini_runtime_contract_test.gd"
            test_digest = audit.sha256_file(test_source)
            production = root / "game/scripts/building/building_root_selector.gd"
            original = production.read_bytes()
            production.write_bytes(original + b"\n# Runtime implementation changed.\n")
            self.assertEqual(audit.sha256_file(test_source), test_digest)
            code, payload, _ = run_payload(root, "--blockers-for", "first-slice")
            self.assertEqual(code, 2)
            self.assertIn("ritual.F01_NIGHT_REGISTER", payload["blockers_by_scope"]["FIRST_SLICE_TECHNICAL"])
            production.write_bytes(original)
            self.assertEqual(run_payload(root, "--blockers-for", "first-slice")[0], 0)

    def test_runtime_receipt_rejects_arbitrary_file_as_test_source(self):
        with TempRepo() as root:
            make_slice_complete(root)
            receipt = root / "art/renders/orison_v2/mini_m08f_composition/runtime_authority_receipt.json"
            original = receipt.read_text(encoding="utf-8")
            data = json.loads(original)
            arbitrary = root / "game/data/maintenance_jobs.json"
            data["source"].update(test_path=arbitrary.relative_to(root).as_posix(),
                                  test_sha256=audit.sha256_file(arbitrary))
            receipt.write_text(json.dumps(data), encoding="utf-8")
            self.assertEqual(run_payload(root, "--blockers-for", "first-slice")[0], 2)
            receipt.write_text(original, encoding="utf-8")
            self.assertEqual(run_payload(root, "--blockers-for", "first-slice")[0], 0)

    def test_runtime_input_digest_covers_text_inputs_with_stable_order(self):
        paths = ["game/scripts/nested/runtime.gd", "game/scenes/nested/root.tscn",
                 "game/scenes/nested/material.tres", "game/data/nested/events.json",
                 "game/project.godot"]
        with tempfile.TemporaryDirectory() as temporary:
            left, right = Path(temporary) / "left", Path(temporary) / "right"
            for directory, order in ((left, paths), (right, list(reversed(paths)))):
                for relative in order:
                    path = directory / relative
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_text("fixture text for " + relative, encoding="utf-8")
            baseline = audit.runtime_inputs_sha256(left)
            self.assertEqual(baseline, audit.runtime_inputs_sha256(right))
            for relative in paths:
                with self.subTest(input=relative):
                    path = right / relative
                    original = path.read_bytes()
                    path.write_bytes(original + b"\nchanged")
                    self.assertNotEqual(baseline, audit.runtime_inputs_sha256(right))
                    path.unlink()
                    self.assertNotEqual(baseline, audit.runtime_inputs_sha256(right))
                    path.write_bytes(original)
                    self.assertEqual(baseline, audit.runtime_inputs_sha256(right))
            additional = right / "game/scripts/added.gd"
            additional.write_text("new runtime input", encoding="utf-8")
            self.assertNotEqual(baseline, audit.runtime_inputs_sha256(right))
            additional.rename(right / "game/scripts/added.txt")
            self.assertEqual(baseline, audit.runtime_inputs_sha256(right))
            for excluded in ("game/tests/shot.gd", "game/assets/texture.png", "art/renders/capture.png"):
                path = right / excluded
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(b"separately bound evidence")
            self.assertEqual(baseline, audit.runtime_inputs_sha256(right))

    def test_test_or_scene_mentions_are_never_evidence(self):
        with TempRepo() as root:
            self.add_ritual_anchors(root)
            tests_dir = root / "game/tests"
            tests_dir.mkdir(parents=True, exist_ok=True)
            (tests_dir / "mini_ritual_test.gd").write_text(
                'extends Node\nvar x := "F01_NIGHT_REGISTER"\n',
                encoding="utf-8")
            scenes_dir = root / "game/scenes/building"
            scenes_dir.mkdir(parents=True, exist_ok=True)
            (scenes_dir / "review.tscn").write_text(
                '[node name="F01_NIGHT_REGISTER" type="Node3D"]\n',
                encoding="utf-8")
            record = self.ritual_status(root)
            self.assertEqual(record["status"], "PROGRAMMED")

    def test_same_epoch_contradiction_is_reported_not_resolved(self):
        with TempRepo() as root:
            self.add_ritual_anchors(root)
            self.write_absence_mention(root)
            _c, payload, _ = run_payload(root)
            conflicts = [c for c in payload["evidence_conflicts"]
                         if c["token"] == "F01_NIGHT_REGISTER"]
            self.assertTrue(conflicts)
            self.assertIn("MINI_M08D_PARITY_NOTE",
                          conflicts[0]["source"])

    def test_acceptance_grant_needs_existing_geometry(self):
        with TempRepo() as root:
            # Acceptance alone, with no B1 level built, conjures nothing.
            write_spatial_acceptance(root)
            _c, payload, _ = run_payload(root)
            self.assertEqual(req(payload, "floor.B1")["status"],
                             "ABSENT")


class LiveRepoSmokeTests(unittest.TestCase):
    """Read-only assertions against the real repository."""

    @classmethod
    def setUpClass(cls):
        # Keep capture-only regression tests isolated from the new executed
        # first-slice and played-room checkpoints. Copy documents read-only;
        # never edit the repo. Current spatial admission is tested separately.
        cls.historical_design = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.historical_design.cleanup)
        historical = Path(cls.historical_design.name)
        for source in (REPO_ROOT / "design").glob("*"):
            if not source.is_file() or "SPATIAL_ACCESS_CHECKPOINT" in source.name:
                continue
            if source.name.startswith("ORISON_V2_FIRST_SLICE_RUNTIME_COMPOSITION_CHECKPOINT_"):
                continue
            shutil.copy2(source, historical / source.name)
        cls.code, cls.payload, _ = run_payload(REPO_ROOT, "--design-dir", str(historical))
        cls.current_code, cls.current_payload, _ = run_payload(REPO_ROOT)

    def test_live_first_slice_current_checkpoint_has_executed_contracts(self):
        code, current = self.current_code, self.current_payload
        self.assertEqual(code, 2)  # broader building remains incomplete
        self.assertEqual(current["blockers_by_scope"]["FIRST_SLICE_TECHNICAL"], [])
        for rid in ("ritual.F01_WATCHMAN_DETECTOR", "ritual.F01_NIGHT_REGISTER",
                    "ritual.F01_SIGNAL_REGISTER", "ritual.F01_TOUR_KEY_GUARD",
                    "contract.B1_BOILER_01", "contract.F02_B_RADIATOR_01",
                    "job.lena_radiator_round_2b"):
            self.assertEqual(req(current, rid)["status"], "RUNTIME_PROVEN", rid)
        expected_digest = audit.runtime_inputs_sha256(REPO_ROOT)
        expected_test = "game/tests/orison_v2_first_slice_contract_test.gd"
        receipts_dir = REPO_ROOT / audit.RECEIPT_GLOB
        current_contracts = []
        for path in sorted(receipts_dir.glob("*/runtime_authority_receipt.json")):
            receipt = json.loads(path.read_text(encoding="utf-8"))
            source = receipt.get("source", {})
            if source.get("test_path") == expected_test and source.get("runtime_inputs_sha256") == expected_digest:
                current_contracts.append(receipt)
        self.assertTrue(current_contracts, "Current first-slice runtime receipt is missing")
        for receipt in current_contracts:
            self.assertIn("physical_service_round", receipt["contracts"])
            self.assertEqual(audit.runtime_receipt_errors(receipt, REPO_ROOT), [])

    def test_played_cohorts_do_not_leak_into_capture_only_history(self):
        # These rooms' played proof lapsed when their cohort suites were
        # retired (tests_never_run_20261109). Lily accepted PROGRAMMED
        # (spatial_proof_after_retirement_20261130); the ledger says why, and
        # history still never leaks a played proof.
        for unit in ("3A", "3B", "4A", "5A", "5B", "5C", "6A", "6B", "6C"):
            rid = "unit." + unit
            self.assertEqual(req(self.payload, rid)["status"], "PROGRAMMED", rid)
            current = req(self.current_payload, rid)
            self.assertEqual(current["status"], "PROGRAMMED", rid)
            self.assertEqual(current["required_proof"], "SPATIALLY_PROVEN", rid)
            self.assertIn("spatial_proof_after_retirement_20261130", current["notes"], rid)

    M08D_TEN = {
        "ritual.F01_WATCHMAN_DETECTOR", "ritual.F01_NIGHT_REGISTER",
        "ritual.F01_SIGNAL_REGISTER", "ritual.F01_TOUR_KEY_GUARD",
        "floor.B1", "unit.2B", "b1.boiler_room",
        "contract.B1_BOILER_01", "contract.F02_B_RADIATOR_01",
        "job.lena_radiator_round_2b"}

    def test_live_first_slice_requires_executed_m08f_contracts(self):
        # M08E spatial proof remains valid. The historical M08F capture
        # receipt does not execute the runtime contracts it captions.
        first_slice = set(
            self.payload["blockers_by_scope"]["FIRST_SLICE_TECHNICAL"])
        self.assertEqual(first_slice, {
            "ritual.F01_WATCHMAN_DETECTOR", "ritual.F01_NIGHT_REGISTER",
            "ritual.F01_SIGNAL_REGISTER", "ritual.F01_TOUR_KEY_GUARD",
            "contract.B1_BOILER_01", "contract.F02_B_RADIATOR_01",
            "job.lena_radiator_round_2b"})
        self.assertEqual(self.code, 2)  # the building is still blocked

    def test_live_2b_entry_is_no_longer_a_false_absence(self):
        """The vestibule is built, traversed and owner-accepted.

        Under phrase containment its real purpose - "2B privacy, coat
        storage and distribution" - failed the entry test over a comma
        and the ledger claimed the unit had no entry at all.  It is a
        genuine PROGRAMMED space; it still blocks FULL_BUILDING_STRUCTURAL
        only because no admitted checkpoint backticks F02_B_VESTIBULE
        yet, which is an evidence gap, not a missing room.
        """
        record = req(self.payload, "unit.2B.entry")
        self.assertIsNotNone(record)
        self.assertNotEqual(record["status"], "ABSENT")
        self.assertEqual(record["notes"], "")
        self.assertIn("F02_B_VESTIBULE", " ".join(record["provenance"]))

    def test_live_first_slice_does_not_claim_ready_from_captures(self):
        code, out, _ = run_main("--root", str(REPO_ROOT),
                                "--design-dir", self.historical_design.name,
                                "--blockers-for", "first-slice")
        self.assertEqual(code, 2)
        self.assertNotIn(
            "FIRST SLICE READY - PRODUCTION CUTOVER NOT IMPLIED.", out)

    def test_live_legacy_m08f_receipt_grants_no_runtime_proof(self):
        # A composition table and successful captures retain spatial
        # evidence; runtime claims require executed contracts.
        for rid in ("ritual.F01_NIGHT_REGISTER",
                    "ritual.F01_WATCHMAN_DETECTOR",
                    "contract.B1_BOILER_01",
                    "contract.F02_B_RADIATOR_01"):
            record = req(self.payload, rid)
            self.assertEqual(record["status"], "SPATIALLY_PROVEN", rid)
            self.assertTrue(
                any("M08F_RUNTIME_COMPOSITION" in p
                    for p in record["provenance"]), record["provenance"])
        conflict_tokens = {c["token"]
                           for c in self.payload["evidence_conflicts"]}
        self.assertIn("F01_NIGHT_REGISTER", conflict_tokens)
        rejected = self.payload["evidence_intake"]["rejected_runtime_receipts"]
        self.assertTrue(any("m08f_runtime_composition_01" in row["file"] and
                            any("capture-only" in reason for reason in row["reasons"])
                            for row in rejected))

    def test_live_acceptance_grants_spatial_only(self):
        for rid in ("floor.B1", "unit.2B", "b1.boiler_room"):
            record = req(self.payload, rid)
            self.assertEqual(record["status"], "SPATIALLY_PROVEN", rid)
            self.assertTrue(
                any("M08E_A_HUMAN_ACCEPTANCE" in p
                    for p in record["provenance"]), rid)

    def test_live_production_blockers_are_whole_building(self):
        production = set(
            self.payload["blockers_by_scope"]["PRODUCTION_CUTOVER"])
        first_slice = set(
            self.payload["blockers_by_scope"]["FIRST_SLICE_TECHNICAL"])
        self.assertTrue(first_slice <= production)
        self.assertGreater(len(production), 80)
        for gap in ("floor.F05", "floor.F06", "unit.3B",
                    "acoustic.v2_rederivation",
                    "human.whole_building_navigation"):
            self.assertIn(gap, production, gap)

    def test_live_redundancy_fallback_blocks_only_retirement(self):
        record = req(self.payload, "save.bedside_return")
        self.assertEqual(record["blocking_scopes"], ["V1_RETIREMENT"])

    def test_live_first_slice_is_proven_not_complete(self):
        # Unit status is worst-of across its spaces: support halls not
        # individually named by a checkpoint keep 2A at PROGRAMMED even
        # though the census as a whole passed - deliberately honest.
        record = req(self.payload, "unit.2A")
        self.assertGreaterEqual(audit.RANK[record["status"]],
                                audit.RANK["PROGRAMMED"])
        # Authored upper-floor geometry is now present, but neither
        # an ID nor its source geometry supplies runtime/cutover proof.
        for rid in ("floor.F05", "floor.F06"):
            floors = req(self.payload, rid)
            self.assertEqual(floors["status"], "PROGRAMMED")
            self.assertIn(rid, self.payload["blockers_by_scope"]["PRODUCTION_CUTOVER"])
        # The current played circuit supplies spatial roof access proof only.
        for rid in ("floor.ROOF", "roof.roof_bulkhead", "roof.tank_machinery"):
            self.assertEqual(req(self.payload, rid)["status"], "SPATIALLY_PROVEN")
            self.assertNotIn(rid, self.payload["blockers_by_scope"]["PRODUCTION_CUTOVER"])
        self.assertTrue(any("ROOF_ACCESS_CHECKPOINT_2026-10-12" in p
                            for p in req(self.payload, "roof.roof_bulkhead")["provenance"]))
        # Source purposes now identify the existing tank and guarded drive.
        # Spatial proof still must not become full runtime authority proof.
        self.assertLess(audit.RANK[req(self.payload, "roof.tank_machinery")["status"]],
                        audit.RANK["RUNTIME_PROVEN"])

    def test_live_route_acceptance_is_scoped(self):
        record = req(self.payload, "human.route_readability")
        self.assertEqual(record["status"], "HUMAN_ACCEPTED")
        whole = req(self.payload, "human.whole_building_navigation")
        self.assertEqual(whole["status"], "ABSENT")

    def test_live_queue_requires_runtime_composition_before_m10(self):
        ids = [item["id"] for item in self.payload["queue"]]
        self.assertIn("M08F-runtime-composition-of-m08e", ids)
        self.assertLess(ids.index("M08F-runtime-composition-of-m08e"),
                        ids.index("M10-golden-shift-v2"))
        m09 = ids.index("M09-production-cutover-proposal")
        self.assertGreater(m09, ids.index("M11-structural-floors"))
        self.assertGreater(m09, ids.index(
            "M16-whole-building-performance-navigation"))
        self.assertEqual(ids[-1], "M18-v1-retirement")
        plan = {item["id"]: item for item in self.payload["queue"]}
        self.assertEqual(plan["M17-v1-fallback-window"]["outstanding"], [])
        self.assertIn("V2 campaign", plan["M10-golden-shift-v2"]["scope"])
        self.assertIn("production qualification", plan["M09-production-cutover-proposal"]["scope"])
        selector = req(self.payload, "selector.reversible_two_root")
        self.assertIn("V2 is the only selectable root", selector["notes"])

    def test_live_v1_coverage_is_honest(self):
        coverage = self.payload["v1_room_coverage"]
        # Prove the complete inventory partition instead of requiring
        # an arbitrary minimum number of missing rooms as V2 grows.
        source = json.loads((REPO_ROOT / "game/data/building_layout.json").read_text(encoding="utf-8"))
        expected = {str(r["id"]) for floor in source["floors"] for r in floor.get("rooms", [])
                    if r.get("id") and not audit.PSEUDO_ROOM_RE.search(str(r["id"]))}
        groups = [set(coverage["matched"]), set(coverage["unrepresented"]),
                  {r["v1"] for r in coverage["aliased"]},
                  {r["v1"] for r in coverage["subdivided"]}]
        self.assertEqual(set().union(*groups), expected)
        self.assertEqual(sum(map(len, groups)), len(expected))
        self.assertIn("B1_BOILER", coverage["unrepresented"])
        self.assertNotIn("F05_A_MAIN", coverage["unrepresented"])
        self.assertNotIn("F06_B_MAIN", coverage["unrepresented"])

    def test_live_region_axis_names_every_ruled_exterior_region(self):
        ids = {row["id"] for row in self.payload["requirements"]}
        self.assertTrue({f"region.{name}" for name, _label in audit.REGION_PROGRAM} <= ids)
        code, output, _ = run_main("--root", str(REPO_ROOT), "--json",
                                   "--region", "street")
        self.assertIn(code, (0, 1, 2))
        rows = json.loads(output)["requirements"]
        self.assertTrue(rows)
        self.assertTrue(all(row["id"] == "region.street" for row in rows))


class EvidenceIntakeTests(unittest.TestCase):
    """Prose must not be able to satisfy the requirements it describes.

    The subject is `circ.F01.public_core`, which the mini repo leaves at
    PROGRAMMED: its space exists in the v2 layout but no fixture
    checkpoint backticks it.  Each test below writes ONE document that
    backticks it and differs only in what the filename claims the
    document is.
    """

    SUBJECT = "circ.F01.public_core"
    BODY = ("# Synthetic document\n\nThis prose mentions `F01_PUBLIC_CORE` "
            "while proving nothing about it.\n")

    def _write(self, root, name):
        (root / "design" / name).write_text(self.BODY, encoding="utf-8")

    def test_report_shaped_document_cannot_promote(self):
        with TempRepo() as root:
            self._write(root, "ORISON_V2_MINI_RUNWAY_REPORT_2026-08-28.md")
            code, payload, _ = run_payload(root)
            self.assertEqual(code, 2)
            self.assertEqual(req(payload, self.SUBJECT)["status"],
                             "PROGRAMMED")

    def test_checkpoint_shaped_document_still_promotes(self):
        with TempRepo() as root:
            self._write(root, "ORISON_V2_MINI_CORE_CHECKPOINT_2026-08-28.md")
            code, payload, _ = run_payload(root)
            self.assertEqual(code, 2)
            self.assertEqual(req(payload, self.SUBJECT)["status"],
                             "SPATIALLY_PROVEN")

    def test_inert_header_refuses_a_marker_named_document(self):
        """A checkpoint-named file that calls itself INERT is refused, and
        the refusal says why; the same bytes without the header promote."""
        name = "ORISON_V2_MINI_CORE_CHECKPOINT_2026-08-28.md"
        with TempRepo() as root:
            (root / "design" / name).write_text(
                "# Note" + NL + NL + "Evidence class: **INERT - PROMOTES NOTHING**" + NL + NL
                + self.BODY, encoding="utf-8")
            _, payload, _ = run_payload(root)
            self.assertEqual(req(payload, self.SUBJECT)["status"], "PROGRAMMED")
            refused = {e["file"]: e["reason"]
                       for e in payload["evidence_intake"]["not_evidence"]}
            self.assertIn("INERT", refused["design/" + name])

    def test_non_inert_header_does_not_refuse(self):
        name = "ORISON_V2_MINI_CORE_CHECKPOINT_2026-08-28.md"
        with TempRepo() as root:
            (root / "design" / name).write_text(
                "# Note" + NL + NL + "Evidence class: **TECHNICAL CHECKPOINT**" + NL + NL
                + self.BODY, encoding="utf-8")
            _, payload, _ = run_payload(root)
            self.assertEqual(req(payload, self.SUBJECT)["status"], "SPATIALLY_PROVEN")

    def test_same_bytes_promote_or_not_by_document_class_alone(self):
        """The two cases above differ only in the filename."""
        with TempRepo() as root:
            self._write(root, "ORISON_V2_MINI_HANDOFF_2026-08-28.md")
            _, refused, _ = run_payload(root)
        with TempRepo() as root:
            self._write(root, "ORISON_V2_MINI_CORE_CHECKPOINT_2026-08-28.md")
            _, admitted, _ = run_payload(root)
        self.assertNotEqual(req(refused, self.SUBJECT)["status"],
                            req(admitted, self.SUBJECT)["status"])

    def test_refusal_is_listed_never_silent(self):
        with TempRepo() as root:
            self._write(root, "ORISON_V2_MINI_CONSUMER_CENSUS_2026-08-28.md")
            code, payload, _ = run_payload(root)
            refused = {e["file"]: e["reason"]
                       for e in payload["evidence_intake"]["not_evidence"]}
            key = "design/ORISON_V2_MINI_CONSUMER_CENSUS_2026-08-28.md"
            self.assertIn(key, refused)
            self.assertIn("census", refused[key])
            admitted = [e["file"]
                        for e in payload["evidence_intake"]["admitted"]]
            self.assertNotIn(key, admitted)
            for entry in payload["evidence_intake"]["admitted"]:
                self.assertIn("marker", entry)

    def test_verbose_prints_the_intake_decision(self):
        with TempRepo() as root:
            self._write(root, "ORISON_V2_MINI_READINESS_AUDIT_2026-08-28.md")
            code, out, _ = run_main("--root", str(root), "--verbose")
            self.assertIn("not evidence", out)
            self.assertIn("ORISON_V2_MINI_READINESS_AUDIT_2026-08-28.md",
                          out)
            self.assertIn("evidence admitted", out)
            self.assertIn("ORISON_V2_MINI_GRAYBOX_CHECKPOINT_2026-08-28.md",
                          out)

    def test_refused_document_is_not_an_input_of_record(self):
        """A document that cannot influence a conclusion is not hashed
        into provenance as though it had."""
        with TempRepo() as root:
            self._write(root, "ORISON_V2_MINI_RUNWAY_REPORT_2026-08-28.md")
            _, payload, _ = run_payload(root)
            self.assertNotIn(
                "design/ORISON_V2_MINI_RUNWAY_REPORT_2026-08-28.md",
                payload["provenance"])
            self.assertIn(
                "design/ORISON_V2_MINI_GRAYBOX_CHECKPOINT_2026-08-28.md",
                payload["provenance"])

    def test_intake_is_deterministic(self):
        with TempRepo() as root:
            self._write(root, "ORISON_V2_MINI_RUNWAY_REPORT_2026-08-28.md")
            first = run_main("--root", str(root), "--verbose")[1]
            second = run_main("--root", str(root), "--verbose")[1]
            self.assertEqual(first, second)
            _, p1, _ = run_payload(root)
            _, p2, _ = run_payload(root)
            self.assertEqual(json.dumps(p1["evidence_intake"]),
                             json.dumps(p2["evidence_intake"]))

    def test_marker_helpers(self):
        self.assertEqual(audit.evidence_marker(
            "ORISON_V2_F01_GRAYBOX_CHECKPOINT_2026-08-28.md"), "CHECKPOINT")
        self.assertEqual(audit.evidence_marker(
            "ORISON_V2_M08E_A_HUMAN_ACCEPTANCE_RECEIPT_2026-08-28.md"),
            "ACCEPTANCE")
        self.assertIsNone(audit.evidence_marker(
            "ORISON_V2_SEPT3_REBUILD_HANDOFF_2026-08-28.md"))
        self.assertIsNone(audit.evidence_marker(
            "ORISON_V2_COMPOSITION_CENSUS_2026-08-28.md"))
        self.assertIn("work order", audit.non_evidence_reason(
            "ORISON_V2_SEPT3_REBUILD_HANDOFF_2026-08-28.md"))


class EvidenceImpactTests(unittest.TestCase):
    """--evidence-impact answers the question by hand-diffing before."""

    SUBJECT = "circ.F01.public_core"
    BODY = ("# Synthetic document\n\nMentions `F01_PUBLIC_CORE`.\n")

    def test_candidate_report_is_inert_and_exits_zero(self):
        with TempRepo() as root:
            candidate = root / "ORISON_V2_MINI_RUNWAY_REPORT_2026-08-28.md"
            candidate.write_text(self.BODY, encoding="utf-8")
            code, out, _ = run_main("--root", str(root),
                                    "--evidence-impact", str(candidate))
            self.assertEqual(code, 0)
            self.assertIn("NOT evidence", out)
            self.assertIn("changes no requirement status", out)

    def test_candidate_checkpoint_reports_what_it_would_promote(self):
        with TempRepo() as root:
            candidate = root / "ORISON_V2_MINI_CORE_CHECKPOINT_2026-08-28.md"
            candidate.write_text(self.BODY, encoding="utf-8")
            code, out, _ = run_main("--root", str(root),
                                    "--evidence-impact", str(candidate))
            self.assertEqual(code, 1)
            self.assertIn("admitted as evidence", out)
            self.assertIn(self.SUBJECT, out)
            self.assertIn("SPATIALLY_PROVEN", out)

    def test_impact_works_on_a_document_already_in_the_design_dir(self):
        with TempRepo() as root:
            doc = root / "design" / \
                "ORISON_V2_MINI_CORE_CHECKPOINT_2026-08-28.md"
            doc.write_text(self.BODY, encoding="utf-8")
            code, payload, _ = run_main("--root", str(root), "--json",
                                        "--evidence-impact", str(doc))
            data = json.loads(payload)
            self.assertEqual(code, 1)
            self.assertTrue(data["admitted_as_evidence"])
            ids = [c["id"] for c in data["requirements_changed"]]
            self.assertIn(self.SUBJECT, ids)

    def test_impact_leaves_the_design_directory_as_it_found_it(self):
        with TempRepo() as root:
            before = sorted(p.name for p in (root / "design").iterdir())
            candidate = root / "ORISON_V2_MINI_CORE_CHECKPOINT_2026-08-28.md"
            candidate.write_text(self.BODY, encoding="utf-8")
            run_main("--root", str(root), "--evidence-impact",
                     str(candidate))
            after = sorted(p.name for p in (root / "design").iterdir())
            self.assertEqual(before, after)

    def test_evidence_impact_refuses_runtime_edits_between_ledgers(self):
        with TempRepo() as root:
            make_slice_complete(root)
            candidate = root / "ORISON_V2_MINI_CORE_CHECKPOINT_2026-08-28.md"
            candidate.write_text(self.BODY, encoding="utf-8")
            runtime_input = root / "game/data/acoustic_graph.json"
            original_ledger = audit.Ledger
            changed = False

            def ledger_then_edit(inputs):
                nonlocal changed
                result = original_ledger(inputs)
                if not changed:
                    # Leave the JSON valid while changing its source digest.
                    runtime_input.write_bytes(runtime_input.read_bytes() + NL.encode())
                    changed = True
                return result

            with patch.object(audit, "Ledger", side_effect=ledger_then_edit):
                code, out, err = run_main("--root", str(root), "--json",
                                          "--evidence-impact", str(candidate))
            self.assertTrue(changed)
            self.assertEqual(code, 3)
            self.assertEqual(out, "")
            self.assertIn("runtime inputs changed during completeness audit", err)
            self.assertFalse((root / "design" / candidate.name).exists())

    def test_orphan_anchor_is_named_not_just_counted(self):
        """DEV-REHEARSE-1: an unnamed finding is an unactionable one.

        ANCHOR_ONLY and stale-checkpoint findings were counted in the
        summary and carried in --json, but never named in the default or
        markdown output, so the gate said `anchor_only_findings: 1` and
        gave no way to learn which anchor.
        """
        with TempRepo() as root:
            edit_v2(root, lambda d: d["anchors"].append(
                {"id": "F01_ORPHAN_BENCH_01", "level": "F01",
                 "position": [400.0, 0.9, 400.0], "kind": "interaction"}))
            _, out, _ = run_main("--root", str(root))
            self.assertIn("anchors with no containing programmed space",
                          out)
            self.assertIn("F01_ORPHAN_BENCH_01", out)
            _, md, _ = run_main("--root", str(root), "--markdown")
            self.assertIn("## Findings", md)
            self.assertIn("F01_ORPHAN_BENCH_01", md)

    def test_stale_checkpoint_identifier_is_named(self):
        with TempRepo() as root:
            (root / "design" /
             "ORISON_V2_MINI_STALE_CHECKPOINT_2026-08-28.md").write_text(
                "# Mini stale checkpoint\n\nBuilt `F06_GHOST_ROOM`.\n",
                encoding="utf-8")
            _, out, _ = run_main("--root", str(root))
            self.assertIn("stale checkpoint identifiers", out)
            self.assertIn("F06_GHOST_ROOM", out)

    def test_a_clean_layout_prints_no_findings_section(self):
        with TempRepo() as root:
            _, md, _ = run_main("--root", str(root), "--markdown")
            payload_code, payload, _ = run_payload(root)
            if not payload["anchor_only"] and \
                    not payload["stale_checkpoint_ids"]:
                self.assertNotIn("## Findings", md)

    def test_heuristic_mapping_does_not_cap_the_status(self):
        """The `heuristic` flag qualifies the unit->space MAPPING.

        The docstring and the guide used to claim a heuristic conclusion
        could never pass PROGRAMMED; the code has no such cap and the
        shipped ledger relies on that (unit.2B reaches SPATIALLY_PROVEN
        on a grammar-derived mapping).  Pin the real rule so the prose
        cannot drift back.
        """
        with TempRepo() as root:
            make_slice_complete(root)
            _, payload, _ = run_payload(root)
            record = req(payload, "unit.2B")
            self.assertIsNotNone(record)
            self.assertTrue(record["heuristic"])
            self.assertGreaterEqual(
                audit.RANK[record["status"]],
                audit.RANK["SPATIALLY_PROVEN"],
                "a heuristic unit mapping still climbs on real evidence")

    def test_impact_refuses_a_missing_file(self):
        with TempRepo() as root:
            code, _, err = run_main("--root", str(root),
                                    "--evidence-impact",
                                    str(root / "nope.md"))
            self.assertEqual(code, 3)
            self.assertIn("not a file", err)


if __name__ == "__main__":
    unittest.main(verbosity=2)
