"""Check or atomically change the next launch's local Vantry programme."""
import argparse
import hashlib
import io
import json
import os
import re
import sys
import tempfile
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from windows_release_pck import read_directory, read_exact

SCENE = Path(__file__).resolve().parents[2] / "game" / "showcase"
BASE = SCENE / "programme.json"
SHELF = set(json.loads((SCENE / "record_shelf.json").read_bytes()))
REGULARS = {"cam_ortiz", "juno_kells", "lena_ortiz", "evelyn_marsh", "peter_wren"}


def lights(mask):
    return (mask ^ mask << 4 ^ mask >> 4 ^ (mask & 0x7777) << 1 ^ (mask & 0xeeee) >> 1) & 65535


def require(ok, field):
    if not ok:
        raise ValueError(f"Invalid Vantry programme field {field}")


def label(value, limit):
    return (isinstance(value, str) and value.strip() and len(value) <= limit
            and all(ord(c) >= 32 for c in value))


def validate(raw):
    require(len(raw) <= 16384, "size")
    bill = json.loads(raw.decode("utf-8"))
    require(isinstance(bill, dict) and set(bill) == {
        "schema", "performance", "month", "edition", "records", "patrons", "challenge", "machines"
    }, "keys")
    require(type(bill["schema"]) is int and bill["schema"] == 1, "schema")
    require(bill["performance"] in ("pull_up_a_chair", "waiting_for_the_cloudburst"), "performance")
    require(label(bill["edition"], 28), "edition")
    month = bill["month"]
    require(isinstance(month, str) and re.fullmatch(r"[0-9]{4}-(0[1-9]|1[0-2])", month)
            and int(month[:4]) >= 2026, "month")
    require(bill["challenge"] in ("pool", "darts"), "challenge")
    for field, allowed, sizes in (("records", SHELF, [8]), ("patrons", REGULARS, [3, 4, 5])):
        rows = bill[field]
        require(isinstance(rows, list) and len(rows) in sizes
                and all(isinstance(k, str) and k in allowed for k in rows)
                and len(set(rows)) == len(rows), field)
    require(isinstance(bill["machines"], list) and len(bill["machines"]) <= 2, "machines")
    ids, bays = set(), set()
    for entry in bill["machines"]:
        require(isinstance(entry, dict) and set(entry) == {"id", "title", "game", "bay", "rounds"}, "machine")
        name, bay, game = entry["id"], entry["bay"], entry["game"]
        require(label(name, 24) and name.isascii() and name.isidentifier() and name not in ids, "id")
        require(label(entry["title"], 16), "title")
        require(bay in ("east", "west") and bay not in bays, "bay")
        ids.add(name)
        bays.add(bay)
        require(game in ("windows", "tram", "pinball", "lily"), "game")
        rounds = entry["rounds"]
        if game == "lily":
            require(rounds in ([1], [3]) and type(rounds[0]) is int, "tickets")
        if game == "pinball":
            require(rounds in ([3], [5]) and type(rounds[0]) is int, "balls")
        require(isinstance(rounds, list) and 1 <= len(rounds) <= 12 and all(
            type(n) is int and 1 <= n <= 65535 and (lights(n) if game == "windows" else n <= 9)
            for n in rounds), "rounds")
    return bill


def write_atomic(dest, raw):
    with tempfile.NamedTemporaryFile(dir=dest.parent, delete=False) as stream:
        tmp = Path(stream.name)
        try:
            stream.write(raw)
            stream.flush()
            os.fsync(stream.fileno())
        except OSError:
            stream.close()
            tmp.unlink(missing_ok=True)
            raise
    try:
        tmp.replace(dest)
    finally:
        tmp.unlink(missing_ok=True)


def installed_bill(directory, candidate):
    """Read the installed fallback and check bill dependencies before any writes."""
    with (directory / "Orison.pck").open("rb") as stream:
        _, entries = read_directory(stream)
        members = {m.path: m for m in entries if m.path.startswith("res://showcase/")}
        require(len(members) == sum(m.path.startswith("res://showcase/") for m in entries),
                "duplicate showcase pack entries")

        def read(name):
            member = members.get("res://showcase/" + name)
            require(member and 0 < member.size <= 16384, name)
            stream.seek(member.offset)
            data = read_exact(stream, member.size)
            require(hashlib.md5(data, usedforsecurity=False).digest() == member.checksum, name)
            return data

        raw = read("programme.json")
        validate(raw)
        shelf = json.loads(read("record_shelf.json").decode("utf-8"))
        require(isinstance(shelf, list) and all(r in shelf for r in candidate["records"]),
                "record unavailable in target build")
        scripts = {"lily": ("lily_midway.gd", "midway_track.gd"), "pinball": ("paper_jam.gd",)}
        for machine in candidate["machines"]:
            for script in scripts.get(machine["game"], ("guest_cabinet.gd",)):
                require("res://showcase/" + script in members, "game unavailable in target build")
        return raw


def change(directory, source=None):
    for name in ("Orison.exe", "Orison.pck", "Hushbreakers.pck"):
        if not (directory / name).is_file():
            raise ValueError(f"Missing {directory / name}")
    active = directory / "Vantry.json"
    backup = directory / "Vantry.previous"
    raw = (source or backup).read_bytes()
    house = installed_bill(directory, validate(raw))
    if source:
        previous = active.read_bytes() if active.exists() else house
        validate(previous)
        if previous != raw:
            write_atomic(backup, previous)
    if raw == house:
        # Remove the override so a future installer can update its own default.
        active.unlink(missing_ok=True)
    else:
        write_atomic(active, raw)
    return raw


