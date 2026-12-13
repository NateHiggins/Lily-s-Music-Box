"""Check or atomically change the next launch's local Vantry programme."""
import argparse
import hashlib
import json
import os
import re
import tempfile
from pathlib import Path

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


def change(directory, source=None):
    for name in ("Orison.exe", "Orison.pck", "Hushbreakers.pck"):
        if not (directory / name).is_file():
            raise ValueError(f"Missing {directory / name}")
    active = directory / "Vantry.json"
    backup = directory / "Vantry.previous"
    raw = (source or backup).read_bytes()
    validate(raw)
    if source:
        previous = (active if active.exists() else BASE).read_bytes()
        validate(previous)
        if previous != raw:
            write_atomic(backup, previous)
    write_atomic(active, raw)
    return raw


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    for action in ("check", "install", "rollback"):
        cmd = commands.add_parser(action)
        if action != "rollback":
            cmd.add_argument("file", type=Path)
        if action != "check":
            cmd.add_argument("directory", type=Path)
    args = parser.parse_args()
    try:
        raw = args.file.read_bytes() if args.action == "check" else change(args.directory, getattr(args, "file", None))
        bill = validate(raw)
        print(bill["month"], bill["edition"], hashlib.sha256(raw).hexdigest())
    except (ValueError, OSError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
