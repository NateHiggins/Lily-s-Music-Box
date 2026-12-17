"""Link local Windows test receipts to one installed client. Run before uninstalling."""
import argparse
import hashlib
import json
from pathlib import Path

# The minimums include the two normal entry checks. Media overrides skip those.
RUNS = {
    "aOpening": ("v4_first_pad", 162, None),
    "bHome": ("v4_evening_home", 37, "aOpening"),
    "cCases": ("v4_evening_cases", 117, "bHome"),
    "dReload": ("v4_completed_restart", 10, "cCases"),
    "eDisplay": ("v4_front_display", 27, None),
    "fGames": ("v4_ticket_games", 177, None),
    "gSides": ("v4_ticket_sides", 216, None),
    "hSpend": ("v4_ticket_spend", 36, "gSides"),
    "iYear": ("v4_year_live", 363, "cCases"),
}


# Retain the original evidence contract for older installers.
ARRIVAL_AND_PRESS = {
    "jCurtain": ("v4_marquee", 8, None),
    "kPrint": ("v4_news_route", 174, None),
    "lReread": ("v4_news_restart", 17, "kPrint"),
}


def check_press(root, number, package):
    paid = root / f"windows{number}kPrint"
    resumed = root / f"windows{number}lReread"
    expected = ["record:1928-12-22", "speaker:1928-12-23"]
    for run in (paid, resumed):
        result = read(run / "runtime_contract.json")
        require(result["source"]["pack"] == package["sha256"], "newspaper package mismatch")
        require(result["source"]["parent"] == digest(run / "v4_walk.gd"), "walk script changed")
    require(digest(paid / "play.gd") == digest(resumed / "v4_news_route.gd"), "different purchase script")
    require(read(paid / "runtime_contract.json")["balances"][0]["pennies"] == 3, "starting cash")
    balances = read(resumed / "runtime_contract.json")["balances"]
    require([row["step"] for row in balances] == ["cold start", "all rereads free"], "missing restart")
    require(all(row["pennies"] == 0 and row["issues"] == expected and row["keepsake"]
                for row in balances), "reread changed purse or copies")
    return expected


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def require(ok, message):
    if not ok:
        raise ValueError(message)


def checkpoint(parent, run):
    folder = parent / "profile/OrisonV4Private"
    files = {p.name: digest(p) for p in folder.iterdir() if p.is_file()}
    items = read(run / "checkpoint-in.json")
    if isinstance(items, dict):
        items = [items]
    copied = {Path(item["Path"]).name: item["Hash"].lower() for item in items}
    require(files and files == copied and len(items) == len(files), run.name + " input save mismatch")
    return len(files)


def suite(run, expected, minimum, install):
    result = read(run / "runtime_contract.json")
    require(result["suite"] == expected and result["status"] == "PASS", run.name)
    checks = result["checks"]
    require(len(checks) >= minimum and all(c["passed"] is True for c in checks), run.name + " incomplete")
    require([c["claim"] for c in checks[:2]] == ["pack entry scene", "separate settings"], run.name + " entry")
    require(not (run / "media.zip").exists(), run.name + " override")
    require(result["source"]["probe"] == digest(run / "play.gd"), run.name + " probe changed")
    command = (run / "run.ps1").read_text(encoding="utf-8-sig").replace(chr(92), "/")
    require(f"-Godot '{install.as_posix()}/Orison.exe'" in command, run.name + " install path")
    errors = (run / "play.log.stderr").read_text(errors="replace")
    faults = sorted({s for s in errors.splitlines() if "ERROR:" in s or "invalid UID" in s})
    return {"engine_errors": faults, "checks": len(checks), "contract_sha256": digest(run / "runtime_contract.json"),
            "warnings": sorted(set(s for s in errors.splitlines() if s.startswith("WARNING:")))}