def release_zip(directory, source, receipt, output):
    """Prepare a data-only update from a tested bill. No upload or publication."""
    raw = source.read_bytes()
    bill = validate(raw)
    house = installed_bill(directory, bill)
    evidence = json.loads(receipt.read_bytes())
    require(isinstance(evidence, dict) and evidence.get("kind") == "runtime_contract"
            and evidence.get("schema_version") == 2 and evidence.get("suite") == "VantryHub"
            and evidence.get("production_runtime") is True and evidence.get("status") == "PASS",
            "hub runtime receipt")
    checks = evidence.get("checks")
    require(isinstance(checks, list) and checks and all(
        isinstance(c, dict) and c.get("passed") is True for c in checks), "runtime checks")
    tested = evidence.get("source")
    require(isinstance(tested, dict) and tested.get("bill") == bill,
            "receipt does not match edition")
    claims = {c["claim"] for c in checks if isinstance(c.get("claim"), str)}
    require({"shared edition " + bill["edition"], "back to arcade", "post-show floor",
             "saw all shots", "headline selection"} <= claims, "incomplete hub route")
    for i, machine in enumerate(bill["machines"], 7):
        play = {"pinball": "draw spring on glass", "lily": "keyboard jump earns a note"}.get(
            machine["game"], f"play {i}")
        require({f"cabinet {i}", play} <= claims, "untested cabinet")
    require(tested.get("performance") == {"pull_up_a_chair": "Pull Up a Chair",
            "waiting_for_the_cloudburst": "Waiting for the Cloudburst"}[bill["performance"]],
            "headline was not tested")
    files = {}
    for name in ("Orison.exe", "Orison.pck", "Hushbreakers.pck"):
        with (directory / name).open("rb") as stream:
            files[name] = hashlib.file_digest(stream, "sha256").hexdigest()
    require(tested.get("player_sha256") == files, "player changed since playtest")
    with (directory / "Orison.pck").open("rb") as stream:
        _, entries = read_directory(stream)
        members = {m.path: m for m in entries}
        for key, name in {"table": "paper_jam.gd", "midway": "lily_midway.gd",
                          "scripts": "jukebox.gd", "edit": "live_set.gd",
                          "score": "cloudburst.json"}.items():
            member = members.get("res://showcase/" + name)
            require(member and member.size < 2_000_000, name)
            stream.seek(member.offset)
            require(hashlib.sha256(read_exact(stream, member.size)).hexdigest() == tested.get(key),
                    "untested revision of " + name)
    manifest = dict(month=bill["month"], edition=bill["edition"], player_sha256=files,
                    programme_sha256=hashlib.sha256(raw).hexdigest(),
                    house_sha256=hashlib.sha256(house).hexdigest())
    machines = "\n".join(f'{m["bay"].title()} bay   {m["title"]}' for m in bill["machines"])
    instructions = f"""Vantry Arcade   •   {bill["month"]}   •   {bill["edition"]}

{machines}
Live at Harukiya   {tested["performance"]}
Opening challenge   {bill["challenge"].title()}

This update requires the matching Windows preview. It contains no executable.
Exit the game. In the folder containing Orison.exe, move any existing Vantry.json
somewhere safe. Copy just Vantry.json from this archive into that folder.
Start the game and choose Visit Vantry Arcade from the roof menu.
Check the edition name on the promenade. Your personal records stay on this PC.

To undo, close the game, move this Vantry.json out of the game folder and
restore your saved copy if you had one. Without a file the original lineup returns.
If the edition is missing, check the build with the person who supplied it.
Please include the edition name, controls and what happened in any report.
"""
    items = {"Vantry.json": raw, "README.txt": instructions.encode("utf-8"),
             "build.json": json.dumps(manifest, sort_keys=True, indent=2).encode("utf-8")}
    archive = io.BytesIO()
    with zipfile.ZipFile(archive, "w") as bundle:
        for name, data in items.items():
            bundle.writestr(zipfile.ZipInfo(name), data)
    with zipfile.ZipFile(archive) as bundle:
        require(all(bundle.read(k) == v for k, v in items.items()), "archive readback")
    with output.open("xb") as dest:
        dest.write(archive.getvalue())
    return hashlib.sha256(archive.getvalue()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    for action in ("check", "install", "rollback"):
        cmd = commands.add_parser(action)
        if action != "rollback":
            cmd.add_argument("file", type=Path)
        if action != "check":
            cmd.add_argument("directory", type=Path)
    bundle = commands.add_parser("bundle", help="Stage an offline bill ZIP for a tested Windows preview")
    for key in ("file", "directory", "receipt", "output"):
        bundle.add_argument(key, type=Path)
    args = parser.parse_args()
    try:
        if args.action == "bundle":
            print(release_zip(args.directory, args.file, args.receipt, args.output), args.output)
            return
        raw = args.file.read_bytes() if args.action == "check" else change(args.directory, getattr(args, "file", None))
        bill = validate(raw)
        print(bill["month"], bill["edition"], hashlib.sha256(raw).hexdigest())
    except (ValueError, OSError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
