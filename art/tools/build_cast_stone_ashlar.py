"""One dressed cast-stone ashlar block, for per-block UV on masonry assets.

Each block face of a consuming mesh is unwrapped to the full 0..1 tile, so the
tile is one stone: a recessed mortar joint on all four borders, a narrow
tooled (drafted) margin inside it and a lightly rubbed face. No photographs,
lettering or baked illumination. The face colour is the 0.74 tint of the
catalogue limestone that STREET accepted as the gateway's interim look.
"""
from pathlib import Path
import hashlib, json, shutil
import numpy as np
from PIL import Image
import generate_runtime_materials

ROOT = Path(__file__).resolve().parents[2]
KEY = 'cast_stone_ashlar'
SIZE = 1024
METRES = 0.6            # nominal block face the tile represents
SEED = 19291211
FACE = np.array([.562, .539, .490])    # limestone albedo mean x 0.74 (sRGB)
MORTAR = np.array([.36, .345, .32])
ROUGHNESS = .84


def build():
    rng = np.random.default_rng(SEED)
    y, x = np.mgrid[:SIZE, :SIZE].astype(float) / SIZE
    f = np.fft.fftfreq(SIZE)
    fx, fy = np.meshgrid(f, f)

    def noise(cutoff):
        a = np.fft.ifft2(np.fft.fft2(rng.normal(size=(SIZE, SIZE))) *
                        np.exp(-((fx / cutoff) ** 2 + (fy / cutoff) ** 2))).real
        return a / a.std()

    fine, grain, cloud = noise(.2), noise(.04), noise(.006)
    # Distance to the nearest border, in metres of the nominal block.
    edge = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)) * METRES
    joint = np.clip((edge - .012) / .008, 0, 1)          # 12 mm V-joint, soft arris
    joint = joint * joint * (3 - 2 * joint)
    draft = np.clip((edge - .020) / .030, 0, 1)          # tooled margin
    draft = draft * draft * (3 - 2 * draft)
    face = FACE + cloud[..., None] * .018 + grain[..., None] * .010
    margin = face * .88 + fine[..., None] * .006
    stone = margin * (1 - draft[..., None]) + face * draft[..., None]
    mortar = MORTAR + fine[..., None] * .010
    rgb = mortar * (1 - joint[..., None]) + stone * joint[..., None]
    height = joint * .008 + draft * .0007 + (grain * .00010 + fine * .00006) * joint
    rough = ROUGHNESS + (1 - joint) * .08 + (1 - draft) * joint * .03 + fine * .008
    # Image rows run downward; this is the project's OpenGL tangent normal.
    hx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * SIZE / (2 * METRES)
    hy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * SIZE / (2 * METRES)
    normal = np.stack((-hx, hy, np.ones_like(height)), -1)
    normal /= np.linalg.norm(normal, axis=-1)[..., None]
    folder = ROOT / 'art/textures/procedural' / KEY
    folder.mkdir(parents=True, exist_ok=True)
    maps = {'albedo': rgb, 'roughness': rough, 'normal': normal * .5 + .5}
    for channel, values in maps.items():
        Image.fromarray(np.rint(np.clip(values, 0, 1) * 255).astype('uint8')).save(folder / (channel + '.png'), optimize=True)
    lo, hi = float(height.min()), float(height.max())
    Image.fromarray(np.rint((height - lo) / (hi - lo) * 65535).astype('uint16')).save(folder / 'height.png')
    meta = {'material': KEY, 'generator': 'art/tools/build_cast_stone_ashlar.py',
            'seed': SEED, 'meters_per_tile': METRES,
            'uv_contract': 'one block face per 0..1 tile; joints on all four borders',
            'height_min_m': lo, 'height_max_m': hi,
            'normal_strength': 1.0,
            'normal_authoring': {
                'profile': KEY,
                'height_units': 'metres',
                'normal_convention': 'OpenGL',
                'normal_strength': 1.0,
                'meters_per_tile': METRES,
                'resolution': SIZE,
                'height_source': 'authored joint, drafted margin and grain; independent of albedo and lighting',
                'rms_relief_m': float(height.std()),
                'maximum_slope': float(np.hypot(hx, hy).max()),
            },
            'maps': {c: c + '.png' for c in [*maps, 'height']}}
    meta['map_sha256'] = {c: hashlib.sha256((folder / n).read_bytes()).hexdigest() for c, n in meta['maps'].items()}
    (folder / 'material.json').write_text(json.dumps(meta, indent=2) + '\n', encoding='utf-8', newline='\n')
    for channel, suffix in [('albedo', 'albedo'), ('roughness', 'rough'), ('normal', 'normal')]:
        shutil.copyfile(folder / (channel + '.png'), ROOT / 'game/assets/building/textures' / ('T_ai_materials_' + KEY + '_' + suffix + '.png'))
    catalog_path = ROOT / 'art/data/material_catalog.json'
    mapping_path = ROOT / 'art/textures/catalog_mapping.json'
    catalog = json.loads(catalog_path.read_text())
    mapping = json.loads(mapping_path.read_text())
    catalog[KEY] = {'base_color': [1., 1., 1., 1.], 'roughness': 1., 'metallic': 0.}
    mapping[KEY] = 'procedural/' + KEY
    catalog_path.write_text(json.dumps(catalog, indent=1) + '\n', encoding='utf-8', newline='\n')
    mapping_path.write_text(json.dumps(mapping, indent=1) + '\n', encoding='utf-8', newline='\n')
    print('Cast-stone PBR contract:', generate_runtime_materials.generate())


if __name__ == '__main__':
    build()
