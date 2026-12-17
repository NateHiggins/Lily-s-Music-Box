"""Summarize v4_frame_walk output, keeping wall-clock stalls in each sample."""
import argparse
import json
import math
import statistics
from pathlib import Path

STOPS = {"menu", "edge", "landing", "milk", "till", "arcade", "station_route"}


def summarize(raw):
    if set(raw) != STOPS:
        raise ValueError("Incomplete route")
    stats = {}
    for key, data in raw.items():
        ms = sorted(x / 1000 for x in data["us"])
        n = len(ms)
        if not ms or ms[0] < 0 or sum(ms) < 12000 or len(data["draws"]) != n:
            raise ValueError(f"Bad frame sample at {key}")
        stats[key] = {
            "frames": n, "viewport": data["viewport"],
            "fps": round(1000 / statistics.mean(ms), 1),
            "median_ms": round(statistics.median(ms), 2),
            "p95_ms": round(ms[math.ceil(.95 * n) - 1], 2),
            "p99_ms": round(ms[math.ceil(.99 * n) - 1], 2),
            "worst_ms": round(ms[-1], 2),
            "over_50_ms": sum(x > 50 for x in ms),
            "median_draws": statistics.median(data["draws"]),
        }
    return stats


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    folder = parser.parse_args().folder
    result = json.loads((folder / "runtime_contract.json").read_text("utf8"))
    if result["status"] != "PASS" or not result["checks"] or not all(
            check["passed"] for check in result["checks"]):
        raise ValueError("Route checks failed")
    print(json.dumps(summarize(json.loads((folder / "frame_times.json").read_text("utf8"))), indent=2))
