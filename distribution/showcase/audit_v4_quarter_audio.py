"""Reproduce the resident cues and lip envelopes from installed data in temporary storage."""
import argparse
import hashlib
import json
import sys
import tempfile
from pathlib import Path

import soundfile as sf

from audit_v4_payload import ROOT, read_directory

sys.path.insert(0, str(ROOT / "art/tools"))
import render_quarter as booth


def pcm(path):
    wave, rate = sf.read(path, dtype="int16")
    if rate != booth.RATE or wave.ndim != 1:
        raise ValueError(path.name)
    return hashlib.sha256(wave.tobytes()).hexdigest()


def review(folder, work):
    takes = work / "quarter_voice"
    takes.mkdir()
    with (folder / "Orison.pck").open("rb") as stream:
        for member in read_directory(stream)[1]:
            path = member.path.removeprefix("res://showcase/")
            if path in ("quarter_lips.json", "quarter_lines.json") or (
                    path.startswith("quarter_voice/") and path.endswith(".ogg")):
                stream.seek(member.offset)
                (takes if path.endswith(".ogg") else work).joinpath(Path(path).name).write_bytes(stream.read(member.size))
    script = json.loads((work / "quarter_lines.json").read_bytes())
    lips = json.loads((work / "quarter_lips.json").read_bytes())
    old_root = booth.ROOT
    try:
        booth.ROOT = work
        booth.envelope()
    finally:
        booth.ROOT = old_root
    regenerated = json.loads((work / "quarter_lips.json").read_bytes())
    cues = {}
    lines = set()
    for i, row in enumerate(script):
        lines.update(f"{i}_{j}" for j in range(len(row["lines"])))
        cue = f"{i}_cue.ogg"
        booth.encode(work / cue, booth.foley(i, row["cue"]), loud=-26)
        cues[cue] = pcm(work / cue) == pcm(takes / cue)
    return {"cast": len(script), "lines": len(lines), "cues": cues,
            "lips_match": lines == set(lips) and lips == regenerated,
            "all_files": len(list(takes.iterdir())) == len(lines) + len(cues)}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    with tempfile.TemporaryDirectory() as scratch:
        report = review(parser.parse_args().folder, Path(scratch))
    print(json.dumps(report, indent=2))
    if not (report["lips_match"] and report["all_files"] and all(report["cues"].values())):
        raise SystemExit(1)
