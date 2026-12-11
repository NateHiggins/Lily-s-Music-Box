"""Bake the authored telescope lines with Vantry's Flat 4B operator voice on CPU."""
import argparse
import hashlib
import json
import os
import re
import subprocess
from pathlib import Path

os.environ.update(CUDA_VISIBLE_DEVICES="", HF_HUB_OFFLINE="1", TOKENIZERS_PARALLELISM="false",
                  OMP_NUM_THREADS="5", MKL_NUM_THREADS="5")

import soundfile
import torch
from qwen_tts import Qwen3TTSModel

ROOT = Path(__file__).resolve().parents[2]
SHOWCASE = ROOT / "game/showcase"
MODEL = Path("C:/devkit/voice/models/Qwen3-TTS-12Hz-1.7B-VoiceDesign")
SEED = 51442
SELECTED_SEEDS = {"orison_roof_fan": 51443, "aldebaran": 51445}
# The actor's pronunciation sheet affects only its reading, never the displayed line.
PRONUNCIATIONS = {"spica": ("Spica.", "Spy-kuh."), "procyon": ("Procyon.", "Pro-see-on.")}

PROMPT = (
    "An original English-speaking adult male character, a small 1920s switchboard attendant who "
    "has just learned these three things to say. His unforced low-middle register has a round, "
    "soft-edged vowel tone and an understated American delivery.  Speak with gently matter-of-fact "
    "courtesy, as though answering a call. Quiet, precise consonants. Conversational close-mic level, "
    "clean dry recording. Relaxed consonants, steady air, no exaggerated announcer voice, "
    "no effects or mechanical imitation."
)
# The final mix of Flat 4B applied this treatment to the clean contact lines.
CABINET = ("highpass=f=170,lowpass=f=5000,equalizer=f=1270:t=q:w=1.2:g=2.1,"
           "acompressor=threshold=0.1:ratio=2.6:attack=8:release=90,"
           "loudnorm=I=-19:TP=-2:LRA=9")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--takes", required=True, type=Path, help="Private work folder for dry takes and receipts")
    args.add_argument("--model", type=Path, default=MODEL)
    args.add_argument("--output", type=Path, default=SHOWCASE / "scope_voice", help="Output clips, or a private audition folder")
    args.add_argument("--id", action="append", help="Render only these line IDs")
    args.add_argument("--seed", type=int, help="Audition a different deterministic reading")
    opts = args.parse_args()
    catalogue = json.loads((SHOWCASE / "scope_lines.json").read_text(encoding="utf-8"))
    line_ids = opts.id or list(catalogue)
    opts.takes.mkdir(parents=True, exist_ok=True)
    output_dir = opts.output
    output_dir.mkdir(parents=True, exist_ok=True)
    torch.set_num_threads(5)
    torch.set_num_interop_threads(1)
    model = None
    for key in line_ids:
        if not re.fullmatch("[a-z][a-z0-9_]*", key):
            raise ValueError(f"Invalid telescope line ID: {key}")
        text = catalogue[key]
        seed = opts.seed if opts.seed is not None else SELECTED_SEEDS.get(key, SEED)
        spoken = text
        if key in PRONUNCIATIONS:
            spelling, reading = PRONUNCIATIONS[key]
            spoken = text.replace(spelling, reading, 1)
        settings = dict(id=key, text=text, model=opts.model.name, seed=seed, instruction=PROMPT,
                        treatment=CABINET)
        if spoken != text:
            settings["spoken"] = spoken
        receipt = opts.takes / f"{key}.json"
        output = output_dir / f"{key}.ogg"
        prior = json.loads(receipt.read_bytes()) if receipt.exists() else {}
        if output.exists() and prior.get("settings") == settings and prior.get("ogg_sha256") == digest(output):
            continue
        if model is None:
            model = Qwen3TTSModel.from_pretrained(str(opts.model), device_map="cpu", dtype=torch.float32,
                                                   attn_implementation="sdpa")
        torch.manual_seed(seed)
        with torch.inference_mode():
            takes, rate = model.generate_voice_design(text=spoken, instruct=PROMPT, language="English",
                                                     max_new_tokens=230)
        dry = opts.takes / f"{key}-{seed}-{hashlib.sha256(spoken.encode()).hexdigest()[:10]}.wav"
        soundfile.write(dry, takes[0], rate)
        encoded = output.with_suffix(".tmp.ogg")
        subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", str(dry), "-af", CABINET,
                        "-ar", "24000", "-ac", "1", "-c:a", "libvorbis", "-q:a", "5",
                        str(encoded)], check=True)
        encoded.replace(output)
        info = dict(settings=settings, dry=dry.name, dry_sha256=digest(dry), ogg_sha256=digest(output),
                    sample_rate=rate, seconds=round(len(takes[0]) / rate, 3))
        receipt.write_text(json.dumps(info, indent=2), encoding="utf-8")
        print(key, info["seconds"], flush=True)


if __name__ == "__main__":
    main()
