"""Prepare isolated local sources for v4_imported_audio.gd. Never ships recordings."""
import argparse
import json
import subprocess
import sys
from pathlib import Path

from audit_v4_payload import ROOT, digest, read_directory


def prepare(folder, pack):
    if not folder.is_dir() or any((folder / n).exists() for n in ("score.wav", "score.ogg", "sources.json")):
        raise ValueError("Choose an existing QA folder without prior score evidence")
    catalog = ROOT / "art/audio/MUSIC_SOURCES.json"
    tracks = json.loads(catalog.read_bytes())["tracks"]
    with pack.open("rb") as stream:
        imports = {m.path.removeprefix("res://").removesuffix(".import") for m in read_directory(stream)[1]
                   if m.path.lower().endswith((".ogg.import", ".mp3.import", ".wav.import", ".flac.import"))}
    expected = {t["shipped"].removeprefix("game/"): t["shipped_sha256"].lower() for t in tracks}
    del expected["assets/audio/music/title/three_am_radiator.ogg"]
    ska = "assets/audio/music/tony_rawks_ska.ogg"
    music = {p for p in imports if p.startswith("assets/audio/music/")}
    if music != set(expected) | {ska}:
        raise ValueError(f"Unexpected score changes {music ^ (set(expected) | {ska})}")
    game = (ROOT / "game").resolve()
    sources = {}
    for name in sorted(imports):
        path = (game / name).resolve()
        if not path.is_relative_to(game) or path.suffix not in (".wav", ".ogg"):
            raise ValueError(name)
        sources[name] = digest(path)
        if name in expected and expected[name] != sources[name]:
            raise ValueError(f"Source changed for {name}")
    recipe = ROOT / "art/audio/compose_tony_rawks_ska.py"
    wav, ogg = folder / "score.wav", folder / "score.ogg"
    subprocess.run([sys.executable, "-B", str(recipe), str(wav)], check=True)
    subprocess.run(["ffmpeg", "-v", "error", "-nostdin", "-n", "-i", str(wav),
                    "-c:a", "libvorbis", "-q:a", "5", str(ogg)], check=True)
    pack_hash = digest(pack)
    proof = dict(root=game.as_posix(), tracks=sources, recipe=digest(recipe), wav=digest(wav),
                 rebuilt=digest(ogg), pack_sha256=pack_hash, catalog=digest(catalog))
    (folder / "sources.json").write_text(json.dumps(proof, indent=2), encoding="utf8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("pack", type=Path)
    args = parser.parse_args()
    prepare(args.folder, args.pack)
