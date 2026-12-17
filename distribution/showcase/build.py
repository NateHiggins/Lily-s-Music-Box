"""Build the isolated showcase on the existing qualified Windows full export.

Reuses imported resources and the matching executable/native extension as a unit.
The campaign export and the developer's save namespace are never modified.
"""
import argparse
import hashlib
import io
import json
import os
import re
from pathlib import Path
import shutil
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from windows_release_pck import ENTRY, HEADER, UINT32, Member, read_directory, read_exact

ROOT = Path(__file__).resolve().parents[2]
CHUNK = 4 * 1024 * 1024


def repaired_costume(original, imported):
    """Keep the qualified export's meshes and metadata. Only block 1 holds the stale decal UID."""
    def span(data):
        magic, mode, block, size, first, second = struct.unpack_from("<4s5I", data)
        if magic != b"RSCC" or block != 4096 or mode != 2:
            raise ValueError("Unexpected Godot costume compression")
        start = 16 + 4 * (size // block + 1) + first
        return start, start + second
    a, b = span(original)
    c, d = span(imported)
    return original[:20] + struct.pack("<I", d - c) + original[24:a] + imported[c:d] + original[b:]


# The decompressed scenes must differ by exactly the 8 bytes of the decal ID.
# v4_outfit_delta.gd checks this independently in Godot. Reject changed sources.
CAST_REPAIRS = {
    "mae_kessler__c_over.gltf-880d04e9e1620d220322a944c7c8e1c0.scn": (
        "63d24a80238417b5c01305bd8a98814b7a28a1348c9440af956af4064005197e",
        "a1870dcb1ce4467ea1e854f8197b5d2d9ab46ea51094ce53097529f623869c30"),
    "teresa_vale__b_over.gltf-a3560a3bb2103f0fb828773433882753.scn": (
        "50900228a8a666bd6fae595b9b934c3357afe4becd3582146628d1c5b2d74473",
        "db440b906dfa62d32e019d0a04087906b3a900ee91c569ec92ca3ceabefdfbd2"),
}


def cast_repairs(src, members):
    index = {m.path: m for m in members}
    for name, (before, after) in CAST_REPAIRS.items():
        path = ".godot/imported/" + name
        member = index["res://" + path]
        src.seek(member.offset)
        original = read_exact(src, member.size)
        digest = hashlib.sha256(original).hexdigest()
        if digest == after:
            continue
        if digest != before:
            raise ValueError(f"Review new base costume {name}")
        fixed = repaired_costume(original, (ROOT / "game" / path).read_bytes())
        if hashlib.sha256(fixed).hexdigest() != after:
            raise ValueError(f"Recheck imported decal block for {name} in Godot")
        yield path, fixed


def v4_native_notices(folder):
    """Bind the shared attribution to both actual Windows DLLs before shipping."""
    sdk = set()
    for component, source in (("hose_math", ROOT / "game/native/hose_math"),
                              ("voice_input", Path(__file__).parent / "receiver")):
        record = json.loads((source / "build_manifest.json").read_text(encoding="utf8"))
        dll = folder / f"orison_{component}.windows.x86_64.dll"
        if hashlib.sha256(dll.read_bytes()).hexdigest() != record["binary_sha256"]:
            raise ValueError(f"Review unrecognized native library {dll.name}")
        sdk.add((record["sdk_commit"], record["sdk_library_sha256"]))
    if len(sdk) != 1:
        raise ValueError("Review the different Godot C++ libraries before sharing credits")
    original = (folder / "THIRD_PARTY_NOTICES.txt").read_bytes()
    for title in (b"GODOT-CPP", b"LLVM libcxx", b"LLVM libcxxabi", b"LLVM libunwind"):
        if title + b" (hose_math native library)" not in original:
            raise ValueError(f"Review missing or changed native notice {title!r}")
    return original + (
        b"\r\n\r\nV4 WINDOWS NATIVE LIBRARIES\r\n"
        b"The Godot C++ and LLVM runtime notices above also cover the Windows\r\n"
        b"voice input library (orison_voice_input) alongside orison_hose_math.\r\n"
    )


def copy_play_guide(destination):
    folder = Path(__file__).parent
    launcher = "Open House rehearsal.cmd"
    shutil.copyfile(folder / launcher, destination / launcher)
    guide = (folder / "V4.md").read_text(encoding="utf8")
    controls = guide.split("## How to play\n", 1)[1].split("## Build and verification", 1)[0]
    text = controls.replace("**", "").replace("### ", "").strip()
    (destination / "Club and control reference.txt").write_text(text + "\n", encoding="utf-8-sig")
    cards = json.loads((ROOT / "game/showcase/v4/park_rides.json").read_text(encoding="utf8"))
    lines = ["ORISON    •    HOW TO PLAY", "", "Choose Play solo with Enter, A or a click. Pick How to play for pictures.",
             "In town, press Esc or Start. Pick How to play.", "Use the arrow keys or the pad to turn the page.",
             "These are the start keys. You can change keys in Settings.", ""]
    for n, (title, *signs) in enumerate(cards, 1):
        lines.append(f"{n:02d}   {title}")
        for _, name, first, second in signs:
            lines.extend(["", "   " + name, "   " + first, "   " + second])
        lines.extend(["", ""])
    lines.append("For more keys and club rules, see Club and control reference.txt.")
    (destination / "How to play.txt").write_text("\n".join(lines) + "\n", encoding="utf-8-sig")


def counted(stream):
    return read_exact(stream, UINT32.unpack(read_exact(stream, 4))[0])


def field(data):
    return UINT32.pack(len(data)) + data


V4_SCRIPTS = (
    "negative.gd", "negative_stage.gd", "negative_car.gd", "negative_audio.gd", "negative_tableaux.gd",
    "evening.gd", "cinema.gd", "concert.gd", "neighbour.gd", "playbill.gd", "station_guide.gd",
    "subtitles.gd", "skywatch.gd", "world.gd", "souvenir.gd", "arrange_room.gd", "enamel_plate.gd",
    "enamel_works.gd", "local.gd", "duplex.gd", "line_art.gd", "party_button.gd", "atelier.gd",
    "gramophone.gd", "pressings.gd", "record_player.gd",
    "news_desk.gd", "news_stands.gd", "news_reader.gd", "press_ink.gd", "press_call.gd", "night_edition.gd",
    "profile_write.gd", "closet.gd", "costume.gd", "trail.gd", "afterglow.gd", "plaza.gd",
    "pit.gd", "musician.gd", "my_part.gd", "bandstand.gd", "club.gd", "incident.gd",
    "handset.gd", "phone.gd", "switchboard.gd", "wyrm_link.gd",
    "cabinet_link.gd", "paper_link.gd", "paper_deck.gd", "midway_link.gd", "midway_deck.gd", "orbit_link.gd",
    "memory_link.gd", "memory_deck.gd", "memory_glass.gd",
    "post_link.gd", "post_deck.gd", "post_glass.gd",
    "lift_link.gd", "lift_deck.gd", "lift_glass.gd",
    "ticket_sides.gd", "record_beats.gd",
    "daybook.gd", "outing_score.gd", "outing_stops.json", "daily.gd", "across_town.gd",
    "park_signs.gd", "park_guide.gd", "park_rides.json",
    "ticket_book.gd", "midway_prizes.gd", "prize_booth.gd", "prize_display.gd",
    "midway_card_art.gd", "card_album.gd", "card_frame.gd",
    "prize_fireworks.gd", "prize_spark.gdshader",
    "relevo_link.gd", "open_line.gd", "open_marquee.gd", "sit_in.gd", "sit_in_bill.gd",
    "dream_link.gd", "walk_link.gd",
    "traffic_timetable.gd", "shared_avenue.gd", "avenue_service.gd",
    "express.gd", "doubles.gd", "club_pool.gd", "night_market.gd", "market_walk.gd", "market_blades.gd",
    "bath_link.gd", "bath_panel.gd", "bath_hall.gd", "bath_bathers.gd", "bath_walk.gd",
    "bath_water.gd", "baths.gd",
    "garden_link.gd", "garden_hall.gd", "garden_blooms.gd", "garden_roof.gd", "garden_bench.gd",
    "tower.gd", "tower_link.gd", "tower_panel.gd", "tower_hall.gd", "tower_operator.gd",
    "songpost_cabinet.gd", "worn_console.gd", "worn_link.gd", "worn_studio.gd",
    "songpost_link.gd", "songpost.gd", "band_shell.gd", "recital.gd", "matinee.gd", "matinee_board.gd", "photo_facade.gd",
)


def private_payload(scene_dir):
    """Keep the allowlist explicit, and flag newly referenced scripts before copying the pack."""
    payload = ("v4.tscn", *("v4/" + name for name in V4_SCRIPTS))
    references = set()
    for source in payload:
        text = (scene_dir / source).read_text(encoding="utf-8")
        references.update(re.findall(r"""res://showcase/(v4/[^"'\s]+\.gd)["']""", text))
    missing = references.difference(payload)
    if missing:
        raise ValueError(f"Private Table scripts missing from V4_SCRIPTS {sorted(missing)}")
    return payload


def project_settings(original, v4=False):
    stream = io.BytesIO(original)
    if stream.read(4) != b"ECFG":
        raise ValueError("Unexpected project settings")
    count, = UINT32.unpack(stream.read(4))
    values = {}
    for _ in range(count):
        key = counted(stream)
        values[key] = counted(stream)
    for key, text in {
        "application/config/version": "4.0-preview" if v4 else "1.0",
        "application/config/name": "Please Stay on the Line" if v4 else "Orison - Roof to Harukiya",
        "application/config/custom_user_dir_name": "OrisonV4Private" if v4 else "OrisonRoofToHarukiya",
        "application/run/main_scene": "res://showcase/v4.tscn" if v4 else "res://showcase/main.tscn",
    }.items():
        if key.encode() not in values:
            raise ValueError(key)
        data = text.encode()
        values[key.encode()] = UINT32.pack(4) + field(data) + bytes(-len(data) % 4)
    # Apply the balanced Forward+ profile before the first Vulkan viewport exists.
    for setting, value in {
        "rendering/anti_aliasing/quality/msaa_3d": 1,
        "rendering/lights_and_shadows/directional_shadow/size": 4096,
        "rendering/lights_and_shadows/positional_shadow/atlas_size": 4096,
        "rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality": 2,
        "rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality": 2,
    }.items():
        values[setting.encode()] = struct.pack("<II", 2, value)
    if v4:
        key = b"rendering/environment/subsurface_scattering/subsurface_scattering_quality"
        values[key] = struct.pack("<II", 2, 3)
        # Allow up to 240 animated neighbours across sixteen simultaneous views.
        values[b"rendering/limits/global_shader_variables/buffer_size"] = struct.pack("<II", 2, 524288)
    values[b"audio/driver/enable_input"] = struct.pack("<II", 1, 0)
    return b"ECFG" + UINT32.pack(len(values)) + b"".join(field(k) + field(v) for k, v in values.items())


def gateway_resources(game):
    # The qualified base export predates the stone gateway. Mounting checks
    # the source GLB hash and loads its imported scene. Ship both.
    yield "data/orison_v2/passage_gateway_ashlar_arch.json"
    yield "data/runtime_material_sets.json"
    arch = "assets/props/passage_gateway_ashlar_arch.glb"
    yield arch
    sources = [arch] + ["assets/building/textures/T_ai_materials_cast_stone_ashlar_" + kind + ".png"
                        for kind in ("albedo", "normal", "rough")]
    for source in sources:
        meta = source + ".import"
        yield meta
        paths = re.findall(r'^path(?:\.bptc)?="res://([^"]+)"', (game / meta).read_text(), re.M)
        if len(paths) != 1 or not paths[0].startswith(".godot/imported/"):
            raise ValueError("Missing Windows gateway import for " + source)
        yield paths[0]


def append_member(out, name, source):
    out.write(bytes(-out.tell() % 16))
    offset = out.tell()
    digest = hashlib.md5(usedforsecurity=False)
    while block := source.read(CHUNK):
        out.write(block)
        digest.update(block)
    return Member("res://" + name, offset, out.tell() - offset, digest.digest())


def put_member(out, directory, name, source):
    member = append_member(out, name, source)
    # A refreshed base can redirect a new script or scene to its old export.
    # Only remove redirects for files we actually replace.
    if name.endswith((".gd", ".tscn")):
        directory.pop(member.path + ".remap", None)
    if name.endswith(".gd"):
        directory.pop(member.path + "c", None)
    directory[member.path] = member


def verify_remaps(stream, entries, replacements):
    """Check all redirects, allowing the base's intentional runtime source copies."""
    paths = {row.path for row in entries}
    for source in replacements:
        if source.endswith((".gd", ".tscn")) and source + ".remap" in paths:
            raise ValueError(f"Stale redirect for {source}")
        if source.endswith(".gd") and source + "c" in paths:
            raise ValueError(f"Stale compiled script for {source}")
    for row in entries:
        if not row.path.endswith(".remap"):
            continue
        stream.seek(row.offset)
        data = read_exact(stream, row.size).decode("utf-8")
        targets = re.findall(r'^\s*path\s*=\s*"([^"]+)"\s*$', data, re.M)
        if len(targets) != 1:
            raise ValueError(f"Invalid redirect in {row.path}")
        if targets[0] not in paths:
            raise ValueError(f"Dangling redirect {row.path} -> {targets[0]}")


def visitor_outfits():
    source = (ROOT / "game/showcase/supper_club.gd").read_text(encoding="utf-8")
    block = re.search(r"const OUTFITS := (\{.*?\n\})", source, re.S)
    if not block:
        raise ValueError("Missing V3 visitor wardrobe")
    return json.loads(re.sub(r",\s*}", "}", block.group(1)))


def copy_showcase_base(src, out, members, base, *, v4=False, finishes=()):
    # Imported textures have separate metadata and payloads. Preserve a
    # payload whenever even one retained import points at it.
    cast_source = (ROOT / "game/showcase/bar.gd").read_text(encoding="utf-8")
    cast_line = re.search(r"^const GUESTS := (\[.*\])$", cast_source, re.MULTILINE)
    if not cast_line:
        raise ValueError("Missing Harukiya guest roster")
    cast = set(json.loads(cast_line.group(1))) | {"adela_voss", "mina_vale", "shared"}
    # The V3 walking company shares the same roster as the wardrobe diagnostic.
    outfits = visitor_outfits()
    cast.update(outfits)
    paths = {row.path.removeprefix("res://") for row in members}
    for actor, parts in outfits.items():
        stem = f"assets/characters/cast/{actor}/{actor}"
        for suffix in ["", *("__" + part for part in parts)]:
            model = stem + suffix + ".gltf"
            if model not in paths and model + ".import" not in paths:
                raise ValueError(f"Base missing scheduled visitor resource {model}")
    omitted = set()
    required_imports = set()
    discarded_imports = set()
    for row in members:
        name = row.path.removeprefix("res://")
        remove = name.startswith(("assets/dream/incarnations/", "assets/memory_art/"))
        # Unused campaign title bed. No source master recorded. Let the
        # shared-import pass below retain any payload still needed elsewhere.
        if v4 and name in ("assets/audio/music/title/three_am_radiator.ogg",
                           "assets/audio/music/title/three_am_radiator.ogg.import"):
            remove = True
        if name.startswith("assets/characters/cast/"):
            remove = name.split("/")[3] not in cast
        if name.startswith("assets/ui/comics/strips/"):
            remove = name.rsplit("/", 1)[-1] != "1929-11-09.webp.import"
        if remove:
            omitted.add(row.path)
        if name.endswith(".import"):
            src.seek(row.offset)
            metadata = read_exact(src, row.size)
            target = discarded_imports if remove else required_imports
            target.update(p.decode() for p in re.findall(rb'"(res://\.godot/imported/[^"]+)"', metadata))
    # Omit the actual bytes as well as the directory entry for each replacement.
    # Keep the original .import path and UID used by the compiled rooms.
    replaced = {"res://" + name for name, _ in finishes}
    if not replaced <= (required_imports & {row.path for row in members}) or len(replaced) != len(finishes):
        raise ValueError("V4 finish paths disagree with the Windows base")
    omitted.update(replaced)
    omitted.update(discarded_imports - required_imports)
    src.seek(0)
    out.write(read_exact(src, base))
    copied = {}
    directory = {}
    skipped_bytes = 0
    for row in sorted(members, key=lambda entry: entry.offset):
        if row.path in omitted:
            skipped_bytes += row.size
            continue
        location = (row.offset, row.size)
        if location not in copied:
            out.write(bytes(-out.tell() % 16))
            copied[location] = out.tell()
            src.seek(row.offset)
            remaining = row.size
            while remaining:
                count = min(CHUNK, remaining)
                out.write(read_exact(src, count))
                remaining -= count
        directory[row.path] = row._replace(offset=copied[location])
    print(f"Showcase excluded {len(omitted)} unused members ({skipped_bytes:,} source bytes)")
    return directory


STATIONERY = ("nwc_click.ogg", "nwc/waltz.ogg", "nwc/card.ogg",
              "nwc/paper.ogg", "nwc/key.ogg", "nwc/spring.ogg")
MIDWAY = ("midway/bell.wav",)
CABINET_FILES = ("mutoscope_print.gdshader", "arcade_works.glb", "arcade_works.gd", "arcade_hands.gd", "gloves.gd", *STATIONERY, *MIDWAY, "paper_jam.gd", "lily_midway.gd", "midway_track.gd",
                 "guest_cabinet.gd", "encore.gd", "encore_counter.gd", "encore_cabinet.gd",
                 "programme.gd", "programme.json", "cabinet_screen.gdshader")


def pack_cabinet_media(scene_dir, put):
    # Runtime reads these by path, bypassing the editor import cache.
    for name in (*STATIONERY, *MIDWAY):
        with (scene_dir / name).open("rb") as resource:
            put("showcase/" + name, resource)


def verify_cabinets(pack, scene_dir, required=CABINET_FILES, supplemental=()):
    """Read back the actual pack index before replacing a working installation."""
    with pack.open("rb") as stream:
        _, entries = read_directory(stream)
        pending = {"res://showcase/" + key: scene_dir / key for key in required}
        pending.update({"res://" + name: path for name, path in supplemental})
        verify_remaps(stream, entries, pending)
        seen = set()
        for member in entries:
            if member.path not in pending:
                continue
            source = pending[member.path]
            if member.path in seen or member.size != source.stat().st_size:
                raise ValueError(f"Duplicate or wrong size for {member.path}")
            stream.seek(member.offset)
            if read_exact(stream, member.size) != source.read_bytes():
                raise ValueError(f"Stale showcase file {member.path}")
            seen.add(member.path)
        if pending.keys() - seen:
            raise ValueError(f"Missing showcase files {sorted(pending.keys() - seen)}")


# These resources changed after the qualified full export. Keep the list
# explicit so a build never sweeps private campaign assets into the demo.
SHOWCASE_DATA = (
    "data/characters/harukiya_staff_standing_columns.json",
    "data/apartment_life_profiles.json", "data/dialogue/akane.json",
    "data/door_key_policy.json", "data/kitchen/cookbook.json",
    "data/music_catalog.json", "data/opinions/akane.json",
    "data/orison_v2/entry_vestibule.json", "data/resident_hero_models.json",
    "data/resident_motives.json", "data/resident_schedules.json",
    "data/weather/resident_weather.json",
)


def wardrobe_resources(game, project):
    """Pair the fitted stage tops with their verified Godot scene imports."""
    for actor in ("cast/adela_voss", "lily", "stacy"):
        stem = actor.split("/")[-1] + "__p_top"
        model = f"assets/characters/{actor}/{stem}.gltf"
        geometry = model[:-5] + ".bin"
        original = (project / model).read_bytes()
        if (json.loads(original) != json.loads((game / model).read_bytes())
                or (project / geometry).read_bytes() != (game / geometry).read_bytes()):
            raise ValueError(f"Wardrobe source mismatch for {actor}")
        scene = f".godot/imported/{stem}.gltf-{hashlib.md5(('res://' + model).encode()).hexdigest()}.scn"
        if f'path="res://{scene}"' not in (project / (model + ".import")).read_text():
            raise ValueError(f"Unexpected scene path for {actor}")
        imported = project / scene
        hashes = imported.with_suffix(".md5").read_text()
        for key, payload in (("source", original), ("dest", imported.read_bytes())):
            if f'{key}_md5="{hashlib.md5(payload).hexdigest()}"' not in hashes:
                raise ValueError(f"Stale {key} import for {actor}. Reimport the fitted stage tops.")
        yield model, game / model
        yield geometry, game / geometry
        yield scene, imported


def finish_resources(project):
    """Check the original V4 recipes against the Windows-only Godot imports."""
    if project is None:
        raise ValueError("For V4, supply --finish-project as described in distribution/showcase/README.md")
    sources = json.loads(Path(__file__).with_name("v4_finish_sources.json").read_bytes())
    if len(sources) != 24:
        raise ValueError("Incomplete V4 finish source inventory")
    for source, sha in sources.items():
        raw = (project / source).read_bytes()
        if hashlib.sha256(raw).hexdigest() != sha:
            raise ValueError("Wrong procedural surface " + source)
        meta = (project / (source + ".import")).read_text()
        paths = re.findall(r'^path.bptc="res://([^"]+)"', meta, re.M)
        if len(paths) != 1 or not re.fullmatch(
                r"\.godot/imported/" + re.escape(Path(source).name) + r"-[0-9a-f]{32}\.bptc\.ctex", paths[0]):
            raise ValueError("Expected one Windows texture for " + source)
        binary = project / paths[0]
        stamp = binary.with_suffix("").with_suffix(".md5").read_text()
        for key, data in (("source", raw), ("dest", binary.read_bytes())):
            if f'{key}_md5="{hashlib.md5(data, usedforsecurity=False).hexdigest()}"' not in stamp:
                raise ValueError(f"Stale finish {key} for {source}")
        yield paths[0], binary


def build(base_dir, destination, exhibits, hushbreakers, wardrobe_project=None, v4=False, finish_project=None):
    finishes = list(finish_resources(finish_project)) if v4 else []
    # Ship only the approved showcase/playtest payload, outside the public tree.
    files = {
        "Hushbreakers.pck": "60447dc2cdd97fa989056ea472b980fb0c2f7aa4dcb7e9eff82449fc53f6b0b4",
        "NOTICES.txt": "743a19d86fb186fd9eaee148c6c15d8e2163380bef587221cc02f689043e5e19",
    }
    for name, expected in files.items():
        if hashlib.sha256((hushbreakers / name).read_bytes()).hexdigest() != expected:
            raise ValueError(f"Incorrect Hushbreakers showcase file: {name}")
    base_dir = base_dir.resolve()
    destination = destination.resolve()
    if v4 and destination.exists() and any(destination.iterdir()):
        raise ValueError("Use a new empty directory for the private V4 preview")
    if base_dir == destination:
        raise ValueError("Provide a separate output directory")
    if not exhibits.is_dir():
        raise FileNotFoundError("The reading exhibit directory is missing")
    # The supplemental art directory is private. Package only the selected issue,
    # newspaper and loading still, even if extra production proofs sit beside them.
    exhibit_names = ["presentation/curtain.jpg", "presentation/skyline.jpg", "speaker/front.webp", "speaker/back.webp"]
    exhibit_names.extend(f"lilith_01/page_{number:02}.jpg" for number in range(1, 10))
    # Ashcan No. 1, dropped under the far bar stool: the face plus however many
    # pages are drawn so far (readables.gd counts page_01 upward).
    exhibit_names.append("no_charge/face.webp")
    exhibit_names.extend(sorted(path.relative_to(exhibits).as_posix() for path in (exhibits / "no_charge").glob("page_[0-9][0-9].webp")))
    media = [exhibits / name for name in exhibit_names]
    absent = [str(path) for path in media if not path.is_file()]
    if absent:
        raise FileNotFoundError(", ".join(absent))
    scene_dir = ROOT / "game/showcase"
    outfits = list(wardrobe_resources(ROOT / "game", wardrobe_project or ROOT / "game"))
    required = (*CABINET_FILES, "ward_paint.gd", "ward_type.webp",
                "loose_change.gd", "carpetbag.gd", "errands.gd", "neighbour_shifts.gd", "visit_log.gd", "world_prompt.gd", "vantry_light.gd", "ward_detail.gd", "ward_night_shift.gd", "quarter.gd", "quarter.glb", "ward_paths.gd", "ward_calls.gd", "ward_room.gd", "ward_horizon.gd", "ward_salon.gd", "ward_lindy.gd", "high_heels.ogg", "ward_annex.gd", "ward_row.gd", "ward_guide.gd", "ward_links.gd", "tenement.gd", "dream_reel.gd", "season_dress.gd", "cloudburst.gd", "cloudburst.json", "season.json", "record_shelf.json",
                "main.tscn", "main.gd", "roof.gd", "street.gd", "ink_local.gd", "ink_commute.gd", "local_paint.gdshader", "bodega.gd", "bodega_provisions.gd", "grocery_lids.gdshader", "bodega_rear.gd", "grocery_cast.gd", "tally.gd", "grocery_stock.gd", "grocery_finish.gdshader", "rubber_street.gd", "bar.gd",
                "akane_games.gd", "oni_guest.gd", "oni_guest.scn", "audience18.gd", "supper_club.gd", "supper_club.gdshader",
                "observatory.gd", "gallery.gd", "arcade_foundry.gd", "arcade_thresholds.gd", "arcade_glass.gdshader", "arcade_wax.gdshader", "signwriting.gd", "shop_enamel.gdshader", "printers_cat.gdshader", "cabinet_attract.gd", "hushbreakers.gd", "observatory.glb", "gallery.glb", "station.glb", "encore_print.gdshader",
                "ink_city.gd", "ink_tread.gd", "ink_stage.gd", "ink_street.gd", "ink_roof.gd", "ink_skyline.gd", "ink_arcade.gd", "ink_city.glb",
                "ink_band.glb", "ink_band.gd", "ink_coaster.gd", "ink_band.gdshader", "ink_line.gdshader", "seam_water.gdshader",
                "trio.glb", "instrument_action.gd", "piano_notes.json", "rainbow_cards.json",
                "rainbow_round.gd", "rainbow_dart.glb", "rainbow_dart.gdshader",
                "live_set.gd", "pool_table.gd", "house_cue.glb", "house_cue.gdshader", "gloves.gd", "ink_glove.glb", "glove_fill.gdshader", "glove_outline.gdshader", "roof_vantry.gd", "vantry_idle.gd",
                "post_bar.gd", "preferences.gd", "bar_creatures.gd", "readables.gd", "frontage.gd",
                "road_markings.gdshader", "roof_finishes.gd", "pause_card.gd", "showcase_world.gd", "jukebox.gd", "stacy_bar.gd",
                "patron_banter.gd", "showcase_lines.gd", "vantry_escort.gd", "patron_vantry_lines.json",
                "scope_commentary.gd", "scope_city_sights.gd", "scope_sky_sights.gd", "scope_lines.json")
    if v4:
        required += private_payload(scene_dir)
        required += ("bodega_stock.res", "human_skin.gd", "skin_response.png", "skin_grain.png",
                     "stage_couture.gd", "stage_silk.gdshader", "midnight_adela_voss.stage",
                     "midnight_lily.stage", "midnight_stacy.stage")
        from receiver.build import verify_dll
        receiver = verify_dll()
        descriptor = Path(__file__).with_name("receiver") / "orison_voice_input.gdextension"
    missing = [name for name in required if not (scene_dir / name).is_file()]
    if missing:
        raise FileNotFoundError(", ".join(missing))
    destination.mkdir(parents=True, exist_ok=True)
    destination_pack = destination / "Orison.pck"
    temporary = destination_pack.with_suffix(".building")
    with (base_dir / "PleaseRemainOnTheLine.pck").open("rb") as src, temporary.open("wb") as out:
        _, members = read_directory(src)
        src.seek(0)
        header = list(HEADER.unpack(read_exact(src, HEADER.size)))
        base = header[-2]
        originals = {m.path: m for m in members}
        project = originals["res://project.binary"]
        src.seek(project.offset)
        settings = project_settings(read_exact(src, project.size), v4=v4)
        if v4:
            extension_list = ".godot/extension_list.cfg"
            member = originals["res://" + extension_list]
            src.seek(member.offset)
            entries = read_exact(src, member.size).splitlines()
            entry = ("res://native/receiver/" + descriptor.name).encode()
            if entry not in entries:
                entries.append(entry)
        originals = copy_showcase_base(src, out, members, base, v4=v4, finishes=finishes)
        for name, replacement in finishes:
            with replacement.open("rb") as resource:
                put_member(out, originals, name, resource)
        supplemental = outfits + finishes
        def put(name, resource):
            put_member(out, originals, name, resource)
            if name.endswith((".gd", ".tscn")):
                supplemental.append((name, ROOT / "game" / name))
        put("project.binary", io.BytesIO(settings))
        if v4:
            for path, fixed in cast_repairs(src, members):
                put(path, io.BytesIO(fixed))
            put(extension_list, io.BytesIO(b"\n".join(entries) + b"\n"))
            put("native/receiver/" + descriptor.name, io.BytesIO(descriptor.read_bytes()))
        # Use the preview's current world factory with the original imported
        # engine resources. The standard inspector still selects the V2 world.
        for path, source in outfits:
            if path.startswith(".godot/") and "res://" + path not in originals:
                raise ValueError(f"Base export lacks {path}")
            with source.open("rb") as resource:
                put(path, resource)
        for path in (*SHOWCASE_DATA, *gateway_resources(ROOT / "game")):
            with (ROOT / "game" / path).open("rb") as resource:
                put(path, resource)
        for script in ("scripts/building/orison_v2_gateway_ashlar_arch.gd",
                       "scripts/building/orison_v2_fitting_collision_cache.gd",
                       "scripts/building/orison_v2_ground.gd",
                       "scripts/building/orison_v2_bar_region.gd",
                       "scripts/building/WeatherManager.gd",
                       "scripts/game/prologue_death_skyline.gd", "scripts/game/prologue_temporal_sky.gd",
                       "scripts/building/orison_v2_photo_portraits.gd",
                       "scripts/building/orison_v2_passage_region.gd", "scripts/generated/material_sets.gd",
                       "scripts/player/first_person_hose_arm.gd", "scripts/building/roof_weather_preview.gd", "scripts/building/orison_v2_bar_gallery.gd",
                       "scripts/characters/harukiya_show_contacts.gd",
                       "scripts/characters/harukiya_show_session.gd",
                       "scripts/characters/harukiya_show_transport.gd",
                       "scripts/characters/face_controller.gd", "scripts/characters/harukiya_show_pose.gd",
                       "scripts/characters/harukiya_staff_profile_binding.gd",
                       "scripts/game/resident_conversations.gd",
                       # The pause card's Controls screen lists only the showcase's actions (FR-04).
                       "scripts/ui/controls_remap_panel.gd"):
            with (ROOT / "game" / script).open("rb") as resource:
                put(script, resource)
        if v4:
            # Refresh the press even when the base predates the editorial year.
            press = ROOT / "game/data/newspapers"
            photos = json.loads((press / "pictures.json").read_text(encoding="utf-8"))
            prints = {entry["image"].removeprefix("res://data/newspapers/plates/")
                      for entry in photos["features"]
                      if entry["image"].startswith("res://data/newspapers/plates/")}
            if any(Path(name).name != name or Path(name).suffix not in {".png", ".webp"} for name in prints):
                raise ValueError("Invalid newspaper print")
            for path in sorted(press.glob("*.json")) + [press / "plates" / name for name in sorted(prints)]:
                with path.open("rb") as resource:
                    put(path.relative_to(ROOT / "game").as_posix(), resource)
        calendar = json.loads((scene_dir / "season.json").read_text(encoding="utf-8"))
        if len(calendar) != 12:
            raise ValueError("Incomplete performance calendar")
        for song in calendar:
            with (scene_dir / "posters" / (song + ".webp")).open("rb") as resource:
                put("showcase/posters/" + song + ".webp", resource)
        atlas = "assets/props/harukiya_prints.webp"
        with (ROOT / "game" / atlas).open("rb") as resource:
            put(atlas, resource)
        for shader in ("shaders/skywatch_stars.gdshaderinc", "shaders/queens_weather_sky.gdshader",
                       "shaders/sky_spectacle.gdshaderinc", "shaders/cel_style.compute",
                       "shaders/comic_world.compute"):
            with (ROOT / "game" / shader).open("rb") as resource:
                put(shader, resource)
        for path in sorted((ROOT / "game/showcase").iterdir()):
            if path.name == "v4.tscn" and not v4:
                continue
            if path.name in required or path.suffix in (".gd", ".tscn", ".gdshader", ".json"):
                with path.open("rb") as resource:
                    put("showcase/" + path.name, resource)
        if v4:
            traffic = "scripts/building/orison_v2_street_traffic.gd"
            with (ROOT / "game" / traffic).open("rb") as resource:
                put(traffic, resource)
            for name in V4_SCRIPTS:
                with (scene_dir / "v4" / name).open("rb") as resource:
                    put("showcase/v4/" + name, resource)
            reels = ("car mirror company work home improvement freedom portrait revisions "
                     "collection phone roof bell clack tap shutter wind stamp ring lift "
                     "vantry1 vantry2 bird price host1 host2 host3 corridor1 corridor2 "
                     "mirror_line improv_line freedom_line portrait_line")
            for stem in reels.split():
                name = f"v4/negative/{stem}.ogg"
                with (scene_dir / name).open("rb") as resource:
                    put("showcase/" + name, resource)
        pack_cabinet_media(scene_dir, put)
        scope_lines = json.loads((scene_dir / "scope_lines.json").read_bytes())
        encounters = json.loads((scene_dir / "patron_vantry_lines.json").read_bytes())
        residents = json.loads((scene_dir / "quarter_lines.json").read_bytes())
        recordings = {
            "quarter_voice": [f"{i}_{take}" for i, row in enumerate(residents)
                              for take in [*range(len(row["lines"])), "cue"]],
            "scope_voice": list(scope_lines),
            "bar_voice": [line["id"] for line in encounters["lines"]],
        }
        for folder, keys in recordings.items():
            if len(keys) != len(set(keys)):
                raise ValueError(f"Duplicate recording in {folder}")
            for key in sorted(keys):
                if not re.fullmatch(r"[a-z0-9_]+", key):
                    raise ValueError(f"Invalid recording id {key!r}")
                voice = f"{folder}/{key}.ogg"
                with (scene_dir / voice).open("rb") as resource:
                    put("showcase/" + voice, resource)
        for path in media:
            with path.open("rb") as resource:
                put("showcase/exhibits/" + path.relative_to(exhibits).as_posix(), resource)
        out.write(bytes(-out.tell() % 16))
        header[-1] = out.tell()
        out.write(UINT32.pack(len(originals)))
        for name, member in sorted(originals.items()):
            path = name.removeprefix("res://").encode()
            out.write(field(path + bytes(-len(path) % 4)))
            out.write(ENTRY.pack(member.offset - base, member.size, member.checksum, 0))
        out.seek(0)
        out.write(HEADER.pack(*header))
    verify_cabinets(temporary, scene_dir, required, supplemental)
    for name in files:
        shutil.copyfile(hushbreakers / name, destination / name)
    os.replace(temporary, destination_pack)
    if v4:
        copy_play_guide(destination)
        shutil.copyfile(scene_dir / "v4/outing_stops.json", destination / "outing_stops.json")
        shutil.copyfile(ROOT / "game/data/dead_letters.json", destination / "dead_letters.json")
        for table in ("street_traffic.json", "street_trams.json"):
            shutil.copyfile(ROOT / "game/data/orison_v2/exterior" / table, destination / table)
        shutil.copyfile(receiver, destination / receiver.name)
        for helper in (
            "orison_club.py", "club_house.py", "club_pool.py", "club_desk.py",
            "club_voice.py", "club_wyrm.py", "club_paper.py", "paper_physics.py", "club_dreams.py",
            "club_walk.py", "club_midway.py", "club_relevo.py", "club_open.py", "club_sets.py",
            "club_orbit.py", "club_outings.py", "club_calendar.py", "club_traffic.py",
            "club_avenue.py", "club_memory.py", "club_post.py", "club_lift.py",
        ):
            shutil.copyfile(Path(__file__).with_name(helper), destination / helper)
    shutil.copyfile(base_dir / "PleaseRemainOnTheLine.exe", destination / "Orison.exe")
    shutil.copyfile(Path(__file__).with_name("employment-contact.txt"), destination / "employment-contact.txt")
    for name in ("orison_hose_math.windows.x86_64.dll", "LICENSE.txt", "THIRD_PARTY_NOTICES.txt"):
        shutil.copyfile(base_dir / name, destination / name)
    if v4:
        (destination / "THIRD_PARTY_NOTICES.txt").write_bytes(v4_native_notices(destination))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("base_dir", "destination"):
        parser.add_argument(name, type=Path)
    parser.add_argument("--exhibits", type=Path, required=True)
    parser.add_argument("--hushbreakers", type=Path, required=True)
    parser.add_argument("--wardrobe-project", type=Path, help="Godot project containing matching stage top imports")
    parser.add_argument("--finish-project", type=Path, help="Isolated imported V4 surfaces (required for --v4)")
    parser.add_argument("--v4", action="store_true", help="Opt in to the V4 multiplayer preview")
    build(**vars(parser.parse_args()))
