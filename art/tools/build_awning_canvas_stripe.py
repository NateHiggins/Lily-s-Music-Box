#!/usr/bin/env python3
"""Build the arcade awnings' striped canvas (Lily, arcade_awning_real_20261201:
"Stripe them in their own orange with cream, so they read as 1929 canvas
without changing the arcade's colour").

The arcade storefront awnings drew the approved linen plate tinted orange
(arcade_storefront_identity.json, tint 0.69 0.53 0.25). This plate bakes that
exact orange into alternate bands (linen x tint, byte-for-byte what the tinted
linen drew) and fills the others with cream carrying the weave's own shading,
four bands to the linen's 0.6 m tile (15 cm stripes). Roughness and normal are
the linen plate's own bytes, so the material generator shares those images.
The storefront recipe then draws this key untinted.

    python art/tools/build_awning_canvas_stripe.py
"""
from __future__ import annotations

import json
import os
import shutil

import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEXTURES = os.path.join(ROOT, "game", "assets", "building", "textures")
LINEN = "T_library_furniture_linen"
KEY = "awning_canvas_stripe"
SOURCE_DIR = os.path.join(ROOT, "art", "textures", "ai_materials", KEY)
TINT = np.array([0.69, 0.53, 0.25], np.float32)   # the storefront recipe's orange
CREAM = np.array([0.86, 0.82, 0.66], np.float32)
BANDS = 4
CREAM_GAIN = 0.92
METERS_PER_TILE = 0.6                              # the linen visual lock's scale


def albedo() -> Image.Image:
    linen = np.asarray(Image.open(os.path.join(TEXTURES, LINEN + "_albedo.png")).convert("RGB")).astype(np.float32) / 255.0
    height, width, _ = linen.shape
    luminance = linen.mean(2, keepdims=True)
    shade = luminance / luminance.mean()
    x = np.arange(width)[None, :].repeat(height, 0)
    cream_band = ((x / (width / BANDS)).astype(int) % 2) == 1
    out = np.where(cream_band[..., None], CREAM * shade * CREAM_GAIN, linen * TINT)
    return Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8))


def main() -> None:
    os.makedirs(SOURCE_DIR, exist_ok=True)
    image = albedo()
    image.save(os.path.join(SOURCE_DIR, "albedo.png"), optimize=True)
    shutil.copyfile(os.path.join(SOURCE_DIR, "albedo.png"),
                    os.path.join(TEXTURES, "T_ai_materials_%s_albedo.png" % KEY))
    shutil.copyfile(os.path.join(TEXTURES, LINEN + "_rough.png"), os.path.join(SOURCE_DIR, "roughness.png"))
    shutil.copyfile(os.path.join(TEXTURES, LINEN + "_normal.png"), os.path.join(SOURCE_DIR, "normal.png"))
    meta = {
        "material": KEY,
        "source": "game/assets/building/textures/%s_albedo.png" % LINEN,
        "generator": "art/tools/build_awning_canvas_stripe.py",
        "meters_per_tile": METERS_PER_TILE,
        "maps": {"albedo": "albedo.png", "roughness": "roughness.png", "normal": "normal.png"},
    }
    with open(os.path.join(SOURCE_DIR, "material.json"), "w", encoding="utf-8", newline="\n") as handle:
        json.dump(meta, handle, indent=2)
        handle.write("\n")
    print("wrote", KEY)


if __name__ == "__main__":
    main()
