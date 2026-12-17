"""Summarize consenting local sessions. Pass one folder per visit, in order."""
import argparse
import json
from pathlib import Path

AREAS = ("roof", "street", "bodega", "arcade", "bar", "subway", "hall", "rooms", "workshops", "dream", "transfer")
COUNTS = ("purse", "pennies", "tickets", "prize_types", "stock", "cases")


def summary(folder):
    data = json.loads((folder / "first_visit.json").read_text(encoding="utf-8-sig"))
    perf = json.loads((folder / "visit_log.json").read_text(encoding="utf-8-sig"))
    events = data["events"]
    if not events or events[0]["elapsed_ms"] != 0:
        raise ValueError("Missing initial observation")
    first = {}
    balances = {}
    changes = []
    last = -1
    for event in events:
        now = event["elapsed_ms"]
        if not isinstance(now, int) or not last < now <= 1800000:
            raise ValueError("Check event order and half-hour limit")
        last = now
        state = event["state"]
        if state["area"] not in AREAS:
            raise ValueError("Unknown zone")
        # The roof is rendered behind the menu. Only count a visit after
        # the player has chosen a mode and left the intro.
        if state.get("mode") == 0:
            first.setdefault("menu", now)
        elif state["intro"] >= 0:
            first.setdefault("intro", now)
        else:
            first.setdefault(state["area"], now)
        if state["at_home"]:
            first.setdefault("apartment", now)
        chapter = int(state["chapter"])
        first.setdefault(f"chapter_{chapter}", now)
        for key in COUNTS:
            value = int(state[key])
            if key == "pennies" and value < 0:
                continue
            if key in balances and balances[key] != value:
                changes.append([now, key, balances[key], value])
            balances[key] = value
    return {
        "ready_ms": int(data["ready_ms"]), "last_change_ms": last, "event_limit": bool(data["at_limit"]),
        "first_seen_ms": first, "changes_ms_key_before_after": changes,
        "zone_frames": {
            zone: {"frames": perf[zone]["frames"], "sampled_seconds": round(perf[zone]["seconds"], 3),
                   **{key: round(perf[zone][key], 2) if perf[zone]["frames"] and key in perf[zone] else None
                      for key in ("mean_ms", "p99_ms_capped_1000", "first_frame_ms", "longest_frame_ms")}}
            for zone in (*AREAS, 'loading', 'paused') if zone in perf
        },
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folders", type=Path, nargs="+")
    parser.add_argument("--kind", choices=["scripted", "observed"], required=True)
    args = parser.parse_args()
    visits = [summary(folder) for folder in args.folders]
    print(json.dumps({
        "kind": args.kind, "sessions": visits,
        "limits": "First sightings include restored progress. Last change is not play time. Loading and paused intervals appear separately when recorded. Older logs can count paused time as a slow frame. The roof can include the menu backdrop. Null timing means no complete interval or an older log without the measurement. First frame means the interval ending in that area, including any transition. No inference of understanding.",
    }, indent=2))
