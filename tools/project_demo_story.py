"""Prepare and verify the Windows Demo story-data replacements."""

import argparse
import hashlib
import json
from pathlib import Path

from windows_release_pck import read_directory, read_exact

ANCHORS = "data/temporal/anchors.json"
PERFORMANCES = "data/temporal/performances.json"
COMPANION = "data/mystery/companion_mystery.json"
MAIL = "data/mail_catalog.json"
STORY_FILES = (ANCHORS, PERFORMANCES, COMPANION, MAIL)
DEMO_LEADS = {"tea", "owen_window", "july_roof"}
DUPLICATE_ENDING_LINE = "m_end_keep"
DUPLICATE_ENDING_LETTER = "epilogue_finished"


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def pack_digest(data):
    return hashlib.md5(data, usedforsecurity=False).digest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def project_story(source):
    table = source[ANCHORS]
    performances = source[PERFORMANCES]
    companion = source[COMPANION]
    mail = source[MAIL]
    anchors = table["anchors"]
    kept = {identity: row for identity, row in anchors.items() if not row["needs"]}
    require(set(kept) == DEMO_LEADS, "Pre-fare lead set changed; review the demo story projection.")
    require(set(performances["anchors"]) == set(anchors), "The authored performances do not match the lead table.")
    require(all(row["needs"] for row in table["deductions"].values()), "A deduction can unlock without a visit.")
    gated = {key: row for key, row in anchors.items() if key not in kept}
    gated_items = {row["clue"]["id"] for row in gated.values() if "clue" in row}

    arc = table["arc"]
    require(arc["rescue"]["after"] in gated, "The rescue offer is reachable before the demo end.")
    require(arc["correction"]["after"] in table["deductions"], "The correction gate is missing.")
    copies = arc["copies"]
    first_locked = next((index for index, row in enumerate(copies) if row.get("after_deductions", 0) > 0), len(copies))
    releases = [row for row in arc["releases"] if "flag" in row or row.get("item") not in gated_items]
    demo_arc = {key: value for key, value in arc.items() if key not in ("rescue", "correction", "last_night")}
    demo_arc.update(copies=copies[:first_locked], releases=releases)

    lines = companion["lines"]
    duplicate = [row for row in lines if row["id"] == DUPLICATE_ENDING_LINE]
    require(len(duplicate) == 1 and duplicate[0]["surface"] == "witnessed" and not duplicate[0].get("phrases"),
            "The companion ending line is no longer a witnessed-only duplicate.")
    kept_lines = [row for row in lines if row["id"] != DUPLICATE_ENDING_LINE]
    require(all(row.get("then") != DUPLICATE_ENDING_LINE for row in kept_lines),
            "An early companion line points to the omitted ending line.")
    for branch in companion["branches"]:
        require(DUPLICATE_ENDING_LINE not in branch["sequence"] and
                all(row["line_id"] != DUPLICATE_ENDING_LINE for row in branch["followups"]),
                "A companion branch points to the omitted ending line.")

    deliveries = mail["deliveries"]
    ending_letters = [row for row in deliveries if row["id"] == DUPLICATE_ENDING_LETTER]
    require(len(ending_letters) == 1 and ending_letters[0]["when"] == {"ending": "finished"},
            "The mail epilogue is no longer gated on the finished ending.")
    letter = ending_letters[0]
    require(f"{letter['title']} {letter['body']}" == arc["last_night"]["epilogues"]["finished"],
            "The mail epilogue is no longer an exact duplicate of the ending text.")

    return {
        ANCHORS: dict(table, anchors=kept, deductions={}, arc=demo_arc),
        PERFORMANCES: dict(performances, anchors={key: row for key, row in performances["anchors"].items() if key in kept}),
        COMPANION: dict(companion, lines=kept_lines),
        MAIL: dict(mail, deliveries=[row for row in deliveries if row["id"] != DUPLICATE_ENDING_LETTER]),
    }


def prepare(project, destination):
    original = {path: (project / path).read_bytes() for path in STORY_FILES}
    projected = project_story({path: json.loads(data) for path, data in original.items()})
    destination.mkdir(parents=True, exist_ok=False)
    manifest = {}
    for path, body in projected.items():
        filename = Path(path).name
        data = (json.dumps(body, ensure_ascii=False, indent=2) + "\n").encode()
        (destination / filename).write_bytes(data)
        lf = original[path].replace(b"\r\n", b"\n")
        manifest["res://" + path] = {
            "filename": filename,
            "projected_sha256": sha256(data),
            "original_pack_digests": sorted({pack_digest(form).hex() for form in (lf, lf.replace(b"\n", b"\r\n"))}),
        }
    (destination / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"DEMO STORY PREPARE PASS: {len(manifest)} resources")


def verify(pack, projection):
    manifest = json.loads((projection / "manifest.json").read_bytes())
    require(set(manifest) == {"res://" + path for path in STORY_FILES}, "The demo story manifest has unexpected paths.")
    forbidden = {digest for row in manifest.values() for digest in row["original_pack_digests"]}
    with pack.open("rb") as stream:
        _, members = read_directory(stream)
        found = {}
        for member in members:
            require(member.checksum.hex() not in forbidden,
                    f"Original story bytes remain in the Windows demo PCK: {member.path}")
            if member.path not in manifest:
                continue
            require(member.path not in found, f"Duplicate story member: {member.path}")
            found[member.path] = member
        require(set(found) == set(manifest), "The Windows demo PCK is missing projected story resources.")
        for name, member in found.items():
            stream.seek(member.offset)
            actual = read_exact(stream, member.size)
            require(pack_digest(actual) == member.checksum and sha256(actual) == manifest[name]["projected_sha256"],
                    f"Projected story resource mismatch: {name}")
    print(f"DEMO STORY PACKAGE PASS: {len(found)} projected resources and no original story payloads")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    actions = parser.add_subparsers(dest="action", required=True)
    prep = actions.add_parser("prepare")
    prep.add_argument("--project", required=True, type=Path)
    prep.add_argument("--out", required=True, type=Path)
    audit = actions.add_parser("verify")
    audit.add_argument("--pck", required=True, type=Path)
    audit.add_argument("--projection", required=True, type=Path)
    args = parser.parse_args()
    try:
        if args.action == "prepare":
            prepare(args.project, args.out)
        else:
            verify(args.pck, args.projection)
    except (OSError, ValueError, KeyError, TypeError) as exc:
        parser.exit(1, f"DEMO STORY PACKAGE FAIL: {exc}\n")


if __name__ == "__main__":
    main()

