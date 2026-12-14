"""Match the ward survey against building-sized midground collision boxes.

Run with the folder containing visited.tsv and shops.tsv. A nearby grid
sample is a lead for inspection, not evidence that a door is safe.
The player survey checks that separately. Horizon and native properties
are distinct stock and are excluded from this denominator.
"""

from pathlib import Path
import csv
import json
import math
import sys
from collections import Counter


def audit(data, folder):
    colliders = json.loads(data.read_text(encoding="utf8"))["colliders"]
    visits = [
        tuple(map(float, line.split()))
        for line in (folder / "visited.tsv").read_text().splitlines()
    ]
    doors = [
        tuple(map(float, line.split("\t")[1:]))
        for line in (folder / "shops.tsv").read_text().splitlines()
    ]
    rows = []
    for i, (x, y, z, w, h, d) in enumerate(colliders):
        if (
            min(w, d) < 4
            or h < 5
            or math.hypot(max(abs(x) - w / 2, 0), max(abs(z) - d / 2, 0)) > 250
        ):
            continue
        matched = [
            door
            for door in doors
            if abs(door[0] - x - door[3] * w / 2) <= face_tolerance(w, door[3])
            and abs(door[2] - z - door[4] * d / 2) <= face_tolerance(d, door[4])
        ]
        close = any(
            0.2 < max(abs(a - x) - w / 2, abs(b - z) - d / 2) < 3.2
            and (abs(a - x) < w / 2 - 1.4 or abs(b - z) < d / 2 - 1.4)
            for a, b in visits
        )
        rows.append(
            (
                i,
                x,
                z,
                w,
                d,
                len(matched),
                "door" if matched else ("near walk" if close else "unknown"),
            )
        )
    print(Counter(r[-1] for r in rows), "doors", sum(r[-2] for r in rows))
    with (folder / "midground.tsv").open("w", newline="") as out:
        writer = csv.writer(out, delimiter="\t")
        writer.writerow(("index", "x", "z", "width", "depth", "door_count", "status"))
        writer.writerows(rows)


def face_tolerance(span, axis):
    return 0.12 if abs(axis) > 0.95 else span / 2


if __name__ == "__main__":
    audit(
        Path(__file__).resolve().parents[2]
        / "game/data/orison_v2/exterior/city_midground.json",
        Path(sys.argv[1]),
    )
