"""Bind directly packed V4 sounds to local assets and the supplied dance recording."""
import argparse
import hashlib
import json
from collections import Counter
from pathlib import Path

from audit_v4_payload import ROOT, digest, read_directory
from audit_v4_music import RATE, decode, rhythm, similarity


def review(folder, original):
    files = {}
    counts = Counter()
    with (folder / "Orison.pck").open("rb") as f:
        for member in read_directory(f)[1]:
            key = member.path.removeprefix("res://")
            if not key.lower().endswith((".ogg", ".wav", ".mp3", ".flac")):
                continue
            path = ROOT / "game" / key
            f.seek(member.offset)
            packed = hashlib.sha256(f.read(member.size)).hexdigest()
            files[key] = {"sha256": packed, "source_matches": path.is_file() and digest(path) == packed}
            counts[key.rsplit("/", 1)[0]] += 1
    dance = "showcase/high_heels.ogg"
    a, b = decode(original), decode(ROOT / "game" / dance)
    score, delay = similarity(a, b)
    sync, shifted = rhythm(a, b)
    seconds = abs(len(a) - len(b)) / RATE
    return {
        "scope": "Direct audio only. Source correspondence does not establish permission or voice consent.",
        "counts": counts, "files": files,
        "source_gaps": sorted(k for k, info in files.items() if not info["source_matches"]),
        "dance": {
            "attachment": original.name, "attachment_sha256": digest(original),
            "shipped": dance, "correlation": score, "delay_at_4khz": delay,
            "duration_difference_s": seconds, "rhythm": sync, "shifted_control": shifted,
            "matched": files.get(dance, {}).get("source_matches", False)
                       and sync >= .90 and sync - shifted >= .5 and seconds <= .25,
        },
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("original", type=Path)
    args = parser.parse_args()
    result = review(args.folder, args.original)
    print(json.dumps(result, indent=2))
    raise SystemExit(0 if result["dance"]["matched"] and not result["source_gaps"] else 1)
