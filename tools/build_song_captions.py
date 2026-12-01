"""Builds the timed lyric captions for "Pull Up a Chair" (Lily's ruling access_song_captions_20261201: full lyric
captions, timed to the vocals).

Words come only from art/audio/Pull_Up_A_Chair.lyrics.txt (supplied by Lily from her original prompt, 2026-12-01).
Timing comes only from the show score's mouth rows for Adela (game/data/orison_v2/harukiya_show_score.json).
Nothing is transcribed by ear and no boundary is invented:

- Rows less than PHRASE_GAP_S apart are one sung phrase; LINES_PER_PHRASE says how many lyric lines each carries.
- Inside a phrase, a silence of BREATH_S or more between mouth rows is a breath. When a phrase has exactly one breath
  for each boundary between its lines, every line gets its own breath group ("line").
- When it has fewer, which lines share a breath is not on record, so the phrase's lines are shown together for the
  whole phrase ("phrase block") and listed by --report for the owner to check by ear.

The build refuses if the phrase or line counts disagree with the plan.

    python tools/build_song_captions.py [--check] [--report]
"""
import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LYRICS = ROOT / "art/audio/Pull_Up_A_Chair.lyrics.txt"
SCORE = ROOT / "game/data/orison_v2/harukiya_show_score.json"
OUT = ROOT / "game/data/song_captions/pull_up_a_chair.json"
# How each cue was fitted, with its sources: the record for review, kept beside the lyrics (the game reads only OUT).
FIT = ROOT / "art/audio/Pull_Up_A_Chair.captions_fit.json"
PHRASE_GAP_S = 0.8
BREATH_S = 0.3
# Verse (1, 1, 2), three four-line refrains, the fourth refrain (1, 1, 2), then after the piano solo the reprise,
# one line a phrase: 24 lines in 13 phrases.
LINES_PER_PHRASE = [1, 1, 2, 4, 4, 4, 1, 1, 2, 1, 1, 1, 1]
# A caption stays up this long after its last sung syllable, unless the next one starts sooner.
TAIL_S = 0.6


def phrases(rows):
    groups = []
    for row in sorted(rows, key=lambda r: r["start"]):
        if groups and row["start"] - groups[-1][-1]["end"] < PHRASE_GAP_S:
            groups[-1].append(row)
        else:
            groups.append([row])
    return groups


def breaths(group):
    """The phrase's rows cut at every breath, in order."""
    runs, at = [], 0
    for i in range(1, len(group)):
        if group[i]["start"] - group[i - 1]["end"] >= BREATH_S:
            runs.append(group[at:i])
            at = i
    runs.append(group[at:])
    return runs


def build():
    lines = [line.strip() for line in LYRICS.read_text(encoding="utf-8").splitlines() if line.strip()]
    score = json.loads(SCORE.read_text(encoding="utf-8"))
    groups = phrases(score["voices"]["adela_voss"])
    if len(groups) != len(LINES_PER_PHRASE):
        sys.exit(f"the score has {len(groups)} sung phrases; the plan expects {len(LINES_PER_PHRASE)}")
    if sum(LINES_PER_PHRASE) != len(lines):
        sys.exit(f"the lyrics have {len(lines)} lines; the plan places {sum(LINES_PER_PHRASE)}")
    cues, index = [], 0
    for number, (group, count) in enumerate(zip(groups, LINES_PER_PHRASE), start=1):
        texts = lines[index:index + count]
        index += count
        runs = breaths(group) if count > 1 else [group]
        if len(runs) == count:
            for text, run in zip(texts, runs):
                cues.append({"phrase": number, "fit": "line", "start": round(run[0]["start"], 3),
                             "sung_end": round(run[-1]["end"], 3), "text": [text]})
        else:
            cues.append({"phrase": number, "fit": "phrase block", "breaths": len(runs),
                         "start": round(group[0]["start"], 3), "sung_end": round(group[-1]["end"], 3), "text": texts})
    for i, cue in enumerate(cues):
        nxt = cues[i + 1]["start"] if i + 1 < len(cues) else float(score["duration"])
        cue["end"] = round(min(cue["sung_end"] + TAIL_S, nxt), 3)
    fit = {"schema_version": 1, "song": "pull_up_a_chair",
            "stream": "res://assets/audio/music/title/pull_up_a_chair.ogg",
            "lyrics_source": "art/audio/Pull_Up_A_Chair.lyrics.txt (supplied by Lily from her original prompt, 2026-12-01)",
            "timing_source": "game/data/orison_v2/harukiya_show_score.json voices.adela_voss mouth rows: phrases at gaps of "
                             f"{PHRASE_GAP_S} s, lines at breaths of {BREATH_S} s; built by tools/build_song_captions.py",
            "duration": float(score["duration"]), "cues": cues}
    # The game reads only this: the song's id, and each cue's start, end and words.
    game = {"schema_version": 1, "song": "pull_up_a_chair",
            "cues": [{"start": c["start"], "end": c["end"], "text": c["text"]} for c in cues]}
    return game, fit


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="fail if the committed captions differ from a rebuild")
    parser.add_argument("--report", action="store_true", help="list the cues, marking phrase blocks")
    args = parser.parse_args()
    game, fit = build()
    outputs = {OUT: json.dumps(game, indent=1, ensure_ascii=False) + "\n",
               FIT: json.dumps(fit, indent=1, ensure_ascii=False) + "\n"}
    if args.check:
        for path, text in outputs.items():
            current = path.read_text(encoding="utf-8").replace("\r\n", "\n") if path.exists() else ""
            if current != text:
                sys.exit(f"{path.relative_to(ROOT)} is stale; rebuild with tools/build_song_captions.py")
        print("song captions current")
        return
    if not args.report:
        for path, text in outputs.items():
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8", newline="\n")
    for cue in fit["cues"]:
        mark = "" if cue["fit"] == "line" else f"   <- phrase block: {len(cue['text'])} lines, {cue['breaths']} breath groups"
        print(f"{cue['phrase']:>2}  {cue['start']:7.2f}-{cue['end']:7.2f}  {' / '.join(cue['text'])}{mark}")


if __name__ == "__main__":
    main()
