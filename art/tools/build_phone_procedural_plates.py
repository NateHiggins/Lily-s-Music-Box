#!/usr/bin/env python3
"""Draw the two handset plates whose job is exact geometry.

lcd_matrix.png tiles every few screen pixels, so its cells must be a
whole, perfectly regular grid; amiga_stripe.png is five flat printed bands.
Both were generator photographs cropped and resampled to that geometry
(and cropped again to lose the generator's mark); drawing them here gives
the same pictures with nothing to crop and no provenance to argue.

Run from the repo root:  python art/tools/build_phone_procedural_plates.py
"""
from __future__ import annotations

import os

import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "game", "assets", "ui", "phone")
SEED = 19290101


def _grain(rng, shape, amount):
    """Fine moulded-plastic grain: per-pixel noise softened by a 3x3 box."""
    n = rng.normal(0.0, 1.0, shape[:2])
    p = np.pad(n, 1, mode="wrap")
    soft = sum(p[1 + dy:1 + dy + shape[0], 1 + dx:1 + dx + shape[1]]
               for dy in (-1, 0, 1) for dx in (-1, 0, 1)) / 9.0
    return soft[..., None] * amount


def lcd_matrix(cells: int = 12, cell: int = 32) -> Image.Image:
    """RGB stripe subpixels in black gaps, a whole number of cells so it tiles."""
    tile = np.zeros((cell, cell, 3), np.float32)
    gap_x, gap_y = 3, 3
    width = (cell - gap_x) // 3
    colours = ((1.0, 0.04, 0.03), (0.05, 0.92, 0.10), (0.04, 0.10, 1.0))
    for i, rgb in enumerate(colours):
        x0 = gap_x + i * width
        tile[:cell - gap_y, x0:x0 + width] = rgb
        # a darker hairline between subpixels, as the mask leaves on a panel
        tile[:cell - gap_y, x0 + width - 1:x0 + width] *= 0.55
    img = np.tile(tile, (cells, cells, 1))
    return Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8))


# Measured off the 2026-08-08 decal: beige margin, five bands, beige sliver.
STRIPE_ROWS = (0, 22, 91, 160, 229, 298, 368, 384)
STRIPE_RGB = ((205, 190, 161), (163, 63, 36), (184, 97, 39), (196, 143, 51),
              (34, 78, 78), (36, 48, 77), (203, 188, 159))


def amiga_stripe(width: int = 1024) -> Image.Image:
    rng = np.random.default_rng(SEED)
    height = STRIPE_ROWS[-1]
    img = np.zeros((height, width, 3), np.float32)
    for (y0, y1), rgb in zip(zip(STRIPE_ROWS, STRIPE_ROWS[1:]), STRIPE_RGB):
        img[y0:y1] = np.asarray(rgb, np.float32) / 255.0
    # printed ink sits on the plastic, so the plastic's grain shows through
    img += _grain(rng, img.shape, 0.035)
    # gentle low-frequency fading along the run, never banded across it
    fade = np.interp(np.arange(width), np.linspace(0, width, 9),
                     rng.uniform(-0.025, 0.025, 9))
    img += fade[None, :, None]
    return Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8))


def _blur(a, r):
    """Box blur by r passes of three wrapping taps, so plates stay tileable."""
    for _ in range(r):
        a = (np.roll(a, 1, 0) + a + np.roll(a, -1, 0)) / 3.0
        a = (np.roll(a, 1, 1) + a + np.roll(a, -1, 1)) / 3.0
    return a


def _norm_noise(rng, size, r):
    n = _blur(rng.normal(0, 1, (size, size)).astype(np.float32), r)
    return (n - n.mean()) / (n.std() + 1e-6)


def _rgb(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))


def _match(img, mean_rgb):
    """Scale each channel so the plate keeps the old plate's mean colour,
    which keeps phone_3d's tints and roughness choices valid."""
    a = np.asarray(img).astype(np.float32)
    m = a.reshape(-1, 3).mean(0)
    a *= np.asarray(mean_rgb, np.float32) / np.maximum(m, 1e-3)
    return Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8))


