"""Regression checks for assets that were present in QA alone."""
import hashlib
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from distribution.showcase import build


class PayloadTest(unittest.TestCase):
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
