"""Offline CPU booth. kokoro-onnx 0.4.9, model-files-v1.0, ffmpeg with libvorbis."""
import json
import os
import subprocess
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[2] / "game/showcase"
RATE = 24000


def encode(path, samples, pitch=1., loud=-18):
    chain = (f"asetrate={round(RATE*pitch)},aresample=24000,highpass=f=90,"
             f"lowpass=f=8200,loudnorm=I={loud}:TP=-3:LRA=8")
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar",
                    str(RATE), "-ac", "1", "-i", "-", "-af", chain, "-ar", str(RATE),
                    "-c:a", "libvorbis", "-q:a", "4", str(path)],
                   input=np.asarray(samples, dtype="<f4").tobytes(), check=True)
    wave, rate = sf.read(path)
    assert rate == RATE and .25 < len(wave)/rate < 8 and .008 < abs(wave).max() < .97, path


def foley(i, kind):
    # A little live pit orchestra. Individual tunings and patterns by seat.
    rng = np.random.default_rng(i)
    out = np.zeros(int(.74 * RATE))
    pitch, end, decay, noise, rhythm = {
        "whistle": (960, 1690, 8, .02, [0,.14]),
        "trill": (1220, 1390, 19, 0, [0,.06,.12,.2]),
        "brush": (170, 83, 18, .85, [0,.18]),
        "spring": (170, 810, 7, .01, [0]),
        "bass": (201, 110, 8, .01, [0,.2]),
        "plop": (390, 1310, 24, .01, [0,.16,.23]),
        "thud": (156, 68, 11, .17, [0,.28]),
        "scratch": (540, 230, 30, .58, [0,.06,.15,.21]),
        "brick": (580, 523, 38, .46, [0,.11]),
        "snip": (1120, 740, 53, .72, [0,.09,.24]),
        "heels": (660, 452, 35, .32, [0,.09,.26,.33]),
        "tin": (924, 916, 12, .03, [0,.12]),
        "pop": (900, 200, 26, .09, [0,.22]),
        "tick": (1440, 1330, 63, .35, [0,.23]),
        "bell": (782, 782, 7, 0, [0,.125]),
        "bones": (630, 560, 39, .14, [0,.055,.14,.18,.29]),
        "piano": (392, 392, 8, 0, [0,.085,.17,.255]),
    }[kind]
    for j, offset in enumerate(rhythm):
        tail = out[int(offset*RATE):]
        t = np.arange(len(tail))/RATE
        hz = (end + (pitch-end)*np.exp(-14*t)) * 2**(((i*7)%13-6)/12)
        if kind == "spring":
            hz *= 1 + .6*np.sin(65*t)*np.exp(-6*t)
        phase = np.cumsum(hz) * 2*np.pi/RATE * [1,1.25,1.5,2,1.5][j]
        ratio = 2.72 if kind in ("tin","bell","bones","brick") else 2.
        tone = np.sin(phase) + .32*np.sin(ratio*phase)
        dust = np.convolve(rng.normal(size=len(t)), np.ones(6)/3, mode="same")
        tail += ((1-noise)*tone + noise*dust)*np.exp(-decay*t)*np.minimum(1,t*800)
    return out * np.minimum(1, np.arange(len(out))[::-1]/500)


def envelope():
    rows = {}
    for path in sorted((ROOT/"quarter_voice").glob("*.ogg")):
        if path.stem.endswith("_cue"):
            continue
        data, rate = sf.read(path)
        assert rate == RATE
        block = RATE // 12
        rms = np.sqrt(np.mean(np.pad(data, (0, -len(data) % block)).reshape(-1, block)**2, axis=1))
        rows[path.stem] = "".join(format(x, "x") for x in np.clip(
            np.rint(15 * rms / max(.01, np.percentile(rms, 94))), 0, 15).astype(int))
    assert len(rows) == 135
    (ROOT/"quarter_lips.json").write_text(json.dumps(rows, indent=2)+"\n")


def main(booth):
    from kokoro_onnx import Kokoro

    os.environ["ONNX_PROVIDER"] = "CPUExecutionProvider"
    model = Kokoro(str(booth/"kokoro-v1.0.onnx"), str(booth/"voices-v1.0.bin"))
    dest = ROOT/"quarter_voice"
    dest.mkdir(exist_ok=True)
    for i, row in enumerate(json.loads((ROOT/"quarter_lines.json").read_bytes())):
        encode(dest/f"{i}_cue.ogg", foley(i, row["cue"]), loud=-26)
        for j, line in enumerate(row["lines"]):
            voice = row["voice"]
            take, rate = model.create(line, voice=voice, speed=row["speed"],
                                      lang="en-gb" if voice.startswith("b") else "en-us")
            assert rate == RATE
            encode(dest/f"{i}_{j}.ogg", take, row["pitch"])
        print(i, row["name"], flush=True)


if __name__ == "__main__":
    if sys.argv[1] != "--lips":
        main(Path(sys.argv[1]))
    envelope()
