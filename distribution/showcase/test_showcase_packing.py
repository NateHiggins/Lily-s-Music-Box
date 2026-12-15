"""Regression checks for assets that were present in QA alone."""
import hashlib
import io
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from distribution.showcase import build


class PayloadTest(unittest.TestCase):
    def test_private_table_is_opt_in(self):
        keys = [b"application/config/version", b"application/config/name",
                b"application/config/custom_user_dir_name", b"application/run/main_scene"]
        original = b"ECFG" + build.UINT32.pack(len(keys)) + b"".join(
            build.field(key) + build.field(b"old") for key in keys)
        for v4, folder, entry in [(False, b"OrisonRoofToHarukiya", b"showcase/main.tscn"),
                                  (True, b"OrisonV4Private", b"showcase/v4.tscn")]:
            settings = build.project_settings(original, v4=v4)
            self.assertIn(folder, settings)
            self.assertIn(b"res://" + entry, settings)
            self.assertTrue((build.ROOT / "game" / entry.decode()).is_file())

    def test_travelling_wardrobe(self):
        outfits = build.visitor_outfits()
        self.assertEqual(len(outfits), 19)
        for actor, pieces in outfits.items():
            self.assertFalse(any("head" in piece for piece in pieces))
            self.assertEqual(len(pieces), len(set(pieces)))
            root = build.ROOT / "game/assets/characters/cast" / actor
            for suffix in ["", *("__" + part for part in pieces)]:
                self.assertTrue((root / (actor + suffix + ".gltf")).exists(), actor + suffix)


    def test_overrides_remove_old_exports_but_keep_unrelated_scripts(self):
        stream = io.BytesIO()
        directory = {}
        for name in ("showcase/main.gd", "scripts/ui/panel.gd", "scripts/base.gd", "showcase/main.tscn"):
            target = name + "c" if name.endswith(".gd") else ".godot/exported/level.scn"
            for path, data in ((name, b"original"), (target, b"compiled"),
                               (name + ".remap", f'[remap]\npath="res://{target}"\n'.encode())):
                member = build.append_member(stream, path, io.BytesIO(data))
                directory[member.path] = member
        replacements = set()
        for name in ("showcase/main.gd", "scripts/ui/panel.gd", "showcase/main.tscn"):
            replacements.add("res://" + name)
            build.put_member(stream, directory, name, io.BytesIO(b"new"))
        self.assertIn("res://scripts/base.gd.remap", directory)
        self.assertIn("res://scripts/base.gdc", directory)
        build.verify_remaps(stream, directory.values(), replacements)
        with self.assertRaisesRegex(ValueError, "Stale redirect"):
            build.verify_remaps(stream, directory.values(), {"res://scripts/base.gd"})
        del directory["res://scripts/base.gdc"]
        with self.assertRaisesRegex(ValueError, "Dangling redirect.*base.gdc"):
            build.verify_remaps(stream, directory.values(), replacements)

    def test_reject_malformed_redirect_and_stale_bytecode(self):
        stream = io.BytesIO()
        bad = build.append_member(stream, "test.gd.remap", io.BytesIO(b"[remap]\n"))
        with self.assertRaisesRegex(ValueError, "Invalid redirect"):
            build.verify_remaps(stream, [bad], set())
        old = build.append_member(stream, "test.gdc", io.BytesIO(b"compiled"))
        with self.assertRaisesRegex(ValueError, "Stale compiled script"):
            build.verify_remaps(stream, [old], {"res://test.gd"})

    def test_both_ink_models_are_required_in_the_pack(self):
        with tempfile.TemporaryDirectory() as folder:
            base = Path(folder)
            pack = base / "Orison.pck"
            pack.touch()
            with patch.object(build, "read_directory", return_value=(None, [])):
                with self.assertRaisesRegex(ValueError, "ink_band.glb.*ink_city.glb"):
                    build.verify_cabinets(pack, base, ("ink_city.glb", "ink_band.glb"))

    def test_fitted_import_rejects_stale_geometry_or_scene(self):
        with tempfile.TemporaryDirectory() as folder:
            game, project = (Path(folder) / name for name in ("game", "cache"))
            model = "assets/characters/cast/adela_voss/adela_voss__p_top.gltf"
            digest = hashlib.md5(("res://" + model).encode()).hexdigest()
            name = f".godot/imported/adela_voss__p_top.gltf-{digest}.scn"
            scene = project / name
            scene.parent.mkdir(parents=True)
            scene.write_bytes(b"fitted")
            for root in (game, project):
                source = root / model
                source.parent.mkdir(parents=True)
                source.write_bytes(b"{}")
                source.with_suffix(".bin").write_bytes(b"geometry")
            (project / (model + ".import")).write_text(f'path="res://{name}"')
            scene.with_suffix(".md5").write_text(
                f'source_md5="{hashlib.md5(b"{}").hexdigest()}"\n'
                f'dest_md5="{hashlib.md5(b"fitted").hexdigest()}"')
            # The first yield validates the entire Adela trio.
            self.assertEqual(next(build.wardrobe_resources(game, project))[0], model)
            scene.write_bytes(b"old")
            with self.assertRaisesRegex(ValueError, "Stale dest"):
                next(build.wardrobe_resources(game, project))
            (game / model).with_suffix(".bin").write_bytes(b"replacement")
            with self.assertRaisesRegex(ValueError, "source mismatch"):
                next(build.wardrobe_resources(game, project))
