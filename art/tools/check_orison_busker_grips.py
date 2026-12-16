"""Measure V4's four WRAPS against the actual first-person glove in hand space.

Run python -B art/tools/check_orison_busker_grips.py with NumPy. The model
is a cylinder along the local X axis through each listed grip centre. This
tests the closed grip, not placement in the viewport, the separate plucking
hand, or end caps. Both hands share the same local skin before reflection.
Pass v4_busker_fit's runtime_contract.json to check the live grip, plucking
hand, string stops and key contacts too.
"""
import argparse
import ast
import json
from pathlib import Path
import re

import numpy as np

from audit_character_hair_export import GLB

GAME = Path(__file__).resolve().parents[2] / "game"
SHOW = GAME / "showcase"
FINGERS = ("Index", "Middle", "Ring")
# Rod diameter (musician.gd), instrument and mount scale (my_part.gd).
# Stem meshes are one metre across. GLOVE_SCALE follows first_person_hose_arm.gd.
SHAFTS = {
    "bell": (.036, 1.16, .84),
    "bass": (.048, 1.29, .76),
    "clarinet": (.046, 1.48, .60),
    "brushes": (.019, 1.4, .79),
}


def settings():
    src = (SHOW / "v4/my_part.gd").read_text(encoding="utf8")
    table = re.search(r"(?ms)^const WRAPS\s*:?=\s*(\[.*?^\])", src)
    if not table:
        raise ValueError("Expected four rows in my_part.gd WRAPS")
    opening = re.search(r"(?m)^const REED_OPEN\s*:?=\s*Vector2(\([^)]*\))", src)
    if not opening:
        raise ValueError("Expected my_part.gd REED_OPEN")
    return ast.literal_eval(table[1].replace("Vector3(", "(")), ast.literal_eval(opening[1])


def align(a, b):
    """Shortest rotation from one bone axis to the next, as in _wrap_digits."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    x, y, z = np.cross(a, b)
    skew = np.array([[0., -z, y], [z, 0., -x], [-y, x, 0.]])
    return np.eye(3) + skew + skew @ skew / (1. + a @ b)


class Glove:
    def __init__(self):
        data = GLB(SHOW / "ink_glove.glb")
        nodes = data.doc["nodes"]
        glove = next(n for n in nodes if n["name"] == "HoseGlove")
        skin = data.doc["skins"][glove["skin"]]
        names = [nodes[i]["name"] for i in skin["joints"]]
        self.slot = {name: i for i, name in enumerate(names)}
        bind = data.doc["accessors"][skin["inverseBindMatrices"]]
        view = data.doc["bufferViews"][bind["bufferView"]]
        if bind["type"] != "MAT4" or bind["componentType"] != 5126:
            raise ValueError("Expected float32 inverse bind matrices")
        offset = bind.get("byteOffset", 0) + view.get("byteOffset", 0)
        self.inverse = np.ndarray(
            (len(names), 4, 4), "<f4", data.binary, offset, (view.get("byteStride", 64), 4, 16)
        ).astype(float)
        self.rest = np.linalg.inv(self.inverse)
        part, = data.doc["meshes"][glove["mesh"]]["primitives"]
        attrs = part["attributes"]
        self.vertices = data.array(attrs["POSITION"])
        self.weights = data.array(attrs["WEIGHTS_0"])
        self.joints = data.array(attrs["JOINTS_0"]).astype(int)
        major = self.joints[np.arange(len(self.vertices)), self.weights.argmax(1)]
        self.labels = np.array(names)[major]

    def pose(self, proximal, distal, first, second):
        if not 0 < proximal < np.pi / 2 or not 0 < distal < np.pi / 2:
            raise ValueError("Expected positive curl magnitudes towards the palm")
        posed = self.inverse[self.slot["Hand"]] @ self.rest
        for digit in (*FINGERS, "Thumb"):
            parent = self.slot["Hand"]
            for i, bend in enumerate((proximal, distal)):
                index = self.slot[f"{digit}_{i + 1}"]
                bone = posed[parent] @ self.inverse[parent] @ self.rest[index]
                if digit == "Thumb":
                    bone[:3, :3] = align(bone[:3, 1], (first, second)[i]) @ bone[:3, :3]
                else:
                    c, s = np.cos(bend), np.sin(bend)
                    bone[:3, :3] = bone[:3, :3] @ [[1., 0., 0.], [0., c, s], [0., -s, c]]
                posed[index] = bone
                parent = index
        return np.einsum(
            "ij,ijkl,il->ik", self.weights, (posed @ self.inverse)[self.joints],
            np.c_[self.vertices, np.ones(len(self.vertices))]
        )[:, :3]


def check():
    glove = Glove()
    result = {}
    wraps, opening = settings()
    for (voice, (width, size, unit)), row in zip(SHAFTS.items(), wraps, strict=True):
        y, z, a, b, first, second = row
        points = glove.pose(a, b, first, second)
        scale = unit * 1.6
        radius = width * size / 2.
        distance = np.linalg.norm(points[:, 1:] - [y, z], axis=1) * scale
        gaps = {}
        for part in ("Hand", "Thumb", *FINGERS):
            # The bass neck and clarinet engage the distal pads. Check those
            # explicitly as well as the minimum gap over the entire glove.
            prefix = part
            if part in FINGERS and voice in ("bass", "clarinet"):
                prefix += "_2"
            near = distance[np.char.startswith(glove.labels, prefix)].min()
            gaps[prefix] = round(float(near - radius) * 1000, 3)
        result[voice] = {
            "gap_mm": gaps,
            "minimum_mm": round(float(distance.min() - radius) * 1000, 3),
        }
        if voice == "clarinet":
            lifted = glove.pose(*opening, first, second)
            travel = {}
            for digit in FINGERS:
                mask = glove.labels == digit + "_2"
                open_r = np.linalg.norm(lifted[mask, 1:] - [y, z], axis=1).min() * scale
                travel[digit] = round(float(open_r - distance[mask].min()) * 1000, 3)
            result[voice]["pad_lift_mm"] = travel
    return result


def vertex_gap(points, wires):
    """Closest signed vertex distance to the four bent bass strings."""
    nearest = np.full(len(points), np.inf)
    for start, end in np.array(wires):
        axis = end - start
        at = np.clip((points - start) @ axis / (axis @ axis), 0., 1.)
        diff = points - (start + at[:, None] * axis)
        nearest = np.minimum(nearest, np.linalg.norm(diff, axis=1))
    return nearest - .00175


def live(path):
    """Reconstruct weighted glove vertices from the packaged player's poses."""
    glove = Glove()
    data = json.loads(path.read_text(encoding="utf8"))
    if data["suite"] != "v4_busker_fit" or data["status"] != "PASS" or len(data["pictures"]) != 8:
        raise ValueError("Expected a completed busker fit run")
    out = {}
    for shot in data["pictures"]:
        voice, phase = shot["stem"].split("-")
        for hand in shot["skin"]:
            side = hand["side"]
            tag = shot["stem"] + ("-R" if side else "-L")
            pose = np.array([hand["bones"][k] for k in glove.slot]) @ glove.inverse
            points = np.einsum(
                "ij,ijkl,il->ik", glove.weights, pose[glove.joints],
                np.c_[glove.vertices, np.ones(len(glove.vertices))]
            )[:, :3]
            mm = 1000 * hand["scale"]
            gap = {}
            if voice == "bass":
                dist = vertex_gap(points, hand["strings"])
                for finger in (*FINGERS, "Thumb", "Hand"):
                    mask = np.char.startswith(glove.labels, finger)
                    gap[finger] = round(float(dist[mask].min() * mm), 3)
            if voice != "bass" or not side:
                shaft = points[:, (0, 2)].copy()
                if voice == "bass":
                    shaft[:, 1] -= .057
                radius = SHAFTS[voice][0] / 2.
                delta = np.linalg.norm(shaft, axis=1) - radius
                gap["shaft"] = round(float(delta.min() * mm), 3)
            if voice == "clarinet":
                for j, digit in enumerate(FINGERS):
                    pad = points[glove.labels == digit + "_2"]
                    y = (-.247 if side else -.121) + .026 * (1 - j)
                    target = [0., y, hand["key_depth"][j]]
                    distance = np.linalg.norm(pad - target, axis=1).min()
                    gap[digit] = round(float(distance * mm), 3)
            out[tag] = gap
    return out


