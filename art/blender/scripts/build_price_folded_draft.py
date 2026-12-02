"""Build Jonah's ordinary folded sheet with the landing stock's metre charts."""

from pathlib import Path
import sys

import bpy
import io_scene_gltf2

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_price_landing_shelf import ExportUVHandedness, ROOT, make_mesh, stock


def build(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    make_mesh("FoldedDraft", [
        stock((0, 0, 0), (.146, .0011, .100), .00025),
        stock((.002, .0014, .001), (.142, .0013, .097), .00028, (0, 1, .014)),
    ], (.66, .58, .41, 1))
    io_scene_gltf2.glTF2ExportUserExtension = ExportUVHandedness
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB",
                              export_tangents=True, export_animations=False)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    build(Path(args[0]).resolve() if args else ROOT / "game/assets/props/price_folded_draft.glb")