def verify_install_evidence(site, number, fresh, client, pack_hash):
    """Cross-check the QA installation, standalone verifier and observer handoff."""
    version = f"4.0 Preview {number}"
    setup = read(site / "setup.json")
    installer = Path(fresh["setup"])
    fingerprint = fresh["sha256"].lower()
    require(Path(setup["setup"]) == installer and setup["sha256"].lower() == fingerprint
            and installer.stat().st_size == setup["bytes"], "installer receipt mismatch")
    require(fresh["version"] == version and fresh["profile_files"] > 0,
            "installed version or profile preservation evidence missing")
    require(client["Orison.pck"].lower() == pack_hash.lower(), "pack receipt mismatch")
    observer = read(site / "observer/client.json")
    require(observer["release"] == version and observer["installer_sha256"].lower() == fingerprint
            and observer["files"] == client, "observer kit mismatch")
    verifier = read(site / "standalone-check.json")
    require(verifier["passed"] is True and verifier["issues"] == []
            and verifier["shortcut_checked"] is True and verifier["installer_checked"] is True
            and verifier["client_files"] == len(client)
            and verifier["installer_version"] == verifier["release"] == version,
            "incomplete or mismatched Windows verification")
    manifest_hash = digest(site / "observer/client.json")
    # Preview 129 predates the verifier's input fingerprints.
    if number >= 130 or "manifest_sha256" in verifier:
        require(verifier["manifest_sha256"].lower() == manifest_hash
                and verifier["installer_sha256"].lower() == fingerprint,
                "verifier inputs differ from release")
    actual = {p.name for p in (site / "clean-install").iterdir()}
    require(actual == set(client) | {"unins000.dat", "unins000.exe"},
            "unexpected client directory contents")
    launch = read(site / "normal-launch/result.json")
    profile = site / "normal-launch/profile/OrisonV4Private"
    visit = read(profile / "first_visit.json")
    pacing = read(profile / "visit_log.json")
    require(visit["events"] and visit["events"][0]["elapsed_ms"] == 0, "missing title baseline")
    initial = visit["events"][0]["state"]
    require(launch["exit"] == 0 and launch["script_override"] is False
            and launch["mode"] == initial["mode"] == 0 and launch["cases"] == initial["cases"] == 0
            and launch["frames"] == pacing["roof"]["frames"] >= 20
            and 0 < visit["ready_ms"] == launch["ready_ms"] < launch["exit_ms"], "normal launch not proven")
    return {"version": version, "normal_ready_ms": launch["ready_ms"], "pack_sha256": pack_hash,
            "observer_manifest_sha256": manifest_hash,
            "verified_profile_files": fresh["profile_files"]}


