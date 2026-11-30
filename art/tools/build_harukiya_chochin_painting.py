#!/usr/bin/env python3
"""Compose the Harukiya chochin's painted panel from two reviewed SDXL drafts.

Lily's lantern redesign (2026-11-30). The painting is a pigment layer on the
lantern paper, sampled on the native envelope's second UV channel
(art/blender/scripts/signage_geometry.py, lantern_painting_uv): one wrap of
the panel around the lantern, u=0.5 facing the street, v=0 at the top neck.

Two local SDXL drafts are used (art/tools/imagegen.py; the drafts and their
prompts stay outside the repository, their hashes are recorded here):
  front  Mount Fuji, a pale sun, a pine branch, a woman in kimono, clouds;
         centred on the street face.
  back   pine, clouds and cranes; centred on the wall-side seam, so the wrap
         seam falls inside one continuous image.
The front is squashed vertically so that its picture keeps its proportions
on the lantern's equator, and the two meet in soft vertical cross-fades.
No reference image enters; RUL-007. No lettering; RUL-008.

    python art/tools/build_harukiya_chochin_painting.py --front F.png --back B.png
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import shutil
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
KEY = "harukiya_chochin_painting"
SOURCE_SET = ROOT / "art/textures/procedural" / KEY
RUNTIME = ROOT / "game/assets/building/textures" / f"T_ai_materials_{KEY}_albedo.png"
WIDTH, HEIGHT = 2048, 1024
FADE = 160
# Mirrors the envelope in signage_geometry.py.
HALF, RADIUS, NECK = .305, .19, .090


def meridian_m() -> float:
    def base(y):
        t = min(1., abs(y) / HALF)
        return NECK + (RADIUS - NECK) * (1 - t ** 3) ** (1 / 3)
    ys = [-HALF + i * 2 * HALF / 4000 for i in range(4001)]
    return sum(math.hypot(b - a, base(b) - base(a)) for a, b in zip(ys, ys[1:]))


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def compose(front: Image.Image, back: Image.Image) -> tuple[Image.Image, dict]:
    circumference = math.tau * RADIUS
    meridian = meridian_m()
    # One panel pixel spans circumference/WIDTH across and meridian/HEIGHT
    # down. Keep the front picture square on the equator.
    squash = (circumference / WIDTH) / (meridian / HEIGHT)
    tall = int(round(HEIGHT * squash))
    f = np.asarray(front.convert("RGB").resize((HEIGHT, tall), Image.LANCZOS), dtype=np.float32)
    b = np.asarray(back.convert("RGB").resize((HEIGHT, tall), Image.LANCZOS), dtype=np.float32)

    def pad(img):
        # Continue the edge rows into the neck bands rather than painting new
        # content there; the necks are narrow and meet the rims.
        top = (HEIGHT - tall) // 2
        rows = [img[0]] * top + list(img) + [img[-1]] * (HEIGHT - tall - top)
        return np.stack(rows)

    f, b = pad(f), pad(b)
    half = HEIGHT // 2
    # Back image centred on u=0: its right half starts the panel, its left
    # half ends it, so the wrap seam is inside one continuous picture.
    back_panel = np.concatenate([b[:, half:], np.zeros((HEIGHT, WIDTH - HEIGHT, 3), np.float32), b[:, :half]], axis=1)
    front_panel = np.zeros((HEIGHT, WIDTH, 3), np.float32)
    front_panel[:, half:half + HEIGHT] = f
    weight = np.zeros(WIDTH, np.float32)
    weight[half:half + HEIGHT] = 1.0
    ramp = 0.5 - 0.5 * np.cos(np.linspace(0, math.pi, FADE))
    weight[half:half + FADE] = ramp
    weight[half + HEIGHT - FADE:half + HEIGHT] = ramp[::-1]
    # Inside the fades the back image must exist too: extend it by its edges.
    back_panel[:, half:half + FADE] = np.repeat(b[:, -1:], FADE, axis=1)
    back_panel[:, half + HEIGHT - FADE:half + HEIGHT] = np.repeat(b[:, :1], FADE, axis=1)
    panel = front_panel * weight[None, :, None] + back_panel * (1 - weight[None, :, None])
    image = Image.fromarray(np.clip(panel + .5, 0, 255).astype(np.uint8), "RGB")
    return image, {"circumference_m": circumference, "meridian_m": meridian,
                   "front_vertical_squash": squash, "picture_rows": tall}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--front", type=Path, required=True)
    parser.add_argument("--back", type=Path, required=True)
    args = parser.parse_args()
    image, geometry = compose(Image.open(args.front), Image.open(args.back))
    SOURCE_SET.mkdir(parents=True, exist_ok=True)
    albedo = SOURCE_SET / "albedo.png"
    image.save(albedo, optimize=True)
    shutil.copyfile(albedo, RUNTIME)
    drafts = {}
    for role, path in (("front", args.front), ("back", args.back)):
        sidecar = path.with_suffix(".json")
        meta = json.loads(sidecar.read_text(encoding="utf-8")) if sidecar.is_file() else {}
        drafts[role] = {"file": path.name, "sha256": sha(path),
                        "seed": meta.get("seed"), "model": meta.get("model"),
                        "prompt": meta.get("prompt"), "negative": meta.get("negative")}
    record = {
        "material": KEY,
        "status": "OWNER_REVIEW_PENDING",
        "layer": "detail_pigment",
        "sampled_on": "UV2 (TEXCOORD_1) of M14_P035 in game/assets/props/signage.glb",
        "substrate": "paper (registered runtime key; supplies roughness and normal on metric UV1)",
        "generator": "art/tools/build_harukiya_chochin_painting.py",
        "panel_px": [WIDTH, HEIGHT],
        "panel_m": [round(geometry["circumference_m"], 4), round(geometry["meridian_m"], 4)],
        "meters_per_tile": round(geometry["circumference_m"], 4),
        "geometry": geometry,
        "maps": {"albedo": "albedo.png"},
        "drafts": drafts,
        "draft_tool": "art/tools/imagegen.py (local SDXL base 1.0)",
        "reference_policy": "Lily's inspiration picture informed form and mood only. No reference image was baked, projected, traced or stored.",
        "lettering": "none; no letters, numbers, seals or logos (RUL-008)",
        "map_sha256": {"albedo": sha(albedo)},
    }
    (SOURCE_SET / "material.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8", newline="\n")
    print("CHOCHIN PAINTING", json.dumps({"albedo": str(albedo.relative_to(ROOT)), **geometry}))


if __name__ == "__main__":
    main()