def amiga_keycaps(size: int = 1024) -> Image.Image:
    """A field of blank caps, six across. phone_3d samples one cap face at
    uv scale 0.128 from offset 0.022, so that window sits inside a face."""
    rng = np.random.default_rng(SEED + 1)
    n, pitch = 6, size / 6
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    lx, ly = (x % pitch) / pitch, (y % pitch) / pitch
    ci, cj = (x // pitch).astype(int) % n, (y // pitch).astype(int) % n
    dx, dy = np.abs(lx - 0.5), np.abs(ly - 0.5)
    edge = (dx ** 6 + dy ** 6) ** (1 / 6)       # a rounded square
    cap = np.clip((0.465 - edge) / 0.012, 0, 1)
    top = np.clip((0.38 - edge) / 0.05, 0, 1)
    # dished top, a skirt lit from above and shadowed below
    dish = 1.0 - 0.10 * (1 - (dx ** 2 + dy ** 2) / 0.16) * top
    shade = (0.80 + 0.20 * top - 0.30 * (ly - 0.5) * (1 - top)) * dish
    tint = np.tile(np.array((0.80, 0.75, 0.60), np.float32), (n, n, 1))
    tint[1, 4] = (0.62, 0.30, 0.17)   # a rust cap
    tint[3, 1] = (0.28, 0.45, 0.45)   # a teal cap
    tint[5, 4] = (0.78, 0.62, 0.28)   # a mustard cap
    col = tint[cj, ci] * shade[..., None]
    gap = np.array((0.24, 0.22, 0.19), np.float32)
    img = col * cap[..., None] + gap * (1 - cap[..., None])
    img += _grain(rng, img.shape, 0.03)
    return _match(_rgb(img), (166.2, 145.2, 108.5))


def copper_coil(size: int = 1024) -> Image.Image:
    """Enamelled wire wound across the plate, 44 turns, each a lit cylinder."""
    rng = np.random.default_rng(SEED + 2)
    pitch = size / 44
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    wob = np.interp(x, np.linspace(0, size, 17), np.r_[rng.normal(0, 0.8, 16), 0])
    t = ((y + wob) % pitch) / pitch
    round_ = np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1))
    spec = np.clip(1 - np.abs(t - 0.33) / 0.16, 0, 1) ** 2
    band = 0.75 + 0.25 * np.sin(x / size * 2 * np.pi * 3 + 1.0)
    base = np.array((0.62, 0.30, 0.16), np.float32)
    img = base * ((0.25 + 0.75 * round_) * band)[..., None]
    img += np.array((0.95, 0.62, 0.42), np.float32) * (0.45 * spec * band)[..., None]
    img += _grain(rng, img.shape, 0.02)
    return _match(_rgb(img), (146.6, 80.5, 47.9))


def kapton_tape(size: int = 1024) -> Image.Image:
    """Amber polyimide film: two overlapping strip edges, soft wrinkles,
    one trapped bubble."""
    rng = np.random.default_rng(SEED + 3)
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    dens = np.zeros((size, size), np.float32)
    for y0 in (0.33, 0.71):
        edge = y0 * size + (x - size / 2) * rng.uniform(-0.05, 0.05)
        dens += (y > edge).astype(np.float32)
    # a few long, shallow wrinkles, each a lit crest with a shadow below
    gy = np.zeros((size, size), np.float32)
    for _ in range(7):
        cx, cy = rng.uniform(0, size, 2)
        th = rng.uniform(-0.5, 0.5)
        length = rng.uniform(180, 420)
        u = (x - cx) * np.cos(th) + (y - cy) * np.sin(th)
        v = -(x - cx) * np.sin(th) + (y - cy) * np.cos(th)
        along = np.clip(1 - (u / (length / 2)) ** 2, 0, 1)
        gy += along * (np.exp(-(v / 3.0) ** 2) - 0.7 * np.exp(-((v - 5) / 4.0) ** 2))
    film = np.array((0.80, 0.42, 0.04), np.float32)
    img = film * (1.05 - 0.09 * dens)[..., None] + (0.10 * gy)[..., None]
    r = np.hypot(x - 0.62 * size, y - 0.86 * size)
    img += (0.25 * (np.abs(r - 12) < 1.5))[..., None]
    img += _grain(rng, img.shape, 0.01)
    return _match(_rgb(img), (189.8, 95.0, 7.4))


