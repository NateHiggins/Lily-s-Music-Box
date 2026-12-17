"""Check a souvenir year without launching the city. Run alongside v4_press_year.gd."""
import json
from datetime import date, timedelta
from hashlib import sha256
from pathlib import Path

HERE = Path(__file__).resolve().parent
PRESS = HERE.parents[1] / "game/data/newspapers"


def read(path):
    return json.loads(path.read_bytes())


def words(grid):
    number = 0
    entries = {"across": [], "down": []}
    for y, row in enumerate(grid):
        for x, letter in enumerate(row):
            if letter == "#":
                continue
            across = row[x:].split("#")[0] if not x or row[x-1] == "#" else ""
            down = "".join(line[x] for line in grid[y:]).split("#")[0] if not y or grid[y-1][x] == "#" else ""
            if max(len(across), len(down)) > 1:
                number += 1
            for direction, answer in [("across", across), ("down", down)]:
                if len(answer) > 1:
                    entries[direction].append((number, answer))
    return entries


def audit():
    issues = [row for path in sorted(PRESS.glob("19*.json")) for row in read(path)["issues"]]
    assert [r["date"] for r in issues] == [
        str(date(1928, 11, 10) + timedelta(days=i)) for i in range(365)]
    for row in issues:
        for paper in ("record", "speaker"):
            issue = row[paper]
            puzzle = issue.get("crossword")
            if puzzle:
                for axis, entries in words(puzzle["grid"]).items():
                    assert entries == [(c["n"], c["answer"]) for c in puzzle[axis]], (row["date"], axis, entries)
    chapters = [r["speaker"]["serial"]["chapter"] for r in issues if "serial" in r["speaker"]]
    assert chapters == list(range(1, 14))*3 + list(range(1, 11))
    for key, field, count in [("strip", "number", 52),
                              ("crossword", "number", 12)]:
        assert [r["speaker"][key][field] for r in issues if key in r["speaker"]] == list(range(1, count+1)), key
    pictures = read(PRESS / "pictures.json")
    for group in ("fronts", "features", "sections", "dramas"):
        slots = [(p["date"], p["paper"]) for p in pictures[group]]
        assert len(slots) == len(set(slots)), group
    features = {p["date"]+"/"+p["paper"]+"/feature": p["image"] for p in pictures["features"]
                if p["image"].startswith("res://data/newspapers/plates/")}
    receipt = read(HERE / "press_year_import.json")
    assert set(features) == {p["slot"] for p in receipt["plates"]}
    for p in receipt["plates"]:
        assert features[p["slot"]] == p["resource"]
        path = PRESS / "plates" / Path(p["resource"]).name
        assert sha256(path.read_bytes()).hexdigest() == p["print_sha256"]
        stamp = p["date"]
        day, paper, _ = p["slot"].split("/")
        taken = date(stamp["year"], stamp["month"], stamp["day"])
        assert str(taken) < day or (str(taken) == day and stamp["hour"] < (6 if paper == "record" else 17))
    print(f"Verified {len(issues)} days, 12 puzzle keys, 49 chapters, 52 strips and {len(features)} print placements.")


if __name__ == "__main__":
    audit()
