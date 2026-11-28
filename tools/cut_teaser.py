"""Cut the "Pull Up a Chair" teaser from a captured take.

The take is game/film/teaser_pull_up_a_chair.tscn's PNG frames (24 fps, film
time == song time). The song is laid under them from its first sample, so the
stage cast's mouths and hands stay on the record. All lettering is authored
here and drawn as ink on manila to match the comic world; nothing is generated.

    python tools/cut_teaser.py --take <dir with frame_00000.png ...> --out <dir>

Writes teaser.mp4, teaser.srt (the cards as text), contact_sheet.png and
cut_teaser.json (inputs, hashes, timings) into --out.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
SONG = ROOT / "game/assets/audio/music/title/pull_up_a_chair.ogg"
SERIF = ROOT / "game/assets/fonts/eb_garamond/EBGaramond[wght].ttf"
ITALIC = ROOT / "game/assets/fonts/eb_garamond/EBGaramond-Italic[wght].ttf"
FPS = 24
W, H = 1920, 1080
INK = (24, 20, 16)
MANILA = (232, 218, 182)

# Lines over the moving shot: (text, start s, end s, italic). The second is
# Lily's own wording from her 2026-11-28 ruling on Adela's presence.
OVER = [
    ("Queens, 1929", 1.5, 6.0, False, False),
    ("The world is more real in her presence.", 37.0, 42.8, True, True),
]
# Cards after the shot: (lines, seconds). The credit follows the broadcast
# programme's own record of the performers.
CARDS = [
    ([("PLEASE STAY ON THE LINE", 112, False)], 6.0),
    ([("Pull Up a Chair", 64, True), ("Adela Voss and Lily, at the Harukiya", 40, False)], 5.0),
]
FADE_OUT = 3.0


def font(path, size):
    return ImageFont.truetype(str(path), size)


def caption(text, italic, top, path):
    """A plain ink-on-manila slip, low in frame, clear of faces."""
    image = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    face = font(ITALIC if italic else SERIF, 54)
    box = draw.textbbox((0, 0), text, font=face)
    tw, th = box[2] - box[0], box[3] - box[1]
    pad_x, pad_y = 38, 22
    x0 = (W - tw) // 2 - pad_x
    y0 = 110 if top else H - 150 - th - pad_y
    draw.rectangle([x0, y0, x0 + tw + 2 * pad_x, y0 + th + 2 * pad_y], fill=MANILA + (238,), outline=INK + (255,), width=4)
    draw.text((x0 + pad_x - box[0], y0 + pad_y - box[1]), text, font=face, fill=INK + (255,))
    image.save(path)


def card(lines, path):
    """A full manila card with an inked border and a halftone corner shade."""
    image = Image.new("RGB", (W, H), MANILA)
    draw = ImageDraw.Draw(image)
    for y in range(0, H, 14):
        for x in range(0, W, 14):
            shade = max(0.0, 1.0 - ((x / W) ** 2 + ((H - y) / H) ** 2) ** 0.5 * 1.15)
            r = 5.5 * shade
            if r > 0.6:
                draw.ellipse([x - r, y - r, x + r, y + r], fill=(206, 188, 146))
    draw.rectangle([46, 46, W - 47, H - 47], outline=INK, width=7)
    draw.rectangle([62, 62, W - 63, H - 63], outline=INK, width=2)
    faces = [font(ITALIC if italic else SERIF, size) for _, size, italic in lines]
    heights = []
    for (text, _, _), face in zip(lines, faces):
        box = draw.textbbox((0, 0), text, font=face)
        heights.append((box, box[3] - box[1]))
    gap = 36
    total = sum(h for _, h in heights) + gap * (len(lines) - 1)
    y = (H - total) // 2
    for (text, _, _), face, (box, h) in zip(lines, faces, heights):
        x = (W - (box[2] - box[0])) // 2 - box[0]
        draw.text((x, y - box[1]), text, font=face, fill=INK)
        y += h + gap
    image.save(path)


def sha(path):
    with open(path, "rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def srt_time(seconds):
    ms = round(seconds * 1000)
    return f"{ms // 3600000:02d}:{ms // 60000 % 60:02d}:{ms // 1000 % 60:02d},{ms % 1000:03d}"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--take", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--video", action="store_true",
                        help="full music video: the whole song, cards filling the end")
    args = parser.parse_args()
    frames = sorted(args.take.glob("frame_*.png")) or sorted(args.take.glob("frame_*.jpg"))
    ext = frames[0].suffix if frames else ".png"
    cards = CARDS
    fade_out = FADE_OUT
    if args.video:
        song_s = float(json.loads(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries",
            "format=duration", "-of", "json", str(SONG)]))["format"]["duration"])
        rest = song_s - len(frames) / FPS
        cards = [(CARDS[0][0], round(rest * 0.56, 3)), (CARDS[1][0], round(rest - round(rest * 0.56, 3), 4))]
        fade_out = 1.5
    if not frames or frames[0].stem != "frame_00000":
        raise SystemExit("take needs frame_00000.png onward")
    numbers = [int(p.stem.split("_")[1]) for p in frames]
    if numbers != list(range(len(frames))):
        raise SystemExit("take has a gap; capture every frame before cutting")
    shot_s = len(frames) / FPS
    args.out.mkdir(parents=True, exist_ok=True)
    work = args.out / "cards"
    work.mkdir(exist_ok=True)
    inputs = ["-framerate", str(FPS), "-i", str(args.take / ("frame_%05d" + ext))]
    chain = ["[0:v]format=rgba,setsar=1[v0]"]
    last = "v0"
    subtitles = []
    for i, (text, start, end, italic, top) in enumerate(OVER):
        path = work / f"over_{i}.png"
        caption(text, italic, top, path)
        inputs += ["-loop", "1", "-framerate", str(FPS), "-t", f"{shot_s:.3f}", "-i", str(path)]
        subtitles.append((start, end, text))
    # Input 0 is the take; each caption follows it in order.
    index = 1
    for i, (text, start, end, _, _) in enumerate(OVER):
        chain.append(f"[{index}:v]format=rgba,fade=t=in:st={start}:d=0.6:alpha=1,"
                     f"fade=t=out:st={end - 0.6}:d=0.6:alpha=1[c{i}]")
        chain.append(f"[{last}][c{i}]overlay=0:0:enable='between(t,{start},{end})'[o{i}]")
        last = f"o{i}"
        index += 1
    chain.append(f"[{last}]format=yuv420p[shot]")
    pieces = ["[shot]"]
    clock = shot_s
    for i, (lines, seconds) in enumerate(cards):
        path = work / f"card_{i}.png"
        card(lines, path)
        inputs += ["-loop", "1", "-framerate", str(FPS), "-t", f"{seconds:.3f}", "-i", str(path)]
        fade_in = "fade=t=in:st=0:d=0.5:color=0x181410" if i == 0 else "fade=t=in:st=0:d=0.6"
        tail = f",fade=t=out:st={seconds - 1.2}:d=1.2:color=0x181410" if i == len(cards) - 1 else ""
        chain.append(f"[{index}:v]setsar=1,{fade_in}{tail},format=yuv420p[k{i}]")
        pieces.append(f"[k{i}]")
        subtitles.append((clock, clock + seconds, " / ".join(t for t, _, _ in lines)))
        clock += seconds
        index += 1
    total = clock
    chain.append(f"{''.join(pieces)}concat=n={len(pieces)}:v=1:a=0[video]")
    inputs += ["-i", str(SONG)]
    chain.append(f"[{index}:a]atrim=0:{total:.4f},asetpts=PTS-STARTPTS,"
                 f"afade=t=out:st={total - fade_out:.4f}:d={fade_out},aresample=48000[audio]")
    movie = args.out / "teaser.mp4"
    command = ["ffmpeg", "-y", "-v", "error", *inputs, "-filter_complex", ";".join(chain),
               "-map", "[video]", "-map", "[audio]", "-r", str(FPS), "-c:v", "libx264", "-preset", "slow",
               "-crf", "17", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "224k", "-movflags", "+faststart",
               "-t", f"{total:.4f}", str(movie)]
    subprocess.run(command, check=True)
    with open(args.out / "teaser.srt", "w", encoding="utf-8") as srt:
        for n, (a, b, text) in enumerate(subtitles, 1):
            srt.write(f"{n}\n{srt_time(a)} --> {srt_time(b)}\n{text}\n\n")
    # Contact sheet: one frame every two seconds of the finished movie.
    sheet = args.out / "contact_sheet.png"
    columns = 6
    count = int(total // 2)
    rows = -(-count // columns)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(movie), "-vf",
                    f"fps=1/2,scale=384:-1,drawtext=fontfile='{SERIF.as_posix().replace(':', chr(92) + ':')}':"
                    "text='%{pts\\:hms}':x=8:y=8:fontsize=22:fontcolor=white:box=1:boxcolor=black@0.55,"
                    f"tile={columns}x{rows}:padding=6:margin=6:color=0x181410",
                    "-frames:v", "1", str(sheet)], check=True)
    probe = json.loads(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries",
        "format=duration:stream=codec_name,width,height,avg_frame_rate,nb_frames,sample_rate,channels",
        "-of", "json", str(movie)]))
    report = {"take": str(args.take), "take_frames": len(frames), "shot_seconds": shot_s,
              "first_frame_sha256": sha(frames[0]), "last_frame_sha256": sha(frames[-1]),
              "song": str(SONG.relative_to(ROOT)), "song_sha256": sha(SONG), "song_from_s": 0.0,
              "song_to_s": total, "over": OVER, "cards": cards, "total_seconds": total,
              "movie_sha256": sha(movie), "probe": probe}
    (args.out / "cut_teaser.json").write_text(json.dumps(report, indent=2))
    print(json.dumps({"movie": str(movie), "seconds": total, "sheet": str(sheet)}))


if __name__ == "__main__":
    main()
