"""Bake authored Harukiya conversations using the approved cast and Flat 4B Vantry."""
import argparse
import gc
import json
import re
import subprocess
from pathlib import Path

from render_vantry_scope import CABINET, MODEL, PROMPT, ROOT, SEED, SHOWCASE, digest
import soundfile
import torch
from qwen_tts import Qwen3TTSModel

CAST_MODEL = MODEL.parent / "Qwen3-TTS-12Hz-1.7B-Base"
PATRON_FILTER = "highpass=f=70,loudnorm=I=-19:TP=-2:LRA=9"
SELECTED_SEEDS = {}


def render_group(rows, vantry, opts, profiles):
    model_dir = MODEL if vantry else CAST_MODEL
    model = None
    prompts = {}
    for row in rows:
        key, text = row["id"], row["text"]
        if not re.fullmatch("[a-z][a-z0-9_]*", key):
            raise ValueError(f"Invalid line ID {key}")
        settings = dict(id=key, text=text, speaker=row["speaker"], model=model_dir.name)
        if vantry:
            seed = SEED
            settings.update(instruction=PROMPT, treatment=CABINET)
        else:
            resident = row["resident"]
            profile = profiles[resident]
            ref = profile["reference"]
            reference = opts.references / ref["file"]
            if digest(reference) != ref["sha256"]:
                raise ValueError(f"{resident}: approved reference hash differs")
            seed = profile["seed"]
            settings.update(reference_sha256=ref["sha256"], reference_text=ref["text"],
                            resident=resident, treatment=PATRON_FILTER)
        seed = opts.seed if opts.seed is not None else SELECTED_SEEDS.get(key, seed)
        settings["seed"] = seed
        receipt = opts.takes / f"{key}.json"
        output = opts.output / f"{key}.ogg"
        prior = json.loads(receipt.read_bytes()) if receipt.exists() else {}
        if output.exists() and prior.get("settings") == settings and prior["ogg_sha256"] == digest(output):
            continue
        if model is None:
            model = Qwen3TTSModel.from_pretrained(str(model_dir), device_map="cpu",
                                                  dtype=torch.float32, attn_implementation="sdpa")
        torch.manual_seed(seed)
        with torch.inference_mode():
            if vantry:
                wavs, rate = model.generate_voice_design(text=text, instruct=PROMPT, language="English",
                                                         max_new_tokens=260)
            else:
                if resident not in prompts:
                    prompts[resident] = model.create_voice_clone_prompt(ref_audio=str(reference),
                                                                        ref_text=ref["text"])
                wavs, rate = model.generate_voice_clone(text=text, language="English",
                                                        voice_clone_prompt=prompts[resident],
                                                        max_new_tokens=260)
        # Keep raw takes in private working storage; only Vorbis is shipped.
        dry = opts.takes / f"{key}-{seed}.wav"
        soundfile.write(dry, wavs[0], rate)
        tmp = output.with_suffix(".tmp.ogg")
        subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", str(dry),
                        "-af", settings["treatment"], "-ar", "24000", "-ac", "1",
                        "-c:a", "libvorbis", "-q:a", "5", str(tmp)], check=True)
        tmp.replace(output)
        info = dict(settings=settings, dry=dry.name, dry_sha256=digest(dry), ogg_sha256=digest(output),
                    seconds=round(len(wavs[0]) / rate, 3), sample_rate=rate)
        receipt.write_text(json.dumps(info, indent=2), encoding="utf-8")
        print(key, info["seconds"], flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path, default=SHOWCASE / "patron_vantry_lines.json")
    parser.add_argument("--references", type=Path, required=True, help="Approved cast reference WAV directory")
    parser.add_argument("--takes", type=Path, required=True, help="Private dry takes and receipts directory")
    parser.add_argument("--output", type=Path, default=SHOWCASE / "bar_voice")
    parser.add_argument("--id", action="append")
    parser.add_argument("--seed", type=int)
    opts = parser.parse_args()
    for directory in (opts.output, opts.takes):
        directory.mkdir(parents=True, exist_ok=True)
    profiles = {p["id"]: p for p in json.loads((ROOT / "game/data/voice/voice_profiles.json").read_bytes())["profiles"]}
    catalogue = json.loads(opts.manifest.read_bytes())["lines"]
    by_id = {row["id"]: row for row in catalogue}
    if len(catalogue) != len(by_id):
        raise ValueError("Duplicate bar dialogue ID")
    rows = [by_id[key] for key in opts.id] if opts.id else catalogue
    torch.set_num_threads(5)
    torch.set_num_interop_threads(1)
    for vantry in (False, True):
        render_group([row for row in rows if (row["speaker"] == "Vantry") == vantry], vantry, opts, profiles)
        gc.collect()


if __name__ == "__main__":
    main()
