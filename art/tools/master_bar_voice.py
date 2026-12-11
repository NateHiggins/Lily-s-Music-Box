"""Master frozen Harukiya performances for playback on interaction."""
import hashlib
import json
import subprocess
from pathlib import Path

import numpy as np

RATE = 24000
FRAME = RATE // 100
PROFILE = "interaction-v1"


def encode(dry, output, settings):
    raw = subprocess.check_output([
        "ffmpeg", "-nostdin", "-v", "error", "-i", str(dry), "-af", settings["treatment"],
        "-ar", str(RATE), "-ac", "1", "-f", "f32le", "-"
    ])
    samples = np.frombuffer(raw, "<f4").copy()
    frames = samples[:len(samples) // FRAME * FRAME].reshape(-1, FRAME)
    active = np.flatnonzero(np.mean(frames ** 2, axis=1) > 10 ** (-45 / 10))
    if not active.size:
        raise ValueError(f"No speech in {dry}")
    shift = 10 * FRAME if settings["speaker"] == "Vantry" else (10 - int(active[0])) * FRAME
    if shift > 0:
        samples = np.pad(samples, (shift, 0))
    elif shift < 0:
        samples = samples[-shift:]
    if settings["id"] == "peter_3":
        samples *= 10 ** (3 / 20)
        # Only the transient crest exceeds the headroom of this single-word take.
        ceiling = 10 ** (-1.5 / 20)
        knee = 0.79
        crest = np.abs(samples) > knee
        peak = np.abs(samples[crest])
        samples[crest] = np.sign(samples[crest]) * (knee + (ceiling - knee) * np.tanh((peak - knee) / (ceiling - knee)))
    if settings["id"] in {"lena_1", "juno_1"}:
        samples[-3 * FRAME:] *= np.linspace(1, 0, 3 * FRAME)
        samples = np.pad(samples, (0, 10 * FRAME))
    temp = output.with_suffix(".tmp.ogg")
    subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE),
                    "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", str(temp)],
                   input=samples.astype("<f4").tobytes(), check=True)
    temp.replace(output)
    return dict(profile=PROFILE, shift_samples=shift, seconds=round(len(samples) / RATE, 4))


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def american(text):
    return text.replace("storeys", "stories").replace("licence", "license").replace("recognise", "recognize")


def main():
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("manifest", "frozen-takes", "receipts", "output"):
        parser.add_argument("--" + arg, type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    args.receipts.mkdir(parents=True, exist_ok=True)
    for row in json.loads(args.manifest.read_bytes())["lines"]:
        key = row["id"]
        receipt = json.loads((args.frozen_takes / f"{key}.json").read_bytes())
        dry = args.frozen_takes / receipt["dry"]
        settings = receipt["settings"]
        if digest(dry) != receipt["dry_sha256"] or american(settings["text"]) != row["text"] or settings["speaker"] != row["speaker"]:
            raise ValueError(f"Frozen speaker, take or caption differs: {key}")
        settings["text"] = row["text"]
        clip = args.output / f"{key}.ogg"
        master = encode(dry, clip, settings)
        receipt.update(ogg_sha256=digest(clip), mastering=master, seconds=master["seconds"], dry=str(dry.resolve()))
        (args.receipts / f"{key}.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
