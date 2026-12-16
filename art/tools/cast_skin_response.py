"""Author the V4 cast's two shared, linear material controls. No colour imagery.

UV0 landmarks are from the cast glTFs (the tip of the nose sits at .873,
.517). The head unwrap lies sideways, with both cheeks flanking .517.
Do not resample the actors' painted faces or change their source geometry.
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "game" / "showcase"


def response():
    size = 1024
    rng = np.random.default_rng(1930)
    u = (np.arange(size, dtype=np.float32)[None, :] + .5) / size
    v = np.abs(u.T - .516832)

    def lobe(x, y, rx, ry):
        return np.exp(-(((u - x) / rx)**2 + ((v - y) / ry)**2))

    cheek = lobe(.873, .055, .035, .028)
    brow = lobe(.798, 0., .027, .061)
    eyelid = lobe(.844, .034, .009, .019)
    nose = lobe(.870, 0., .022, .014)
    lips = lobe(.905, 0., .011, .023)
    ear = lobe(.85, .15, .037, .021)
    chin = lobe(.94, 0., .017, .027)
    # A fine, non-directional breakup in the specular lobe. A coarser layer
    # survives a mid-shot. Both are tied to the skin, never screen position.
    fine = rng.standard_normal((size, size), dtype=np.float32)
    broad = fine
    for stride in (1, 2, 4):
        for axis in (0, 1):
            broad = (2 * broad + np.roll(broad, stride, axis) + np.roll(broad, -stride, axis)) / 4
    rough = (.643 + .022*fine + .14*broad + .025*cheek
             - .087*brow - .134*nose - .154*lips - .049*chin)
    # Red holds a wavelength-aware transport weight. Keep crisp lip and lid
    # transitions. Green/blue carry the normal and naturally drier finishes.
    scatter = (.66 + .22*cheek + .28*ear + .16*nose - .23*lips - .31*eyelid + .07*broad)
    return np.stack([scatter, rough, .055 + .97*rough], axis=2).clip(0., 1.)


def grain():
    # Subtle tangent-space surface relief for flat placeholder normals.
    # Filter before differentiating and wrap at the atlas edge.
    rng = np.random.default_rng(1929)
    noise = rng.standard_normal((1024, 1024), dtype=np.float32)
    z = (noise * .73 + np.minimum(noise, -1.1) * .92)
    slopes = [(.5 + .022*(np.roll(z, -1, i) - np.roll(z, 1, i))) for i in (1, 0)]
    return np.stack([*slopes, np.ones_like(z)], axis=2).clip(0., 1.)


if __name__ == "__main__":
    for name, atlas in (("response", response()), ("grain", grain())):
        Image.fromarray(np.rint(atlas*255.).astype(np.uint8)).save(OUT / f"skin_{name}.png")
