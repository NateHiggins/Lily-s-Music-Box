"""Check private voice records against the direct audio inventory without exporting text or reference audio."""
import argparse
import hashlib
import json
from pathlib import Path


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def review(inventory, root):
    results = {}
    base = Path(__file__).resolve().parents[2] / "game/showcase"
    catalogue = json.loads((base.parent / "data/voice/voice_profiles.json").read_bytes())
    references = {row["id"]: row["reference"] for row in catalogue["profiles"]}
    for group, batch, dry_batch in [("bar_voice", "bar-voice07", "bar-voice06"),
                                    ("scope_voice", "scope-voice", "scope-voice")]:
        lines = ({item["id"]: item["text"] for item in json.loads((base / "patron_vantry_lines.json").read_bytes())["lines"]}
                 if group == "bar_voice" else json.loads((base / "scope_lines.json").read_bytes()))
        rows = {}
        for key, audio in inventory["files"].items():
            name = Path(key).stem
            if not key.startswith(f"showcase/{group}/"):
                continue
            # The Sun was rewritten and re-recorded in a one-line pickup.
            pickup = group == "scope_voice" and name == "sun"
            source_batch = "scope-voice07" if pickup else batch
            source = root / source_batch / "takes" / (name + ".json")
            dry_folder = (root / (source_batch if pickup else dry_batch) / "takes").resolve()
            record = json.loads(source.read_text(encoding="utf-8"))
            dry = (dry_folder / Path(record["dry"]).name).resolve()
            if dry.parent != dry_folder or dry.suffix.lower() != ".wav":
                raise ValueError(name)
            settings = record["settings"]
            resident = settings.get("resident")
            profile_ok = settings["model"] == catalogue["model_design"] and not settings.get("reference_sha256")
            if resident:
                ref = references[resident]
                profile_ok = (settings["model"] == catalogue["model_reference"]
                              and settings["reference_sha256"] == ref["sha256"]
                              and settings["reference_text"] == ref["text"])
            rows[name] = {
                "profile_matches": profile_ok,
                "batch": source_batch,
                "receipt_sha256": digest(source),
                "text_matches": record["settings"]["text"] == lines[name],
                "id_matches": record["settings"]["id"] == name,
                "output_matches": audio["source_matches"] and record["ogg_sha256"].lower() == audio["sha256"].lower(),
                "take_matches": dry.is_file() and digest(dry) == record["dry_sha256"].lower(),
                "reference_hash_recorded": bool(record["settings"].get("reference_sha256")),
            }
        results[group] = {"batch": batch, "installed": len(rows), "rows": rows}
    return results


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inventory", type=Path)
    parser.add_argument("root", type=Path)
    args = parser.parse_args()
    results = review(json.loads(args.inventory.read_text(encoding="utf-8-sig")), args.root)
    print(json.dumps(results, indent=2))
    for group in results.values():
        if not group["installed"] or any(not all(row[k] for k in ("id_matches", "output_matches", "take_matches", "text_matches", "profile_matches"))
                                         for row in group["rows"].values()):
            raise SystemExit(1)