def breadboard(size: int = 1024) -> Image.Image:
    """Ivory solderless board: bevelled square sockets either side of a
    centre channel, 20 to the plate."""
    rng = np.random.default_rng(SEED + 4)
    pitch = size / 20
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    lx, ly = (x % pitch) / pitch - 0.5, (y % pitch) / pitch - 0.5
    d = np.maximum(np.abs(lx), np.abs(ly))
    col = (x // pitch).astype(int)
    channel = (col == 9) | (col == 10)
    hole = (d < 0.17) & ~channel
    bevel = (d >= 0.17) & (d < 0.27) & ~channel
    img = np.broadcast_to(np.array((0.80, 0.78, 0.70), np.float32), (size, size, 3)).copy()
    img *= np.where(bevel, 0.82 - 0.4 * ly, 1.0)[..., None]
    img[hole] = (0.06, 0.05, 0.05)
    img[np.abs(x - size / 2) < pitch * 0.35] *= 0.78
    img += _grain(rng, img.shape, 0.02)
    return _match(_rgb(img), (194.3, 189.2, 170.4))


def stripboard(size: int = 1024) -> Image.Image:
    """Copper strips on paper phenolic, drilled on the 0.1 in grid, with
    one dull solder joint."""
    rng = np.random.default_rng(SEED + 5)
    pitch = size / 16
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    lx, ly = (x % pitch) / pitch - 0.5, (y % pitch) / pitch - 0.5
    strip = np.abs(lx) < 0.39
    r = np.hypot(lx, ly)
    hole = r < 0.17
    pad = (r >= 0.17) & (r < 0.21)
    phen = np.array((0.42, 0.40, 0.20), np.float32)
    cu = np.array((0.78, 0.52, 0.30), np.float32)
    tarn = _norm_noise(rng, size, 40)
    img = np.where(strip[..., None], cu * (1 + 0.05 * tarn)[..., None], phen)
    img = np.where(pad[..., None], cu * 1.15, img)
    img[hole] = (0.10, 0.08, 0.06)
    jr = np.hypot(x - 0.79 * size, y - 0.80 * size)
    img[jr < pitch * 0.75] *= 0.55
    dome = np.clip(1 - jr / (pitch * 0.5), 0, 1)
    solder = np.array((0.55, 0.56, 0.58), np.float32) * (0.5 + 0.7 * np.sqrt(dome))[..., None]
    img = np.where((dome > 0)[..., None], solder, img)
    img += _grain(rng, img.shape, 0.02)
    return _match(_rgb(img), (134.0, 99.8, 56.6))


def _specks(rng, size, count, rmax, img, level):
    for _ in range(count):
        cx, cy = rng.uniform(0, size, 2)
        r = rng.uniform(0.6, rmax)
        x0, x1 = int(max(cx - r - 2, 0)), int(min(cx + r + 2, size))
        y0, y1 = int(max(cy - r - 2, 0)), int(min(cy + r + 2, size))
        yy, xx = np.mgrid[y0:y1, x0:x1]
        d = np.hypot(xx - cx, yy - cy)
        img[y0:y1, x0:x1] = np.maximum(img[y0:y1, x0:x1],
                                       level * np.clip(r - d + 0.5, 0, 1))


def _grey(img):
    return np.repeat(img[..., None], 3, 2)


def screen_grime(size: int = 1254) -> Image.Image:
    """Additive overlay on black: thumb smears of ridge whorls, and dust."""
    rng = np.random.default_rng(SEED + 6)
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    img = np.zeros((size, size), np.float32)
    for _ in range(14):
        cx, cy = rng.uniform(0, size, 2)
        a, b = rng.uniform(60, 110), rng.uniform(90, 150)
        th = rng.uniform(0, np.pi)
        u = (x - cx) * np.cos(th) + (y - cy) * np.sin(th)
        v = -(x - cx) * np.sin(th) + (y - cy) * np.cos(th)
        e = np.hypot(u / a, v / b)
        mask = np.clip((1 - e) / 0.35, 0, 1)
        warp = _norm_noise(rng, size, 6) if _ == 0 else warp
        ridges = 0.5 + 0.5 * np.sin(e * rng.uniform(45, 60) + 1.6 * warp)
        smear = np.clip(1 - e, 0, 1) ** 0.5
        img += mask * (0.5 * ridges ** 2 + 0.5 * smear) * rng.uniform(0.04, 0.10)
    img *= 0.5 + rng.uniform(0, 1, (size, size)).astype(np.float32)
    _specks(rng, size, 900, 2.0, img, 0.35)
    return _match(_rgb(_grey(img)), (6.9, 6.8, 6.8))


def screen_scratches(size: int = 1254) -> Image.Image:
    """Additive overlay on black: fine straight scratches, most short."""
    rng = np.random.default_rng(SEED + 7)
    img = np.zeros((size, size), np.float32)
    for _ in range(260):
        cx, cy = rng.uniform(0, size, 2)
        length = rng.uniform(150, 520) if rng.random() < 0.2 else rng.uniform(20, 120)
        th = rng.uniform(0, np.pi)
        level = rng.uniform(0.15, 0.55)
        n = int(length * 1.5)
        t = np.linspace(-length / 2, length / 2, n)
        xs = (cx + t * np.cos(th)).astype(int) % size
        ys = (cy + t * np.sin(th)).astype(int) % size
        fade = np.sin(np.linspace(0, np.pi, n)) ** 0.5
        img[ys, xs] = np.maximum(img[ys, xs], level * fade)
    img = np.maximum(img, 0.6 * _blur(img, 1))
    _specks(rng, size, 250, 1.4, img, 0.3)
    return _match(_rgb(_grey(img)), (1.4, 1.3, 1.2))


def screen_protector(size: int = 1254) -> Image.Image:
    """Additive overlay on black: dust under the film, a few air bubbles."""
    rng = np.random.default_rng(SEED + 8)
    img = np.zeros((size, size), np.float32)
    _specks(rng, size, 700, 1.6, img, 0.45)
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    for _ in range(9):
        cx, cy = rng.uniform(0, size, 2)
        r = rng.uniform(5, 16)
        d = np.hypot(x - cx, y - cy)
        img = np.maximum(img, 0.8 * np.clip(1.2 - np.abs(d - r), 0, 1))
        img = np.maximum(img, 0.25 * np.clip(1 - d / (r * 0.35), 0, 1))
    return _match(_rgb(_grey(img)), (2.1, 1.9, 1.8))


PLATES = {
    "lcd_matrix": lcd_matrix, "amiga_stripe": amiga_stripe,
    "amiga_keycaps": amiga_keycaps, "copper_coil": copper_coil,
    "kapton_tape": kapton_tape, "breadboard": breadboard,
    "stripboard": stripboard, "screen_grime": screen_grime,
    "screen_scratches": screen_scratches, "screen_protector": screen_protector,
}


def main() -> None:
    import sys
    out = sys.argv[1] if len(sys.argv) > 1 else OUT
    os.makedirs(out, exist_ok=True)
    for name, build in PLATES.items():
        build().save(os.path.join(out, name + ".png"), optimize=True)
        print("wrote", name + ".png")


if __name__ == "__main__":
    main()
