"""Original VoiceDesign reads for Negative 215. Run with the offline devkit voice venv.
No recordings, transcripts for conditioning, cloned voices or remote services.
"""
import argparse
import os
from pathlib import Path
import subprocess
import sys
from time import monotonic

os.environ.update(CUDA_VISIBLE_DEVICES="", HF_HUB_OFFLINE="1", TRANSFORMERS_OFFLINE="1",
                  HF_HUB_DISABLE_TELEMETRY="1", TOKENIZERS_PARALLELISM="false",
                  OMP_NUM_THREADS="7", MKL_NUM_THREADS="7")
sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT / "game/showcase/v4/negative"
sys.path.insert(0, str(ROOT / "art/tools"))
from render_vantry_scope import CABINET, MODEL, PROMPT, SEED, Qwen3TTSModel, torch
import numpy as np

HOST = ("An original English-speaking adult male character, the host of a 1920s "
        "amusement ride. A warm American salesman in his thirties, light clear baritone, "
        "urbane and affable with a slight catch of anxiety under his courteous smile. "
        "Keep the diction crisp, conversational and neatly paced. Speak with gentle "
        "precision to one passenger. Close dry studio recording, no effects.")
BIRD = ("An original English-speaking adult woman, a little ink bird talking on a train. "
        "Warm, bright and feather-light upper register, understated American delivery. "
        "Speak quietly and kindly to the passenger next to you. A small hesitation "
        "before the final sentence. Clean natural close studio sound, no effects.")
LINES = {
    "vantry1": (PROMPT, "I was watching your hands."),
    "vantry2": (PROMPT, "You never let go of the camera."),
    "bird": (BIRD, "Would you mind taking one of us? Before they do."),
    "price": (HOST, "The print is yours. We keep the negative."),
    "host1": (HOST, "Good evening. You’re in the care of the Company Man."),
    "host2": (HOST, "Each of my features was contributed by a member of staff."),
    "host3": (HOST, "I understand they were delighted."),
    "corridor1": (HOST, "If you would be so kind as to forget this corridor."),
    "corridor2": (HOST, "I have to come through it every night."),
    "mirror_line": (HOST, "A little to your left, please. We’d like to keep the whole of you on file."),
    "improv_line": (HOST, "Our artists are trained to remove the slightest imperfection."),
    "freedom_line": (HOST, "That part isn’t on the record."),
    "portrait_line": (HOST, "Eleven clerks for the company file. Hold, please."),
}


# Each actor reads a continuous page so the voice and room carry between shots.
# Durations from the original rehearsal constrain cuts to nearby breaths.
TAKES = [
    [("vantry1", 1.52), ("vantry2", 2.16)],
    [("bird", 3.20)],
    [("host1", 3.28), ("host2", 3.2), ("host3", 1.76),
     ("improv_line", 3.52), ("freedom_line", 1.76), ("portrait_line", 3.04),
     ("corridor1", 2.48), ("corridor2", 1.84), ("price", 2.40), ("mirror_line", 4.4)]
]


def breathe(audio, rate, roles):
    frame = rate // 100
    data = audio[:len(audio)//frame*frame].reshape(-1,frame)
    rms = np.sqrt(np.mean(data**2, axis=1))
    quiet = np.flatnonzero(np.diff(np.r_[0, (rms < rms.max()*.027).astype(int), 0]))
    pauses = [(int((a+b)/2), b-a) for a,b in quiet.reshape(-1,2) if b-a > 4]
    print("Breaths", pauses, flush=True)
    if len(roles)==1:
        return [0,len(audio)]
    # Find the least abrupt set of edit points consistent with speaking rate.
    scale = len(rms)/sum(d for _,d in roles)
    choices = {0:(0., [])}
    for index, (_,dur) in enumerate(roles):
        best = {}
        for point,length in (pauses if index+1<len(roles) else [(len(rms), 99)]):
            for last,(cost,marks) in choices.items():
                ratio = (point-last)/(dur*scale)
                if not .42 < ratio < 1.95:
                    continue
                penalty = 12*np.log(ratio)**2 + max(0., .26-length*.01)*6
                if point not in best or best[point][0] > cost+penalty:
                    best[point] = cost+penalty, marks+[int(point)]
        choices = best
    middle = choices[len(rms)][1][:-1]
    return [0] + [x*frame for x in middle] + [len(audio)]


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--id", action="append", choices=list(LINES))
    cli.add_argument("--replace", action="store_true")
    args = cli.parse_args()
    script = (ROOT / "game/showcase/v4/negative.gd").read_text(encoding="utf-8")
    start = monotonic()
    torch.set_num_threads(7)
    torch.set_num_interop_threads(1)
    model = None
    for page in TAKES:
        def wanted(key):
            return ((not args.id or key in args.id) and
                    (args.replace or not (DEST / (key+".ogg")).exists()))
        if not any(wanted(k) for k,_ in page):
            continue
        prompt = LINES[page[0][0]][0]
        text = "\n\n".join(LINES[k][1] for k,_ in page)
        assert all(LINES[k][1] in script and LINES[k][0]==prompt for k,_ in page)
        if model is None:
            model = Qwen3TTSModel.from_pretrained(str(MODEL), device_map="cpu",
                dtype=torch.float32, attn_implementation="sdpa")
        print("Reading", page, round(monotonic()-start, 1), flush=True)
        torch.manual_seed(SEED)
        with torch.inference_mode():
            takes, rate = model.generate_voice_design(text=text, instruct=prompt,
                language="English", max_new_tokens=630)
        data = np.asarray(takes[0], dtype="<f4")
        assert np.isfinite(data).all() and data.std() > .0001
        marks = breathe(data, rate, page)
        for (key,_), low, high in zip(page,marks,marks[1:]):
            if not wanted(key):
                continue
            output = DEST / (key + ".ogg")
            line = data[low:high].copy()
            edge = rate//200
            line[:edge] *= np.linspace(0,1,edge)
            line[-edge:] *= np.linspace(1,0,edge)
            encoded = subprocess.check_output(["ffmpeg", "-v", "error", "-f", "f32le", "-ar",
                str(rate), "-ac", "1", "-i", "pipe:0", "-af", CABINET, "-ar", "24000", "-ac",
                "1", "-c:a", "libvorbis", "-q:a", "5", "-f", "ogg", "pipe:1"], input=line.tobytes())
            assert encoded.startswith(b"OggS")
            output.write_bytes(encoded)
            print("Wrote", key, round(len(line)/rate,3), round(monotonic()-start,1), flush=True)


if __name__ == "__main__":
    main()
