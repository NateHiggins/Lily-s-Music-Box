"""Loopback WORN rehearsal. Arguments are a fresh QA directory and a V4 package.

The player gets one filed postcard. Only game input can call the studio.
A second TCP seat checks the broadcast using ordinary radio requests.
"""

import json
from pathlib import Path
import sys
import threading
import time

TUNE = sum(note << (3 * i) for i, note in enumerate((1, 3, 5, 0, 6, 5, 2, 1)))


def publish(folder, name, text):
    temp = folder / (name + ".tmp")
    temp.write_text(text, encoding="utf-8")
    temp.replace(folder / name)


def prepare(folder, club, deadline):
    from club_house import CONSIGN, SONG_CARD

    # Wait for a real client to register. File through the normal Songpost
    # transaction without moving the player or sending a studio command.
    while time.monotonic() < deadline and not (folder / "done").exists():
        with club.lock:
            house = club.house
            if 1 in house.people:
                rev = house.stats(1)[0]
                with house.db:
                    result = house.song_trade(1, CONSIGN, 0, rev, TUNE, 1, 0, None)
                _, card = house.song_card(1, 1, 0)
                listing, tune = SONG_CARD.unpack(card)[:2]
                if result != 1 or not listing or tune != TUNE:
                    raise RuntimeError("Songpost fixture could not file a tune")
                return listing
        time.sleep(0.04)
    raise TimeoutError("No studio operator")


def listen(folder, sock, listing, deadline):
    from orison_club import SLOT, ROW, TUNED, ROOM
    from radio_fixture import exchange

    rooftop = ROW.pack(TUNED | ROOM, 0, 19, 0, 0, 0, 0, 0, 42, 4, 2, 0, 0)
    ready = queued = False
    report = None
    while time.monotonic() < deadline and not (folder / "done").exists():
        h = exchange(sock, rooftop)
        clock, slot, serial, source = h[6], h[9], h[10], h[11]
        phase = clock - slot * SLOT
        if h[0] != 2 or h[3] != 0 or not 0 <= phase < SLOT:
            raise RuntimeError("Listener seat, venue or radio clock mismatch")
        if not ready:
            if h[1] != 2 or source != 255 or serial != 0:
                raise RuntimeError("Expected two seats and the opening house programme")
            publish(folder, "ready", str(TUNE))
            ready = True
        if not queued and (folder / "queued").exists():
            queued = True
        if source == 254:
            if not queued or serial != TUNE or phase >= 4.0 or h[1] != 2 or h[2] != 1:
                raise RuntimeError("Invalid jingle or unexpected presence on the roof")
            if report is None:
                report = dict(
                    presenter=1,
                    listener=h[0],
                    listing=listing,
                    slot=slot,
                    source=source,
                    serial=serial,
                    first_phase=phase,
                    packets=0,
                )
            if report["slot"] != slot:
                raise RuntimeError("Repeated a single studio cue")
            report["packets"] += 1
            report["last_phase"] = phase
        elif source != 255 or serial != 0:
            raise RuntimeError("Unexpected programming in the empty club")
        elif report is not None:
            if (
                slot != report["slot"]
                or not 4.0 <= phase < 4.5
                or report["first_phase"] > 0.5
                or report["last_phase"] < 3.5
                or report["packets"] < 24
            ):
                raise RuntimeError("Missing start, full two bars or return to WORN")
            report.update(status="PASS", resumed_phase=phase, resumed_source=source)
            publish(folder, "listener.json", json.dumps(report, indent=2))
            # Keep the second seat connected until the game finishes its checks.
            while time.monotonic() < deadline:
                if (folder / "done").exists():
                    return
                exchange(sock, rooftop)
                time.sleep(0.06)
            raise TimeoutError("Waiting for the game to finish")
        time.sleep(0.06)
    raise TimeoutError("No complete studio broadcast")


def main():
    folder, build = (Path(arg).resolve(strict=True) for arg in sys.argv[1:3])
    if not folder.is_dir() or build == folder or build in folder.parents:
        raise ValueError("Use a fresh QA folder outside the package")
    sys.path.insert(0, str(build))
    from orison_club import Club, Server
    from radio_fixture import peer

    for module in ("orison_club", "club_house", "club_pool"):
        if Path(sys.modules[module].__file__).resolve().parent != build:
            raise RuntimeError(f"Missing packaged {module}")
    for name in ("records", "invite", "ready", "queued", "listener.json", "done"):
        if (folder / name).exists():
            raise FileExistsError("Start in a fresh QA directory")
    deadline = time.monotonic() + 650
    club = Club(folder / "records")
    with Server(club, address="127.0.0.1") as server:
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            publish(folder, "invite", club.code)
            listing = prepare(folder, club, deadline)
            with peer(2) as sock:
                listen(folder, sock, listing, deadline)
        except Exception as error:
            publish(
                folder,
                "listener.json",
                json.dumps({"status": "FAIL", "error": str(error)}),
            )
            raise
        finally:
            server.shutdown()


if __name__ == "__main__":
    main()
