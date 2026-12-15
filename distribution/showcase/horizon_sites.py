"""Match live doorway wall IDs against rendered horizon buildings."""
import csv
import json
from math import hypot
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "game/data/orison_v2/exterior/city_horizon.json"


def audit(folder):
    with (folder / "walls.tsv").open(encoding="utf8") as stream:
        doors = list(csv.reader(stream, delimiter="\t"))
    with (folder / "visited.tsv").open(encoding="utf8") as stream:
        walk = [tuple(map(float, row)) for row in csv.reader(stream, delimiter="\t")]
    roofs = {}
    with (folder / "horizon.tsv").open(encoding="utf8") as stream:
        for row in csv.reader(stream, delimiter="\t"):
            if row[1].endswith("__galvanized_roof"):
                roofs[row[0]] = tuple(float(row[k]) for k in (2, 4, 5, 7))
    found = 0
    count = 0
    with (folder / "coverage.tsv").open("w", encoding="utf8", newline="") as out:
        writer = csv.writer(out, delimiter="\t")
        writer.writerow(["building", "nearest_grid_m", "doorways"])
        for item in json.loads(DATA.read_text(encoding="utf8"))["buildings"]:
            name = item["id"]
            a, b, c, d = roofs[name]
            if hypot(max(a, -c, 0), max(b, -d, 0)) > 250:
                continue
            x, z, w, d = (a + c) / 2, (b + d) / 2, (c - a) / 2, (d - b) / 2
            count += 1
            hits = [
                r[0]
                for r in doors
                if r[2] == "HorizonCollision" and r[3].split("__")[0] == name
            ]
            nearest = min(
                hypot(max(0, abs(a - x) - w), max(0, abs(b - z) - d)) for a, b in walk
            )
            found += bool(hits)
            writer.writerow([name, round(nearest, 2), ",".join(hits)])
    print("Doorways matched to horizon meshes", found, "of", count)


if __name__ == "__main__":
    audit(Path(sys.argv[1]))
