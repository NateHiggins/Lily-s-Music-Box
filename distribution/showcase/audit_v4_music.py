"""Match local MP4 evidence to V4 music and cover sources. Never exports media."""
import argparse
import hashlib
import json
import subprocess
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
RATE = 4000


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def decode(path, video=False):
    options = (["-an", "-frames:v", "1", "-vf", "scale=64:64", "-pix_fmt", "rgb24", "-f", "rawvideo"]
               if video else ["-vn", "-ac", "1", "-ar", str(RATE), "-f", "f32le"])
    data = subprocess.check_output(["ffmpeg", "-nostdin", "-v", "error", "-threads", "1",
                                    "-i", str(path), *options, "pipe:1"])
    return np.frombuffer(data, dtype=np.uint8 if video else "<f4").astype(float)


def similarity(a, b):
    # Estimate a constant codec delay on a two-second excerpt, then compare the whole track.
    n = min(len(a), len(b))
    if n < RATE * 5:
        return 0., 0
    i = n // 3
    lag = int(np.argmax(np.correlate(a[i-RATE:i+3*RATE], b[i:i+2*RATE], "valid"))) - RATE
    a, b = a[max(lag, 0):], b[max(-lag, 0):]
    n = min(len(a), len(b))
    x, y = a[:n], b[:n]
    norm = np.sqrt(np.sum(x*x) * np.sum(y*y))
    return round(float(np.sum(x*y) / norm), 5) if norm else 0., lag


def signature(samples):
    # Track timing of changes in 32 frequency bands. Robust to changes in gain and codec phase.
    frames = samples[:len(samples) // 512 * 512].reshape(-1, 512)
    spectrum = np.abs(np.fft.rfft(frames * np.hanning(512), axis=1)[:, 1:])
    bands = spectrum.reshape(len(frames), 32, 8).mean(axis=2)
    return np.diff(np.log1p(bands * 100), axis=0)


def rhythm(a, b):
    n = min(len(a), len(b)) // 512 * 512
    if n < RATE * 5:
        return 0., 0.
    x, y = signature(a[:n]), signature(b[:n])
    norm = np.sqrt(np.sum(x*x) * np.sum(y*y))
    if not norm:
        return 0., 0.
    def score(delay):
        return round(float(np.sum(x * np.roll(y, delay, axis=0)) / norm), 5)
    return score(0), max(score(d) for d in (7, 21, 43, 79))


def in_payload(path, imports):
    key = path.relative_to(ROOT / "game").as_posix()
    item = imports.get(key + ".import", imports.get(key, {}))
    if item.get("source_sha256") != sha(path):
        return False
    return bool(item.get("direct_match") or
                (item.get("source_matches_cache") and item["packed"]
                 and all(asset["cache_match"] for asset in item["packed"].values())))


def review(track, installed, imports):
    audio = ROOT / track["shipped"]
    src = ROOT / track["source_file"].split(" (")[0]
    cover = ROOT / "game/assets/audio/music/covers" / (audio.stem + ".webp")
    row = dict(track=track["shipped"], installed_audio_matches=installed["source_matches_record"],
               source=track["source_file"], record=track["record"], use=track["use"], matched=False)
    if not src.is_file() or not audio.is_file() or not cover.is_file():
        row["missing"] = [key for key, path in (("source", src), ("audio", audio), ("cover", cover))
                          if not path.is_file()]
        return row
    row.update(source_sha256=sha(src), audio_sha256=sha(audio), cover_sha256=sha(cover))
    row["hashes_match"] = (row["source_sha256"] == track["source_sha256"].lower()
                           and row["audio_sha256"] == track["shipped_sha256"].lower())
    row["installed_audio_matches"] &= in_payload(audio, imports)
    row["installed_cover_matches"] = in_payload(cover, imports)
    a, b = decode(src), decode(audio)
    score, lag = similarity(a, b)
    sync, control = rhythm(a, b)
    row.update(spectral_sync=sync, shifted_control=control)
    diff = abs(len(a) - len(b)) / RATE
    err = float(np.mean(np.abs(decode(src, True) - decode(cover, True))))
    row.update(correlation=score, delay_samples=lag, duration_difference_s=diff, cover_mean_error=round(err, 3))
    row["matched"] = bool(row["hashes_match"] and row["installed_audio_matches"]
                          and row["installed_cover_matches"] and sync >= .9 and sync - control >= .5 and diff <= .25 and err <= 8)
    return row


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("payload_review", type=Path, help="JSON from audit_v4_payload.py")
    args = parser.parse_args()
    audit = json.loads(args.payload_review.read_text(encoding="utf-8-sig"))
    tracks = json.loads((ROOT / "art/audio/MUSIC_SOURCES.json").read_text(encoding="utf8"))["tracks"]
    rows = []
    for track in tracks:
        info = audit["music"][track["shipped"].removeprefix("game/")]
        if info["pack_entry"] and not track["record"]:
            rows.append(review(track, info, audit["import_evidence"]))
    print(json.dumps(dict(matches=sum(r["matched"] for r in rows), checked=len(rows), rows=rows,
                          limits="Media similarity only. Does not establish authorship, terms or permission."), indent=2))
    raise SystemExit(0 if rows and all(r["matched"] for r in rows) else 1)
