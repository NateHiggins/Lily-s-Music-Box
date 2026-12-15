"""Summarize ward_timing.gd samples without folding capture into walking."""
import argparse
from collections import defaultdict
from pathlib import Path
from statistics import median
from math import ceil


def summarize(path, budget_ms):
    groups = defaultdict(list)
    last = None
    for line in path.read_text(encoding="utf-8").splitlines():
        tag, usec, draws, primitives = line.split("\t")
        # Labels are sampled at process_frame. The first delta can straddle a
        # camera turn, a printed check, or a settle period. Report separately.
        if tag != last and tag != "capture":
            key = "transitions"
        else:
            key = tag
        groups[key].append((int(usec) / 1000, int(draws), int(primitives)))
        last = tag
    if not groups:
        raise ValueError("No frame samples")
    print(f"segment frames seconds p50_ms p95_ms p99_ms max_ms over_{budget_ms:.2f}ms draws primitives")
    for name, values in groups.items():
        ms, draws, primitives = zip(*values)
        ordered = sorted(ms)
        n = len(ms)
        print(name, n, round(sum(ms) / 1000, 3), round(median(ms), 2),
              *[round(ordered[ceil(n * p) - 1], 2) for p in (.95, .99, 1.)],
              sum(t > budget_ms for t in ms), int(median(draws)), int(median(primitives)))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path)
    parser.add_argument("--budget-ms", type=float, default=1000 / 30)
    args = parser.parse_args()
    summarize(args.frames, args.budget_ms)
