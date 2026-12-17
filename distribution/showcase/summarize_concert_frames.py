"""Summarize Godot post-draw intervals. No claim of monitor scan-out or GPU time."""
import argparse
import json
from collections import defaultdict
from math import ceil
from pathlib import Path


def stats(deltas):
    values = sorted(deltas)
    if not values:
        return {"count": 0}
    return {
        "count": len(values),
        **{f"p{q}_ms": values[ceil(len(values)*q/100)-1]/1000 for q in (50, 95, 99)},
        "max_ms": values[-1]/1000,
        "over_33ms": sum(d > 1_000_000/30 for d in values),
        "over_100ms": sum(d > 100000 for d in values),
    }


def profile(data):
    frames = data["frames"]
    labels = data["labels"]
    if len(frames) < 2 or not labels:
        raise ValueError("missing live frames")
    groups = defaultdict(list)
    stalls = []
    shots = data["captures"]
    pos = 0
    for (prev, old, _), (now, mark, score) in zip(frames, frames[1:]):
        if now <= prev:
            raise ValueError("invalid frame clock")
        elapsed = now - prev
        groups["raw"].append(elapsed)
        while pos < len(shots) and shots[pos][1] <= prev:
            pos += 1
        if pos < len(shots) and shots[pos][0] < now:
            groups["during_capture"].append(elapsed)
            continue
        groups["clean"].append(elapsed)
        label = labels[mark] if 0 <= mark < len(labels) else "uncued"
        groups["shot/" + label].append(elapsed)
        groups["cut" if old != mark else "steady"].append(elapsed)
        if elapsed > 100000:
            stalls.append([elapsed/1000, round(score, 3), mark, label])
    if not groups["clean"]:
        raise ValueError("no independent samples")
    return {
        "song": data["song"],
        "live_seconds": (frames[-1][0] - frames[0][0])/1_000_000,
        "settings": {k:data[k] for k in ("adapter","engine","window","fps_limit","vsync")},
        "intervals": {key:stats(rows) for key, rows in groups.items()},
        "readback_and_jpeg": stats([end-start for start,end,_ in shots]),
        "worst_ms_score_seconds_cut_label": sorted(stalls, reverse=True)[:8],
    }


def summarize(folder):
    songs = json.loads((folder / "completed.json").read_bytes())
    results = []
    for i, song in enumerate(songs, 1):
        result = profile(json.loads((folder / f"timing-{i:02d}.json").read_bytes()))
        if song != result["song"]:
            raise ValueError(f"timing order changed at {i}")
        results.append(result)
    if len(set(songs)) != 12 or len(results) != 12:
        raise ValueError("require twelve complete performances")
    return results


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=Path)
    print(json.dumps(summarize(parser.parse_args().run), indent=2))
