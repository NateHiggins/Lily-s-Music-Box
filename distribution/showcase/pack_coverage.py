"""Read-only coverage inventory. An unobserved path is never proof of dead content."""
import argparse
from collections import defaultdict
import json
from pathlib import Path
import re

from build import read_directory, verify_remaps


def inventory(pack, logs, companions=()):
    with pack.open("rb") as stream:
        _, entries = read_directory(stream)
        verify_remaps(stream, entries, ())
    companion_paths = set()
    for extra in companions:
        with extra.open("rb") as stream:
            _, rows = read_directory(stream)
            verify_remaps(stream, rows, ())
            companion_paths.update(row.path for row in rows)
    requests = set()
    for log in logs:
        with log.open(encoding="utf-8", errors="replace") as lines:
            for line in lines:
                match = re.search(r"""Loading resource:\s*['"]?(res://.+?)['"]?\s*$""", line)
                if match:
                    requests.update(part for part in match[1].split(" remapped: ") if part.startswith("res://"))
    groups = defaultdict(lambda: {"entries": 0, "bytes": 0, "observed_members": 0})
    paths = companion_paths.copy()
    for entry in entries:
        path = entry.path
        paths.add(path)
        key = "/".join(path.removeprefix("res://").split("/")[:2])
        group = groups[key]
        group["entries"] += 1
        group["bytes"] += entry.size
        group["observed_members"] += int(path in requests)
    return {
        "scope": "Partial observations only. No file is safe to remove on this evidence alone.",
        "observed_companion_members": len(companion_paths & requests),
        "members": len(entries),
        "remaps": sum(row.path.endswith(".remap") for row in entries),
        "observed_requests": len(requests),
        "paths_to_review": sorted(p for p in requests if not {p, p+".import", p+".remap"} & paths),
        "by_folder": dict(sorted(groups.items(), key=lambda pair: -pair[1]["bytes"])),
    }


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("pack", type=Path)
    cli.add_argument("logs", type=Path, nargs="*")
    cli.add_argument("--companion", type=Path, action="append", default=[])
    args = cli.parse_args()
    print(json.dumps(inventory(args.pack, args.logs, args.companion), indent=2))