def _collect(root, number):
    site = root / f"checks{number}a"
    fresh = read(site / "fresh-install.json")
    package = read(site / "package.json")
    install = site / "clean-install"
    require(Path(fresh["install"]) == install and Path(fresh["working"]) == install, "shortcut path")
    require(digest(Path(fresh["setup"])) == fresh["sha256"].lower(), "installer changed")
    client = {k: v for k, v in package["files"].items() if not k.lower().endswith((".cmd", ".py"))}
    require(len(client) == 15 and client == fresh["files"], "client manifest")
    require(not any(p.suffix.lower() in (".cmd", ".py") for p in install.iterdir()), "host installed")
    for name, checksum in client.items():
        require(digest(install / name) == checksum.lower(), "changed client file " + name)
    results = {}
    required = RUNS | ARRIVAL_AND_PRESS if number >= 116 else RUNS
    if number >= 122:
        required = required | {"oRecovery": ("v4_profile_recovery", 26, None)}
        migration = root / f"windows{number}oRecovery"
        originals = {}
        for key in ("101bHome", "111cCases", "116hSpend", "116lReread"):
            folder = root / ("windows" + key) / "profile/OrisonV4Private"
            originals.update({(key, p.name): digest(p) for p in folder.iterdir() if p.is_file()})
        copies = read(migration / "inputs.json")
        require(len(copies) == len(originals) and originals, "migration input count")
        for row in copies:
            path = Path(row["Path"])
            require(path.parent.parent == migration / "profile/OrisonV4Private"
                    and originals.pop((path.parent.name, path.name), None) == row["Hash"].lower() == digest(path),
                    "legacy profile changed")
        links = root / f"windows{number}pLinks"
        report = read(links / "dependencies.json")
        paths = (links / "paths.txt").read_text().splitlines()
        require(not (links / "media.zip").exists() and report["probe"] == digest(links / "play.gd")
                and report["paths"] == digest(links / "paths.txt")
                and sorted(paths) == sorted(k for k in package["member_checksums"] if k.endswith(".scn")),
                "installed scene inventory")
        require(f"-Godot '{install.as_posix()}/Orison.exe'" in
                (links / "run.ps1").read_text(encoding="utf-8-sig").replace(chr(92), "/"),
                "scene scan installation")
        require(report["loaded"] == 2 and not report["issues"] and report["checked"] >= 3941
                and report["scenes"] >= 436 and not (links / "play.log.stderr").read_text().strip(),
                "installed scene dependency failure")
    if number >= 118:
        required = required | {"mRide": ("v4_ride_controls", 18, None)}
        press = root / f"windows{number}nPress"
        printed = read(press / "runtime_contract.json")
        require(printed["suite"] == "v4_press_year" and printed["status"] == "PASS"
                and not printed["errors"] and all(c["passed"] for c in printed["checks"]), "press year")
        require(printed["source"]["pack"] == package["sha256"]
                and printed["source"]["probe"] == digest(press / "play.gd")
                and not (press / "media.zip").exists(), "press year source")
        require(f"-Godot '{install.as_posix()}/Orison.exe'" in
                (press / "run.ps1").read_text(encoding="utf-8-sig").replace(chr(92), "/"), "press installation")
        press_errors = (press / "play.log.stderr").read_text(errors="replace").splitlines()
        faults = sorted({s for s in press_errors if "ERROR:" in s or "invalid UID" in s})
        for label, count in {"dates": 365, "releases": 730, "issues": 730, "leaves": 1512,
                             "supplements": 52, "sunday_images": 208, "prints": 11,
                             "fronts": 87, "serials": 49, "cards": 22, "strips": 52, "puzzles": 12}.items():
            require(printed["counts"][label] == count, label)
        results["nPress"] = {"engine_errors": faults, "checks": len(printed["checks"]), "counts": printed["counts"],
                             "contract_sha256": digest(press / "runtime_contract.json")}
        for tag, image in [("kPrint", "news-paid-strip"), ("lReread", "news-restored-strip")]:
            run = root / f"windows{number}{tag}"
            claims = {c["claim"] for c in read(run / "runtime_contract.json")["checks"]}
            require({"December 23 question and December 22 answer printed together",
                     "December 23 strip and three illustrated panels"} <= claims, tag + " dated copy")
            require((run / (image + ".jpg")).stat().st_size > 0, tag + " missing strip proof")
    if number >= 124:
        required = required | {
            "qCash": ("v4_cash_register", 23, None),
            "rProgress": ("v4_safe_progress", 20, None),
            "fGames": ("v4_counter_retry", 186, None),
        }
        counter = root / f"windows{number}fGames"
        require((counter / "declined-credit.jpg").stat().st_size > 0, "missing declined payment proof")
        claims = {c["claim"] for c in read(counter / "runtime_contract.json")["checks"]}
        require({"no unpaid start", "declined credit did not charge", "cabinet explains save failure",
                 "retry works at same cabinet", "one saved charge", "15 awards, 38 tickets"} <= claims,
                "missing checkout or award checks")
    if number >= 126:
        required = required | {"sCloset": ("v4_closet_pad", 15, None)}
        closet = root / f"windows{number}sCloset"
        for name in ("keyboard.jpg", "preview.jpg", "profile/OrisonV4Private/v4_closet.cfg"):
            require((closet / name).stat().st_size > 0, "missing dressing room evidence " + name)
    if number >= 129:
        required = required | {"tFinishes": ("v4_finishes", 28, None)}
        lighting = root / f"windows{number}tFinishes"
        for name in ("key.jpg", "rake.jpg"):
            require((lighting / name).stat().st_size > 0, "missing lighting check " + name)
        require(digest(lighting / "key.jpg") != digest(lighting / "rake.jpg"), "unchanged lighting")
        install_evidence = verify_install_evidence(site, number, fresh, client, package["sha256"])
        receipt = read(site / "finish-review.json")
        surfaces = {p: row for p, row in receipt["import_evidence"].items() if "recipe_match" in row}
        expected = read(Path(__file__).with_name("v4_finish_sources.json"))
        require(len(expected) == 24 and set(surfaces) == {name + ".import" for name in expected},
                "missing procedural maps")
        linked = {}
        for path, row in surfaces.items():
            require(row["source_sha256"] == expected[path.removesuffix(".import")] and
                    row["source_matches_cache"] and row["recipe_match"] and len(row["packed"]) == 1,
                    "source mismatch " + path)
            for binary, item in row["packed"].items():
                require(item["cache_match"], "import mismatch " + binary)
                linked["res://" + binary] = item["sha256"]
        require(len(linked) == 24 and linked == package["surfaces"], "procedural pack mismatch")
    if number >= 128:
        required = required | {"iYear": ("v4_counter_inserts", 392, "cCases")}
        annual = root / f"windows{number}iYear"
        live_claims = {row["claim"] for row in read(annual / "runtime_contract.json")["checks"]}
        for song in read(annual / "completed.json"):
            require(song + " camera ranges on live frames" in live_claims
                    and song + " range after bow" in live_claims, "missing range check for " + song)
        for insert in ("fizz", "till", "dance", "toast", "smoke"):
            require(insert + " present in live set" in live_claims, "missing insert " + insert)
    for tag, (expected, minimum, prior) in required.items():
        run = root / f"windows{number}{tag}"
        row = suite(run, expected, minimum, install)
        if prior:
            row["input_files_verified"] = checkpoint(root / f"windows{number}{prior}", run)
        results[tag] = row
    if number >= 116:
        check_press(root, number, package)
    year = root / f"windows{number}iYear"
    songs = read(year / "completed.json")
    singers = read(year / "singers.json")
    timing = {}
    if number >= 124:
        from summarize_concert_frames import summarize
        for performance in summarize(year):
            name = performance["song"]
            require(performance["intervals"].get("cut", {}).get("count", 0) > 0,
                    f"{name} has no timed camera changes")
            timing[name] = performance
    require(len(songs) == len(set(songs)) == 12 and set(songs) == set(singers), "missing shows")
    for month in range(1, 13):
        for shot in ("poster", "curtain", "credits"):
            require((year / f"{month:02d}-{shot}.jpg").stat().st_size > 0, f"{month} {shot}")
    mouths = [row[actor] for row in singers.values() for actor in ("lily", "adela_voss")]
    require(all(m["samples"] and not m["out_of_sync"] and not m["mismatch"]
                and (not m["voiced_cues"] or m["mesh"] > 0) for m in mouths), "voice samples")
    faults = {tag: row["engine_errors"] for tag, row in results.items() if row["engine_errors"]}
    return {"status": "FAIL" if faults else "PASS", "engine_errors": faults,
            "scope": "Local scripted coverage only. No blind, rights or distribution approval.",
            "setup_sha256": fresh["sha256"], "client_files": len(client), "suites": results,
            **({"installation": install_evidence} if number >= 129 else {}),
            **({"concert_timing": timing} if timing else {}),
            "checks": sum(row["checks"] for row in results.values()), "shows": songs,
            "singers": {key: sum(m[key] for m in mouths) for key in ("samples", "active", "mesh", "out_of_sync", "mismatch")}}


def review(root, number):
    report = _collect(root, number)
    require(report["status"] == "PASS", f"Engine errors in {list(report['engine_errors'])}")
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("number", type=int)
    args = parser.parse_args()
    report = _collect(args.root.resolve(), args.number)
    print(json.dumps(report, indent=2))
    raise SystemExit(0 if report["status"] == "PASS" else 1)
