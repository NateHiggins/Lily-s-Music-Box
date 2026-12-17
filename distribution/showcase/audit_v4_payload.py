"""Inventory a local V4 preview. Presence, hashes and notices never imply permission."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from windows_release_pck import read_directory


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def trace_imports(pack, paths, finish_project=None):
    """Correlate the Windows payload with local Godot cache and source records."""
    result = {}
    recipes = json.loads(Path(__file__).with_name("v4_finish_sources.json").read_bytes()) if finish_project else {}
    materials = json.loads((ROOT / "game/data/runtime_material_sets.json").read_bytes())["materials"]
    with pack.open("rb") as stream:
        entries = {m.path.removeprefix("res://"): m for m in read_directory(stream)[1]}
        for name in sorted(paths):
            asset_name = name.removesuffix(".import")
            generated = asset_name in recipes
            project = finish_project if generated else ROOT / "game"
            source = project / asset_name
            row = result[name] = {"packed": {}, "source_matches_cache": False}
            if name not in entries or not source.is_file():
                continue
            row["source_sha256"] = digest(source)
            if generated:
                row["generator"] = "distribution/showcase/generate_v4_finishes.py"
                row["recipe_match"] = row["source_sha256"] == recipes[asset_name]
            elif source.name.startswith("T_ai_materials_"):
                key, channel = source.stem.removeprefix("T_ai_materials_").rsplit("_", 1)
                # Several generated finishes kept their original T_ai_materials filenames.
                entry = materials.get(key, {})
                mapping = entry.get("catalog_mapping") if source.name in entry.get("files", []) else None
                row["catalog_mapping"] = mapping
                info = ROOT / "art/textures" / (mapping or "ai_materials/" + key) / "material.json"
                if info.is_file():
                    record = json.loads(info.read_text(encoding="utf8"))
                    asset = record.get("maps", {}).get("roughness" if channel == "rough" else channel)
                    if record.get("generator"):
                        row["generator"] = record["generator"]
                    if record.get("source", "").startswith("art/"):
                        row["plate"] = record.get("source")
                    row["map_matches_source"] = bool(asset and (info.parent / asset).is_file()
                        and digest(info.parent / asset) == row["source_sha256"])
            member = entries[name]
            stream.seek(member.offset)
            if not name.endswith(".import"):
                row["direct_match"] = hashlib.sha256(stream.read(member.size)).hexdigest() == row["source_sha256"]
                continue
            metadata = stream.read(member.size).decode("utf8")
            for line in metadata.splitlines():
                if not line.startswith(("path=", "path.")) or '="res://' not in line:
                    continue
                path = line.split('="res://', 1)[1].rstrip('"')
                if path not in entries:
                    continue
                cached = project / path
                binary = entries[path]
                stream.seek(binary.offset)
                sha = hashlib.sha256(stream.read(binary.size)).hexdigest()
                local_sha = digest(cached) if cached.is_file() else None
                row["packed"][path] = {"sha256": sha, "cache_match": local_sha == sha, "cache_sha256": local_sha}
                # Godot appends the platform format after the import key.
                prefix = source.name + "-"
                if not cached.name.startswith(prefix):
                    continue
                stamp = cached.with_name(prefix + cached.name[len(prefix):].split(".", 1)[0] + ".md5")
                if stamp.is_file():
                    with source.open("rb") as original:
                        md5 = hashlib.file_digest(original, "md5").hexdigest()
                    row["source_md5"] = md5
                    row["stamp_md5"] = next((line.split('"')[1] for line in stamp.read_text(encoding="utf8").splitlines()
                                             if line.startswith('source_md5="')), None)
                    row["source_matches_cache"] = md5 == row["stamp_md5"]
    return result


def notice_coverage(folder, names):
    """Check the delivered text against local records, independently of licence clearance."""
    def normalize(file):
        return " ".join(file.read_text(encoding="utf-8-sig").split())

    text = normalize(folder / "THIRD_PARTY_NOTICES.txt")
    fonts = {}
    for entry in sorted(names):
        name = entry.removesuffix(".import")
        if not name.lower().endswith((".ttf", ".otf", ".woff", ".woff2")):
            continue
        path = Path(name)
        family = path.parent.name
        asset = ROOT / "game" / path
        records = [asset.parent / f for f in ("OFL.txt", "LICENSE.txt")] if (
            name.startswith("assets/fonts/") and ".." not in path.parts and ":" not in name
        ) else []
        listing = text.partition(f"FONT: {family} (")[2].partition(")")[0]
        records_text = [normalize(p) for p in records if p.is_file()]
        fonts[name] = {
            "listed": path.name in listing.split(", "),
            "record_in_notices": any(bool(record) and record in text for record in records_text),
        }
    ledger = ROOT / "game/assets/audio/freesound/ATTRIBUTION.md"
    attribution = normalize(ledger)
    base = "assets/audio/freesound/"
    return {
        "fonts": fonts,
        "freesound_record_in_notices": bool(attribution) and attribution in text,
        "freesound_record_sha256": digest(ledger),
        "freesound_raw_paths": sorted(n for n in names if n.startswith(base + "source/")),
        "freesound_processed": sorted({n.removesuffix(".import") for n in names
                                       if n.startswith(base + "processed/")
                                       and n.removesuffix(".import").endswith((".ogg", ".wav"))}),
    }


def review(folder, finish_project=None):
    with (folder / "Orison.pck").open("rb") as stream:
        names = {m.path.removeprefix("res://") for m in read_directory(stream)[1]}
    notices = {n: digest(folder / n) for n in ("LICENSE.txt", "THIRD_PARTY_NOTICES.txt", "NOTICES.txt")}
    tracks = json.loads((ROOT / "art/audio/MUSIC_SOURCES.json").read_text(encoding="utf8"))["tracks"]
    music = {}
    for track in tracks:
        path = track["shipped"].removeprefix("game/")
        source = ROOT / track["shipped"]
        music[path] = {
            "pack_entry": path in names or path + ".import" in names,
            "source_matches_record": source.is_file() and digest(source) == track["shipped_sha256"].lower(),
            "record": track["record"], "use": track["use"], "generator_basis": track["generator_basis"]
        }
    uncovered = sorted(n.removesuffix(".import") for n in names
        if n.startswith("assets/audio/music/") and n.endswith((".ogg", ".ogg.import"))
        and n.removesuffix(".import") not in music)
    flagged = "asphalt awning_vinyl bakelite brass common_brick fabric_cool fabric_warm face_brick floor_oak linen plywood safety_orange soil timber tin_ceiling".split()
    # Include companion finishes and the two differently named sets in abc0e6f1a.
    flagged += [key + "_b" for key in flagged if key != "awning_vinyl"]
    flagged += ["brick_patched_b", "brass_dull", "chrome_b", "bar_wall_b", "bar_wall_red_b",
                "lacquer_red_b", "stairwell_teal_b", "felt_violet_b", "vinyl_oxblood_b"]
    watch = [n for n in names if n.startswith("assets/") and any(
        "/T_ai_materials_" + key + "_" + channel + "." in n for key in flagged
        for channel in ("albedo", "normal", "rough", "roughness"))]
    return {
        "status": "INTERNAL REVIEW ONLY", "notices": notices,
        "notice_coverage": notice_coverage(folder, names),
        "music": music, "other_music_paths": uncovered,
        "excluded_freesound_id_path_hits": sorted(n for n in names if any(
            code + "__" in n for code in ("698008", "765103", "832111"))),
        "historical_texture_review_paths": sorted(watch),
        "import_evidence": trace_imports(folder / "Orison.pck", set(watch) | {
            path + ".import" if path + ".import" in names else path
            for path, info in music.items() if info["pack_entry"]
        } | {n for n in names if n.startswith("assets/audio/music/covers/")
             and n.endswith((".webp", ".webp.import"))}, finish_project),
        "guest_game_sha256": digest(folder / "Hushbreakers.pck"),
        "additional_review": sorted(n for n in names if n.startswith((
            "showcase/quarter", "showcase/nwc", "showcase/v4/negative/"))),
        "limits": "Paths do not establish source lineage, renamed derivatives, likeness clearance or distribution rights. Cache and source hashes are local evidence only. A cache mismatch requires independent review."
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--finish-project", type=Path, help="Isolated V4 finish project used for this build")
    args = parser.parse_args()
    print(json.dumps(review(args.folder, args.finish_project), indent=2))
