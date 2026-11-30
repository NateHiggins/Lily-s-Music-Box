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
Both pictures keep their proportions on the lantern's equator, widened to
fill the height, and overlap each other in soft vertical cross-fades.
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
FADE = 100  # minimum half-overlap; the fit usually gives more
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
    # down. Keep both pictures square on the lantern's equator.
    squash = (circumference / WIDTH) / (meridian / HEIGHT)
    # Each picture is widened until it fills the full height; the extra width
    # becomes a real overlap with its neighbour, cross-faded, never padded.
    wide = max(HEIGHT + 2 * FADE, math.ceil(HEIGHT / squash))
    tall = int(round(wide * squash))
    top = (tall - HEIGHT) // 2

    def fit(img):
        img = img.convert("RGB").resize((wide, tall), Image.LANCZOS)
        return np.asarray(img, dtype=np.float32)[top:top + HEIGHT]

    f, b = fit(front), fit(back)
    overlap = (wide - WIDTH // 2) // 2 * 2
    cx = WIDTH // 2
    x = np.arange(WIDTH)
    # Front centred on the street face (u=0.5).
    fx = x - (cx - wide // 2)
    front_in = (fx >= 0) & (fx < wide)
    # Back centred on the wall-side seam (u=0), wrapping across it.
    bx = (x + wide // 2) % WIDTH
    back_in = bx < wide
    panel = np.zeros((HEIGHT, WIDTH, 3), np.float32)
    weight = np.zeros(WIDTH, np.float32)
    for i in range(WIDTH):
        if front_in[i] and back_in[i]:
            # Smooth step across the overlap, front rising toward the centre.
            edge = min(fx[i], wide - 1 - fx[i]) / max(1, wide - WIDTH // 2 - 1)
            weight[i] = 0.5 - 0.5 * math.cos(math.pi * min(1.0, edge))
        elif front_in[i]:
            weight[i] = 1.0
    for i in range(WIDTH):
        fc = f[:, fx[i]] if front_in[i] else 0
        bc = b[:, bx[i]] if back_in[i] else 0
        panel[:, i] = fc * weight[i] + bc * (1 - weight[i])
    image = Image.fromarray(np.clip(panel + .5, 0, 255).astype(np.uint8), "RGB")
    return image, {"circumference_m": circumference, "meridian_m": meridian,
                   "equator_squash": squash, "picture_px": [wide, tall],
                   "overlap_px": int(wide - WIDTH // 2)}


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
