"""Generate original periodic V4 surface maps. Only Godot import settings are copied."""
from pathlib import Path
import argparse
import hashlib
import json
import shutil

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TILES = Path("assets/building/textures")
SIZE = 1024
# period palette, pigment contrast, mean roughness, relief (normal channel spread)
RECIPES = {
    "bakelite": ((62, 38, 28), 6, 63, .95),
    "chrome": ((148, 149, 149), 11, 56, 3.3),
    "lacquer_red": ((187, 32, 22), 12, 89, 2.2),
    "bar_wall": ((113, 118, 52), 6, 153, 1.1),
    "bar_wall_red": ((88, 25, 24), 10, 158, 1.6),
    "stairwell_teal": ((87, 133, 114), 17, 140, 6.8),
    "felt_violet": ((58, 35, 112), 7, 239, 1.0),
    "vinyl_oxblood": ((93, 34, 34), 12, 140, 3.6),
}


def unit(a):
    return (a - a.mean()) / a.std()


def surface(key):
    rng = np.random.default_rng(int.from_bytes(hashlib.sha256(key.encode()).digest()[:8], "little"))

    def grain(cols, rows=None):
        # Smooth periodic lattice. No seam pixels or broad painted highlights.
        def sample(count):
            t = np.arange(SIZE) * count / SIZE
            i = t.astype(int)
            s = t - i
            return i, (i + 1) % count, s * s * (3 - 2 * s)
        rows = rows or cols
        field = rng.standard_normal((rows, cols))
        i, j, x = sample(cols)
        line = field[:, i] * (1 - x) + field[:, j] * x
        i, j, y = sample(rows)
        return unit(line[i] * (1 - y[:, None]) + line[j] * y[:, None])

    fine = grain(768)
    cloud = grain(12) + .7 * grain(29) + .45 * grain(79)
    if key == "chrome":
        brush = grain(14, 1024) + .55 * grain(42, 523)
        dye, height = brush + .22 * cloud, brush + .68 * fine
    elif key == "bakelite":
        flow = np.sin(2.1 * grain(9, 21) + grain(33))
        dye, height = cloud + .5 * flow + .4 * fine, fine + .2 * flow
    elif key == "lacquer_red":
        strokes = grain(11, 168)
        dye, height = .6 * strokes + cloud, strokes + .18 * fine + grain(187)
    elif key == "vinyl_oxblood":
        creases = np.exp(-5 * (grain(123, 158) + .26 * grain(292)) ** 2)
        height = .35 * fine - creases + .24 * grain(104)
        dye = cloud + 1.7 * height
    elif key == "felt_violet":
        nap = grain(407, 866) + grain(891, 315)
        dye, height = .34 * cloud + nap + fine, nap + fine
    else:
        tooth = grain(297) + .6 * fine
        wear = np.clip(cloud + .66 * grain(164) + .21 * tooth - 2.24, 0, 1)
        dye = cloud + .5 * tooth - 3.7 * wear
        height = .21 * tooth - wear * (3 if key == "stairwell_teal" else 1)
    rgb, contrast, rough, relief = RECIPES[key]
    color = np.asarray(rgb) + contrast * unit(dye)[..., None]
    delta = np.stack([np.roll(height, 1, axis) - np.roll(height, -1, axis)
                      for axis in (1, 0)], axis=2)
    xy = delta * (relief / (127.5 * delta.std()))
    xy[:, :, 1] *= -1
    white = np.ones_like(fine)
    xyz = np.dstack((xy, white))
    normal = 127.5 * (1 + xyz / np.linalg.norm(xyz, axis=2, keepdims=True))
    scatter = rough - 5 * unit(height) + 3 * grain(94)
    return {"albedo": color, "normal": normal, "rough": np.dstack((255 * white, scatter, 255 * white))}


def generate(project):
    project.mkdir(parents=True, exist_ok=False)
    (project / TILES).mkdir(parents=True)
    (project / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="V4 finishes"\nconfig/features=PackedStringArray("4.7")\n'
        '[rendering]\ntextures/vram_compression/import_s3tc_bptc=true\n')
    hashes = {}
    for key in RECIPES:
        for channel, values in surface(key).items():
            name = TILES / f"T_ai_materials_{key}_b_{channel}.png"
            path = project / name
            Image.fromarray(np.clip(np.rint(values), 0, 255).astype(np.uint8)).save(path)
            shutil.copyfile(ROOT / "game" / (str(name) + ".import"), str(path) + ".import")
            hashes[name.as_posix()] = hashlib.sha256(path.read_bytes()).hexdigest()
    (project.parent / "generated.json").write_text(json.dumps(hashes, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    generate(parser.parse_args().project)
