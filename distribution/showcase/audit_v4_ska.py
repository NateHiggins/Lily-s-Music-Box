"""Recreate the local arcade cue and follow its import into the installed pack."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile

from audit_v4_payload import ROOT, digest, trace_imports


def ffmpeg(*args):
    return subprocess.check_output(["ffmpeg", "-nostdin", "-v", "error", *args])


def decoded_sha(path):
    # Ogg container serial numbers can vary between encodes.
    pcm = ffmpeg("-i", path, "-map", "0:a:0", "-f", "s16le", "-")
    if not pcm:
        raise ValueError("Empty audio")
    return hashlib.sha256(pcm).hexdigest()


def review(folder):
    source = ROOT / "art/audio/compose_tony_rawks_ska.py"
    name = "assets/audio/music/tony_rawks_ska.ogg"
    path = ROOT / "game" / name
    key = name + ".import"
    link = trace_imports(folder / "Orison.pck", [key])[key]
    with tempfile.TemporaryDirectory() as scratch:
        wav = Path(scratch) / "loop.wav"
        ogg = Path(scratch) / "loop.ogg"
        subprocess.run([sys.executable, "-B", source, wav], check=True)
        ffmpeg("-i", wav, "-c:a", "libvorbis", "-q:a", "5", ogg)
        expected = decoded_sha(path)
        actual = decoded_sha(ogg)
        return {
            "composer": str(source.relative_to(ROOT)), "composer_sha256": digest(source),
            "recreated_wav_sha256": digest(wav), "encoded_pcm_sha256": actual,
            "project_pcm_sha256": expected, "installed": link,
            "match": expected == actual and link["source_matches_cache"]
                     and len(link["packed"]) == 1
                     and all(v["cache_match"] for v in link["packed"].values()),
            "scope": "Reproducibility and installed media only. No rights determination."
        }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    result = review(parser.parse_args().folder)
    print(json.dumps(result, indent=2))
    raise SystemExit(0 if result["match"] else 1)
