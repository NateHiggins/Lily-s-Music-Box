"""Object sounds for props that shared the five placeholder helper keys.

Lily's ruling audio_reuse_ceilings_20261201: give the spots their own sounds
before the demo is packaged. Each cut comes from a CC0 Freesound recording,
listed in game/assets/audio/freesound/ATTRIBUTION.md and kept as downloaded
(HQ preview) in the engine-ignored game/assets/audio/freesound/source/. This
recipe cuts each event, fades its ends, removes DC, and matches its loudness
to the placeholder it replaces, so the volume each prop already sets still
places it in the mix. Writes 48 kHz mono Ogg Vorbis to
game/assets/audio/freesound/processed/objects/. Never hand-edit those files;
rerun:

    python art/tools/build_object_audio.py [--ffmpeg PATH]

- clock_tick      one beat of an old pendulum clock (every clock)
- book_tap        a heavy book set against its neighbours (bookcases)
- paper_rustle    letters handled (the dead-letters desk)
- switch_click    a desk lamp's switch (table and floor lamps)
- radiator_knock  a cast-iron radiator struck (steam hammer in the sections)
- key_clink       a ring of keys caught on its hook (the tour key guard)
- toaster_pop     a toaster letting its slices go
- latch_click     a door latch catching (door checks)
- fridge_hum_loop a refrigerator's compressor running (seamless loop)
- glass_slide     glass drawn along its grooves (mail chute front)
"""
from pathlib import Path
import argparse
import os
import subprocess
import tempfile
import wave
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "game/assets/audio/freesound/source"
PLACEHOLDERS = ROOT / "game/assets/audio/freesound/processed/mechanical"
OUT = ROOT / "game/assets/audio/freesound/processed/objects"
RATE = 48000

# key: (source, start s, end s, fade in s, fade out s, placeholder it replaces, match)
# match "peak" for transients, "rms" for the loop.
CUTS = {
    "clock_tick": ("657255__tom_kaszuba__old-clock-pendulum.mp3", 0.32, 0.50, 0.004, 0.06, "metal_tick", "peak"),
    "book_tap": ("648959__ienba__heavy-book.mp3", 0.06, 0.70, 0.003, 0.20, "metal_tick", "peak"),
    "paper_rustle": ("181774__keweldog__rustling-paper.mp3", 1.10, 1.75, 0.03, 0.20, "metal_tick", "peak"),
    "switch_click": ("395125__jsbarrett__desk-lamp-switch.mp3", 0.04, 0.34, 0.002, 0.08, "metal_tick", "peak"),
    "radiator_knock": ("104370__rutgermuller__metal-radiator-tapped.mp3", 0.26, 0.545, 0.002, 0.12, "pipe_knock", "peak"),
    "key_clink": ("443957__anational__keys-ring-catch.mp3", 0.38, 0.97, 0.003, 0.20, "pipe_knock", "peak"),
    "toaster_pop": ("164557__deleted_user_2104797__toaster-pop-1.mp3", 0.25, 1.21, 0.003, 0.30, "appliance_pop", "peak"),
    "latch_click": ("125297__alienistcog__hospital-door-latch.mp3", 0.44, 1.20, 0.002, 0.25, "appliance_pop", "peak"),
    "fridge_hum_loop": ("353797__ironlink15__humming-sound-effect-from-fridge.mp3", 0.50, 11.0, 0.0, 0.0, "mechanical_hum_loop", "rms"),
    "glass_slide": ("630007__trexlasso__sliding-on-glass.mp3", 0.25, 0.94, 0.01, 0.15, "timber_creak", "peak"),
}
LOOP_CROSSFADE = 0.5


def decode(ffmpeg, path, highpass=0):
    # A high-pass takes out handling thumps and table rumble below the object.
    filters = ["-af", f"highpass=f={highpass}"] if highpass else []
    raw = subprocess.run([ffmpeg, "-v", "error", "-i", str(path), *filters, "-ac", "1", "-ar", str(RATE),
                          "-f", "s16le", "-"], check=True, capture_output=True).stdout
    return np.frombuffer(raw, "<i2").astype(np.float64) / 32768.0


def level(signal, match):
    return float(np.max(np.abs(signal))) if match == "peak" else float(np.sqrt(np.mean(signal ** 2)))


def cut(signal, start, end, fade_in, fade_out):
    piece = signal[int(start * RATE):int(end * RATE)].copy()
    piece -= piece.mean()
    if fade_in > 0:
        a = max(1, int(fade_in * RATE))
        piece[:a] *= np.linspace(0, 1, a)
    if fade_out > 0:
        b = max(1, int(fade_out * RATE))
        piece[-b:] *= np.linspace(1, 0, b)
    return piece


def seamless(piece):
    # The tail fades into the head, so the loop point joins two stretches of
    # the same running compressor rather than a cut.
    n = int(LOOP_CROSSFADE * RATE)
    ramp = np.linspace(0, 1, n)
    head = piece[:n] * ramp + piece[-n:] * (1 - ramp)
    return np.concatenate([head, piece[n:-n]])


def write_ogg(ffmpeg, name, signal):
    OUT.mkdir(parents=True, exist_ok=True)
    clipped = np.clip(signal, -1.0, 1.0)
    with tempfile.TemporaryDirectory() as scratch:
        wav = Path(scratch) / f"{name}.wav"
        with wave.open(str(wav), "wb") as handle:
            handle.setnchannels(1)
            handle.setsampwidth(2)
            handle.setframerate(RATE)
            handle.writeframes((clipped * 32767).astype("<i2").tobytes())
        subprocess.run([ffmpeg, "-v", "error", "-y", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "5",
                        "-map_metadata", "-1", "-fflags", "+bitexact", str(OUT / f"{name}.ogg")], check=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--ffmpeg", default=os.environ.get("FFMPEG", "ffmpeg"))
    args = parser.parse_args()
    for name, (source, start, end, fade_in, fade_out, placeholder, match) in CUTS.items():
        piece = cut(decode(args.ffmpeg, SOURCE / source, 25 if name.endswith("_loop") else 90), start, end, fade_in, fade_out)
        if name.endswith("_loop"):
            piece = seamless(piece)
        target = level(decode(args.ffmpeg, PLACEHOLDERS / f"{placeholder}.ogg"), match)
        piece *= target / max(level(piece, match), 1e-9)
        write_ogg(args.ffmpeg, name, piece)
        print(f"{name}: {len(piece) / RATE:.2f} s, {match} matched to {placeholder} ({target:.4f})")


if __name__ == "__main__":
    main()
