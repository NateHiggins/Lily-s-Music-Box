"""Build the Harukiya show's beat and loudness map from the shipped song.

The trio and the listeners move with the music; the game reads this file
instead of analysing audio at runtime. Needs ffmpeg and numpy.

    python tools/build_harukiya_show_feel.py            # write the data file
    python tools/build_harukiya_show_feel.py --check    # fail if it is stale
"""
import argparse
import hashlib
import json
import subprocess
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SONG = ROOT / "game/assets/audio/music/title/pull_up_a_chair.ogg"
OUT = ROOT / "game/data/orison_v2/harukiya_show_feel.json"
RATE = 22050
HOP = 256
WINDOW = 1024
BPM = 66.5  # strongest spectral-flux autocorrelation peak between 55 and 150


def decode() -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(SONG), "-ac", "1", "-ar", str(RATE),
                          "-f", "f32le", "-"], check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.float32)


def onset_strength(x: np.ndarray) -> np.ndarray:
    frames = np.lib.stride_tricks.sliding_window_view(x, WINDOW)[::HOP] * np.hanning(WINDOW)
    spectrum = np.log1p(10.0 * np.abs(np.fft.rfft(frames, axis=1)))
    flux = np.concatenate([[0.0], np.maximum(0.0, np.diff(spectrum, axis=0)).sum(1)])
    second = int(RATE / HOP)
    return np.maximum(flux - np.convolve(flux, np.ones(second) / second, "same"), 0.0)


def track(flux: np.ndarray) -> np.ndarray:
    """Dynamic-programming beat tracker held close to one tempo."""
    period = 60.0 / BPM * RATE / HOP
    tight = flux.std() * 400.0
    score = flux.copy()
    back = -np.ones(len(flux), int)
    for t in range(len(flux)):
        lo, hi = max(int(t - 2 * period), 0), int(t - period / 2)
        if hi <= lo:
            continue
        c = np.arange(lo, hi)
        value = score[c] - tight * np.log((t - c) / period) ** 2
        k = int(np.argmax(value))
        score[t] += value[k]
        back[t] = c[k]
    tail = int(period * 2)
    t = int(np.argmax(score[-tail:])) + len(flux) - tail
    beats = []
    while t >= 0:
        beats.append(t)
        t = back[t]
    return np.array(beats[::-1]) * HOP / RATE


def build() -> dict:
    x = decode()
    beats = track(onset_strength(x))
    energy = []
    for a, b in zip(beats, np.append(beats[1:], len(x) / RATE)):
        part = x[int(a * RATE):int(b * RATE)]
        energy.append(float(np.sqrt(np.mean(part ** 2))) if len(part) else 0.0)
    db = 20.0 * np.log10(np.maximum(np.array(energy), 1e-6))
    lo, hi = np.percentile(db, 8), np.percentile(db, 96)
    level = np.clip((db - lo) / max(hi - lo, 1e-6), 0.0, 1.0)
    # A sung phrase swells over bars, not beats.
    level = np.convolve(np.pad(level, 2, mode="edge"), np.ones(5) / 5, "valid")
    return {
        "schema_version": 1,
        "song": "res://assets/audio/music/title/pull_up_a_chair.ogg",
        "song_sha256": hashlib.sha256(SONG.read_bytes()).hexdigest(),
        "bpm": BPM,
        "beats_per_bar": 4,
        "beats": [round(float(v), 3) for v in beats],
        "energy": [round(float(v), 3) for v in level],
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    data = build()
    text = json.dumps(data, indent=1) + "\n"
    if args.check:
        ok = OUT.exists() and OUT.read_text(encoding="utf-8").replace("\r\n", "\n") == text
        print("feel map current" if ok else "feel map stale: rerun tools/build_harukiya_show_feel.py")
        return 0 if ok else 1
    OUT.write_text(text, encoding="utf-8", newline="\n")
    print(f"{OUT.relative_to(ROOT)}: {len(data['beats'])} beats")
    return 0


if __name__ == "__main__":
    sys.exit(main())