def validate_live(measurements):
    # Hit samples come from the first 18.75 ms, including the beginning
    # of the plucking finger's follow-through. Rest is on a silent step.
    targets = {f"{v}-{pose}-{side}" for v in SHAFTS for pose in ("hit", "rest")
               for side in (["R"] if v == "bell" else ["L", "R"])}
    if measurements.keys() != targets:
        raise ValueError("Missing instrument or hand in the captured poses")
    for name, gaps in measurements.items():
        if "shaft" in gaps and abs(gaps["shaft"]) > .6:
            raise ValueError(f"{name} hand missed the shaft")
        if name.startswith("bass"):
            on_wire = min(gaps[k] for k in FINGERS)
            if on_wire < -.6 or ("hit" in name and on_wire > 2.):
                raise ValueError(f"{name} misplaced at the string")
            if "rest" in name and on_wire < 4.:
                raise ValueError(f"{name} did not release the strings")
        if name.startswith("clarinet"):
            contacts = sum(gaps[k] < 2. for k in FINGERS)
            if contacts != (2 if "hit" in name else 0):
                raise ValueError(f"{name} incorrect fingering")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("runtime", type=Path, nargs="?")
    args = parser.parse_args()
    checks = check()
    if args.runtime:
        measurements = live(args.runtime)
        print(json.dumps(measurements, indent=2, allow_nan=False))
        validate_live(measurements)
    print(json.dumps(checks, indent=2, allow_nan=False))
    if min(checks["clarinet"]["pad_lift_mm"].values()) < 8.:
        raise SystemExit("Clarinet fingers do not release 8 mm clear of the shaft")
    for name, record in checks.items():
        if record["minimum_mm"] < -.6 or max(record["gap_mm"].values()) > .6:
            raise SystemExit(f"{name} grip differs from the shaft by more than 0.6 mm")
