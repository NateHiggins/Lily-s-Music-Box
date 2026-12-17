"""Stage a small, clean Godot import and compare its exact outputs with the Windows pack."""
import argparse
import json
from pathlib import Path
from shutil import copyfile

from audit_v4_payload import ROOT, digest, review


def material_evidence(source):
    from PIL import Image
    key, channel = source.stem.removeprefix("T_ai_materials_").rsplit("_", 1)
    folder = ROOT / "art/textures/ai_materials" / key
    record = json.loads((folder / "material.json").read_text(encoding="utf8"))
    original = folder / record["maps"]["roughness" if channel == "rough" else channel]
    if digest(source) == digest(original):
        return "identical map"
    if channel == "rough":
        with Image.open(original) as gray, Image.open(source) as rgb:
            if (gray.mode == "L" and rgb.mode == "RGB" and gray.size == rgb.size
                    and rgb.getchannel("G").tobytes() == gray.tobytes()
                    and rgb.getextrema()[::2] == ((255, 255), (255, 255))):
                return "identical green plane with white red and blue"
    return "check alternate source"


def stage(build, project):
    evidence = review(build)["import_evidence"]
    project.mkdir(parents=True, exist_ok=False)
    manifest = {}
    for entry, row in sorted(evidence.items()):
        if not entry.endswith(".import") or not row["packed"]:
            raise ValueError(entry)
        # Reproduce every watched texture plus tracks that diverged from local imports.
        if entry.endswith(".ogg.import") and all(m["cache_match"] for m in row["packed"].values()):
            continue
        name = entry.removesuffix(".import")
        if not name.startswith("assets/") or ".." in Path(name).parts or ":" in name:
            raise ValueError(name)
        source = ROOT / "game" / name
        (project / name).parent.mkdir(parents=True, exist_ok=True)
        for rel in (name, entry):
            copyfile(ROOT / "game" / rel, project / rel)
        manifest[name] = {
            "source": digest(source),
            "settings": digest(ROOT / "game" / entry),
            "art": material_evidence(source) if name.endswith(".png") else "music",
            "expected": {k: v["sha256"] for k, v in row["packed"].items()},
        }
    (project / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="Orison import check"\n'
        'config/features=PackedStringArray("4.7")\n[rendering]\n'
        'textures/vram_compression/import_s3tc_bptc=true\n', encoding="utf8")
    print(json.dumps({"pack": digest(build / "Orison.pck"), "entries": manifest}, indent=2))


def compare(project, receipt):
    report = json.loads(receipt.read_text(encoding="utf-8-sig"))
    for name, row in report["entries"].items():
        if any(digest(folder / name) != row["source"] for folder in [project, ROOT / "game"]):
            raise ValueError("changed source " + name)
        if digest(ROOT / "game" / (name + ".import")) != row["settings"]:
            raise ValueError("changed import settings " + name)
        row["actual"] = {}
        for output in row["expected"]:
            if not output.startswith(".godot/imported/") or ".." in Path(output).parts:
                raise ValueError(output)
            file = project / output
            row["actual"][output] = digest(file) if file.is_file() else None
        row["match"] = bool(row["actual"]) and row["expected"] == row["actual"]
    print(json.dumps(report, indent=2))
    return 0 if report["entries"] and all(r["match"] for r in report["entries"].values()) else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--stage", type=Path)
    action.add_argument("--compare", type=Path)
    args = parser.parse_args()
    if args.stage:
        stage(args.stage, args.project)
    else:
        raise SystemExit(compare(args.project, args.compare))
