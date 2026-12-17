"""Link exact local masters to the game's encodes. No generator or rights inference."""
import argparse
import json
from pathlib import Path
import subprocess

import numpy as np
from audit_v4_payload import ROOT, digest

RATE = 8000


def mono(file):
    audio = subprocess.check_output([
        "ffmpeg", "-nostdin", "-v", "error", "-threads", "1", "-i", str(file),
        "-map", "0:a:0", "-vn", "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"
    ])
    return np.frombuffer(audio, dtype="<f4").astype(np.float64)


def compare(x, y):
    # Full-length unshifted comparison. Never score a short coincidental sample.
    n = min(len(x), len(y))
    if n < RATE or abs(len(x)-len(y)) > RATE // 4:
        return {"aligned": False, "lengths": [len(x), len(y)]}
    def similarity(a, b):
        scale = float(np.sqrt(np.sum(a*a)*np.sum(b*b)))
        return round(float(np.sum(a*b)) / scale, 6) if scale else 0.
    sections = [similarity(a, b) for a, b in zip(np.array_split(x[:n], 8), np.array_split(y[:n], 8))]
    score = similarity(x[:n], y[:n])
    # A mastered file can change phase and gain. Keep the waveform result
    # independent. Compare local spectral shapes to a one-second time shift.
    def spectra(signal):
        windows = signal[:n//400*400].reshape(-1, 400) * np.hanning(400)
        energy = np.abs(np.fft.rfft(windows, axis=1))[:, 2:]
        lengths = np.sqrt(np.sum(energy**2, axis=1, keepdims=True))
        return energy / np.maximum(lengths, 1e-9)
    a, b = spectra(x), spectra(y)
    aligned = np.sum(a*b, axis=1)
    control = np.sum(a*np.roll(b, 20, axis=0), axis=1)
    spectral = {"median": round(float(np.median(aligned)), 6),
                "p10": round(float(np.percentile(aligned, 10)), 6),
                "shifted_median": round(float(np.median(control)), 6),
                "frames": len(aligned)}
    return {"spectral": spectral, "aligned": score > .97 and min(sections) > .9, "correlation": score,
            "sections": sections, "lengths": [len(x), len(y)]}


def trace(track, originals):
    stream = ROOT / track["shipped"]
    row = {"id": track["id"], "use": track["use"], "record": track["record"],
           "stream_sha256": digest(stream), "source": None}
    row["stream_match"] = row["stream_sha256"] == track["shipped_sha256"].lower()
    if not track["source_sha256"]:
        return row
    name = Path(track["source_file"].split(" (")[0])
    options = [ROOT / name]
    if originals:
        options.append(originals / name.name)
    for file in options:
        if not file.is_file() or digest(file) != track["source_sha256"].lower():
            continue
        row["source"] = file.name
        row["source_sha256"] = digest(file)
        row["audio"] = compare(mono(file), mono(stream))
        break
    return row


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--originals", type=Path)
    args = parser.parse_args()
    source = ROOT / "art/audio/MUSIC_SOURCES.json"
    tracks = json.loads(source.read_text(encoding="utf8"))["tracks"]
    print(json.dumps({
        "scope": "Local hashes and full-length mono audio comparison. No evidence of account, prompt, licence, trailer rights or commercial clearance.",
        "rate": RATE, "catalogue": digest(source),
        "tracks": [trace(t, args.originals) for t in tracks],
    }, indent=2))
