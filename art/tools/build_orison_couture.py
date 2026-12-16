"""Compile the three Harukiya costumes into Godot-ready, indexed surfaces.

Run with Python and NumPy from the repository. No import, changes to the
cast rigs or dependency on an editor cache. Units are metres in glTF axes.
"""
from io import BytesIO
import struct

import numpy as np

import orison_bodices
import orison_skirts
import orison_shoes
from orison_fit import NAMES, ROOT, Reader


def surfaces(parts):
    """One draw per finish, preserving splits for seams and binding order."""
    grouped = {}
    for style, pos, normal, uv, bones, weight, faces, *extra in parts:
        n = len(pos)
        assert style in range(9) and n > 0
        flow = np.zeros((n, 2))
        if extra:
            flow[:, 0] = np.asarray(extra[0]).reshape(-1)
        grouped.setdefault(style, []).append((pos, normal, uv, flow, bones, weight, faces))

    assert grouped
    for style, pieces in sorted(grouped.items()):
        shift = np.cumsum([0] + [len(p[0]) for p in pieces[:-1]])
        pos, normal, uv, flow, bones, weight = [
            np.concatenate(arrays) for arrays in list(zip(*pieces))[:-1]
        ]
        ix = np.concatenate([p[-1] + base for base, p in zip(shift, pieces)])
        n = len(pos)
        assert pos.shape == normal.shape == (n, 3)
        assert uv.shape == flow.shape == (n, 2)
        assert weight.shape == bones.shape == (n, 4)
        assert ix.ndim == 2 and ix.shape[1] == 3
        assert 0 <= ix.min() <= ix.max() < n and np.array_equal(ix, ix.astype(int))
        assert 0 <= bones.min() <= bones.max() < 76 and np.array_equal(bones, bones.astype(int))
        assert np.all((0 <= flow) & (flow <= 1))
        assert max(abs(pos).max(), abs(uv).max()) < 10
        assert weight.min() >= -1e-6 and np.allclose(weight.sum(1), 1, atol=.001)
        weight = np.maximum(weight, 0)
        weight /= weight.sum(1, keepdims=True)
        length = np.linalg.norm(normal, axis=1, keepdims=True)
        assert length.min() > .001
        normal = normal / length
        # Godot uses clockwise front faces. glTF source is counterclockwise.
        data = BytesIO()
        data.write(struct.pack("<III", style, n, ix.size))
        for a, dtype in zip((pos, normal, uv, flow, bones, weight, ix[:, [0, 2, 1]]),
                            ("<f4", "<f4", "<f4", "<f4", "<i4", "<f4", "<i4")):
            assert np.isfinite(a).all()
            data.write(a.astype(dtype).tobytes())
        yield len(ix), data.getvalue()


def make(name):
    read = Reader(name)
    sit = Reader(name, seated=True)
    assert read.joints == sit.joints
    data = BytesIO()
    names = ",".join(read.joints).encode("utf8")
    data.write(struct.pack("<4sI", b"CUT2", len(names)))
    data.write(names)
    counts = []
    for parts in (orison_bodices.build(name, read),
                  orison_skirts.build(name, read, False),
                  orison_skirts.build(name, sit, True),
                  orison_shoes.build(name, read)):
        batches = list(surfaces(parts))
        counts.append(sum(n for n, _ in batches))
        data.write(struct.pack("<I", len(batches)))
        for _, block in batches:
            data.write(block)
    print(name, counts, "triangles (bodice, standing, seated, shoes)", data.tell(), "bytes")
    assert all(0 < n <= 100000 for n in counts)
    return data.getvalue()


if __name__ == "__main__":
    dresses = {name: make(name) for name in NAMES}
    for name, content in dresses.items():
        (ROOT / f"game/showcase/midnight_{name}.stage").write_bytes(content)
