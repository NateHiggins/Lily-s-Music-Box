"""Check the standing gown against the live upright in a V4 band-fit receipt.

Run after v4_band_fit.gd. The matrices include the pose, inverse bind and
both world transforms. This is a vertex test at the recorded times with
a pair of fitted hulls, not a continuous triangle collision simulation.
"""
import argparse
import json
from pathlib import Path

import numpy as np

GOWN = Path(__file__).resolve().parents[2] / "game/showcase/midnight_lily.stage"


def panels():
    """Read the standing bodice and skirt, including braid and applied trim."""
    with GOWN.open("rb") as stream:
        def u32():
            return int.from_bytes(stream.read(4), "little")

        if stream.read(4) != b"CUT2":
            raise ValueError("Expected a CUT2 garment")
        names = stream.read(u32()).decode().split(",")
        groups = []
        for _ in range(2):
            for _surface in range(u32()):
                _style, n, indices = u32(), u32(), u32()
                xyz = np.frombuffer(stream.read(n * 12), "<f4").reshape(n, 3)
                stream.seek(n * 28, 1)  # normal and two UV sets
                joints = np.frombuffer(stream.read(n * 16), "<i4").reshape(n, 4)
                weights = np.frombuffer(stream.read(n * 16), "<f4").reshape(n, 4)
                stream.seek(indices * 4, 1)
                groups.append((np.c_[xyz, np.ones(n)], joints, weights))
        return names, tuple(np.concatenate(channel) for channel in zip(*groups))


def clearance_mm(points):
    # Bass-local metres. The lower bout reaches +/-326 mm and the upper
    # bout narrows to the neck. Take the largest separating plane for
    # each envelope, then the nearest envelope for the whole garment.
    x, y, z = points.T
    x = np.abs(x)
    body = np.maximum.reduce([
        -z - .14, z - .15, x - .327, y - 1.26, .19 - y,
        x - .253 - 1.35 * np.maximum(0., .838 - y),
        x - .186 - 1.20 * np.maximum(0., 1.188 - y),
    ])
    neck = np.maximum.reduce([x - .092, y - 1.92, 1.245 - y, -z - .01, z - .19])
    return float(np.minimum(body, neck).min() * .88 * 1000.)


def check(receipt):
    report = json.loads(receipt.read_bytes())
    if report["suite"] != "v4_band_fit" or len(report["songs"]) != 12:
        raise ValueError("A full band-fit receipt covering twelve shows is required")
    names, (vertices, joints, weights) = panels()
    result = {}
    for song, data in report["songs"].items():
        gaps = []
        for sample in data["sampled"]:
            skin = np.array([sample["drape_in_bass"][key] for key in names])
            posed = np.einsum("ij,ijkl,il->ik", weights, skin[joints], vertices)
            gap = clearance_mm(posed[:, :3])
            if not np.isfinite(gap):
                raise ValueError(f"Invalid garment transform in {song}")
            gaps.append((gap, sample["seconds"]))
        gap, t = min(gaps)
        result[song] = dict(samples=len(gaps), closest_s=t, clearance_mm=gap)
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("receipt", type=Path)
    args = parser.parse_args()
    rows = check(args.receipt)
    print(json.dumps(rows, indent=2))
    if any(record["clearance_mm"] <= 0. for record in rows.values()):
        raise SystemExit("Dress intersects upright envelope")
