"""Generate Godot's prop-material contract from the shared material catalog.

The catalog mapping and each texture set's metadata own physical scale and
texture identity.  This file owns only runtime optical behaviour, plus a
small, named set of temporary visual locks that preserve the approved prop
appearance while those old library plates are reviewed one family at a time.
"""
from __future__ import annotations

import json
import hashlib
import re
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "art/data/material_catalog.json"
MAPPING = ROOT / "art/textures/catalog_mapping.json"
MANIFESTS = (ROOT / "art/data/runtime_material_sets.json",
             ROOT / "game/data/runtime_material_sets.json")
GDSCRIPT = ROOT / "game/scripts/generated/material_sets.gd"
GODOT_TEXTURES = ROOT / "game/assets/building/textures"

# Runtime users, and only runtime-specific optical policy.  Metallic defaults
# to the catalog. Roughness defaults to 1.0 because StandardMaterial multiplies
# its authored roughness map by this value; selected finishes deliberately cap
# that response. No texture path or physical scale is authored here.
RUNTIME_POLICY = {
    'resident_adela_voss': {"normal_scale": 0.35},
    "city_grey_brick": {"normal_scale": 1.0},
    "city_slate": {"normal_scale": 1.0},
    "city_roof_clay": {"normal_scale": 1.0},
    "cast_stone_ashlar": {"normal_scale": 1.0},
    "weather_frog_skin": {"normal_scale": 1.0},
    'resident_evelyn_marsh': {"normal_scale": 0.35},
    'resident_teresa_vale': {"normal_scale": 0.35},
    'resident_mina_vale': {"normal_scale": 1.0},
    'resident_lena_ortiz': {"normal_scale": 0.35},
    'resident_juno_kells': {"normal_scale": 0.35},
    'resident_malcolm_reed': {"normal_scale": 0.35},
    'resident_omar_bell': {"normal_scale": 0.35},
    'resident_rhea_sato': {"normal_scale": 0.35},
    'resident_peter_wren': {"normal_scale": 0.35},
    'resident_cam_ortiz': {"normal_scale": 0.35},
    'resident_noel_price': {"normal_scale": 0.35},
    'resident_transient_guests': {"normal_scale": 0.35},
    'resident_nadia_quell': {"normal_scale": 0.35},
    'resident_cal_dwyer': {"normal_scale": 0.35},
    'resident_iris_bell': {"normal_scale": 0.35},
    'resident_sacha_reed': {"normal_scale": 0.35},
    'resident_jonah_price': {"normal_scale": 0.35},
    'resident_mae_kessler': {"normal_scale": 0.35},
    "player_doodle": {},
    "nook_woven_wool": {"normal_scale": 1.0},
    'stove_clinker': {"normal_scale": 1.0},
    'stove_lime': {"normal_scale": 1.0},
    'fire_cabinet_enamel': {"normal_scale": 1.0},
    'fire_cabinet_lining': {"normal_scale": 1.0},
    'fire_hardware_steel': {"normal_scale": 1.0},
    'glass_drawn_expressive': {"normal_scale": 1.0},
    'glass_reeded': {"normal_scale": 1.0},
    'glass_cut': {"normal_scale": 1.0},
    'glass_frosted': {"normal_scale": 1.0},
    "limewash_plaster": {},
    "arcade_terrazzo": {"normal_scale": 1.0},
    "arcade_terrazzo_dark": {"normal_scale": 1.0},
    "arcade_brick_face": {"normal_scale": 1.0},
    "arcade_brick_bond": {"normal_scale": 1.0},
    "arcade_lime_mortar": {"normal_scale": 1.0},
    "site_softwood": {"normal_scale": 1.0},
    "site_softwood_endgrain": {"normal_scale": 1.0},
    "washer_zinc": {}, "washer_enamel": {}, "washer_brass": {}, "washer_rubber": {},
	"bath_wall_tile": {}, "bath_floor_tile": {},
    "graphited_packing": {}, "radiator_cast_iron": {}, "radiator_service_brass": {},
    "door_brass": {},
    "faucet_nickel": {},
    "door_oak": {},
    "door_paint": {},
    "water_clear": {},
    "leather_worn": {}, "mineral_scale": {},
    "toast_crumb": {},
    "plaster_stained": {}, "floor_oak": {}, "ceramic": {}, "subway_tile": {},
    "concrete": {}, "limestone": {}, "asphalt": {}, "roof_bitumen": {}, "terrazzo": {}, "stair": {}, "brick": {},
    "countertop": {},
    "book_burgundy": {"normal_scale": 1.0}, "book_green": {"normal_scale": 1.0}, "book_navy": {"normal_scale": 1.0},
    "book_ochre": {"normal_scale": 1.0}, "book_teal": {"normal_scale": 1.0}, "book_brown": {"normal_scale": 1.0},
    "enamel": {}, "enamel_appliance": {}, "appliance": {},
    "metal": {}, "chrome": {}, "iron_neutral": {}, "zinc_quiet": {},
    "bakelite": {"normal_scale": 1.0}, "cast_iron": {"roughness_multiplier": 0.60},
    "soot": {"roughness_multiplier": 0.90},
    "fx_grease": {"roughness_multiplier": 0.78, "alpha": True,
                  "generated": True, "meters_per_tile": 0.70},
    "brass": {},
    "brass_dull": {"roughness_multiplier": 0.52},
    "nickel_plated": {"roughness_multiplier": 0.82},
    # Tarnished silvering, not polished chrome: with no reflections on the
    # Compatibility renderer, metallic 0.78 / roughness 0.18 rendered every
    # medicine-cabinet mirror as a black void (the flat-metal lesson â€” the
    # surface reflects the room's light away from the eye). Worn mercury
    # glass behaves like its haze: metallic drops in the manifest (0.35)
    # and the roughness response rises here.
    "mirror_aged": {"roughness_multiplier": 0.45},
    "mica_heater": {}, "rubber_aged": {"roughness_multiplier": 0.82},
    "zinc_liner": {"roughness_multiplier": 0.82},
    "copper_aged": {"roughness_multiplier": 0.58},
    "porcelain": {}, "porcelain_fixture": {},
    "wood_dark": {}, "timber": {}, "tank_staves": {}, "plywood": {}, "fabric_warm": {}, "linen": {},
    # Arcade awning canvas (Lily, arcade_awning_real_20261201).
    "awning_canvas_stripe": {},
    # Deliberate semantic alias, not a visual lock: rubberized duck keeps the
    # approved clean linen weave but has its own tint and waxed optical policy.
    # The rejected linen_aged AI plate carried a fixture-sized horizontal fold.
    "shower_duck": {"roughness_multiplier": 0.62,
                    "runtime_alias": "linen"},
    "paper": {}, "trim": {}, "plant": {}, "terracotta": {}, "soil": {}, "brass_bright": {},
    "bronze": {}, "bronze_sheet": {}, "galvanized_roof": {}, "beacon_lacquer": {}, "car_paint": {}, "oak_quartered": {}, "oak_work_surface": {},
    "milk_glass": {}, "bakelite_black": {}, "terrazzo_dark": {},
    "brass_mesh": {}, "indicator_enamel": {},
    "iron_blackened": {}, "billiard_resin": {}, "smoked_plaster": {},
    # Period drapery (design/ORISON_DRAPERY_2026-10-24.md, art/tools/build_drapery_fabrics.py).
    "monks_cloth": {}, "velour": {}, "ninon": {},
    'floor_oak_b': {"normal_scale":0.35,"roughness_channel":"green"},
    'quarry_tile_b': {"normal_scale":0.35,"roughness_channel":"green"},
    'linoleum_b': {"normal_scale":0.35,"roughness_channel":"green"},
    'terrazzo_b': {"normal_scale":0.35,"roughness_channel":"green"},
    'concrete_b': {"normal_scale":0.35,"roughness_channel":"green"},
}

# These are compatibility locks, not a second silent material catalog. They
# name the old approved runtime plate and scale explicitly, are emitted into
# the manifest, and are expected to disappear at the visual approval gates in
# TEXTURE_REPAIR_AND_PERFORMANCE_PLAN.md. New keys may not be added here.
VISUAL_LOCKS = {
    "enamel": ("T_library_appliances_aged_enamel_worn_enamel", 1.00),
    "appliance": ("T_library_appliances_aged_enamel_worn_appliance", 1.00),
    "metal": ("T_library_appliances_galvanized_metal_worn_metal", 0.90),
    "chrome": ("T_library_appliances_brushed_steel", 0.80),
    "brass": ("T_library_metals_aged_brass", 0.50),
    "brass_dull": ("T_ai_materials_brass_dull", 0.50),
    "porcelain": ("T_library_furniture_porcelain", 0.90),
    "wood_dark": ("T_library_furniture_walnut", 1.20),
    "fabric_warm": ("T_library_furniture_upholstery_rust", 0.70),
    "linen": ("T_library_furniture_linen", 0.60),
    "paper": ("T_library_furniture_aged_paper", 0.50),
    "trim": ("T_library_architectural_painted_trim", 1.20),
    "plant": ("T_library_organic_leaf_surface", 0.50),
    # Soot already uses the canonical plate, but its prop scale is awaiting
    # the hand-scale soot-deposit split and therefore remains visually locked.
    "soot": ("T_ai_materials_soot_worn_soot", 0.55),
}


def _read_json(path: Path) -> dict:
    with path.open(encoding="utf-8") as fh:
        return json.load(fh)


def _metadata_for(mapped: str) -> dict:
    base = ROOT / "art/textures" / mapped
    for name in ("material.json", "asset.json"):
        path = base / name
        if path.is_file():
            return _read_json(path)
    raise RuntimeError("material metadata missing: %s" % mapped)


def _canonical_files(key: str) -> list[str]:
    mapped = str(_read_json(MAPPING).get(key, ""))
    # Library plates already ship under their catalog path. Resolve that
    # identity directly instead of inventing an AI-stage copy of the asset.
    stem = "T_" + mapped.replace("/", "_") if mapped.startswith("library/") \
        else "T_ai_materials_" + key
    return ["%s_%s.png" % (stem, suffix)
            for suffix in ("albedo", "rough", "normal")]


def _runtime_alias_files(key: str) -> tuple[list[str], float]:
    """Reuse one approved plate without pretending two finishes are one key."""
    if key in VISUAL_LOCKS:
        stem, runtime_mpt = VISUAL_LOCKS[key]
        normal_stem = re.sub(r"_worn_[^_]+$", "", stem)
        return ([stem + "_albedo.png", stem + "_rough.png",
                 normal_stem + "_normal.png"], runtime_mpt)
    mapped = _read_json(MAPPING).get(key)
    if not mapped:
        raise RuntimeError("runtime alias has no catalog mapping: %s" % key)
    return _canonical_files(key), float(_metadata_for(mapped)["meters_per_tile"])


def build_contract() -> dict:
    catalog = _read_json(CATALOG)
    mapping = _read_json(MAPPING)
    materials = {}
    for key, policy in RUNTIME_POLICY.items():
        entry = catalog.get(key)
        if entry is None:
            raise RuntimeError("runtime key absent from MATERIAL_CATALOG: %s" % key)
        mapped = mapping.get(key)
        if policy.get("generated"):
            canonical_mpt = float(policy["meters_per_tile"])
        else:
            if not mapped:
                raise RuntimeError("runtime key has no catalog mapping: %s" % key)
            canonical_mpt = float(_metadata_for(mapped)["meters_per_tile"])
        runtime_alias = policy.get("runtime_alias")
        if runtime_alias:
            files, _alias_mpt = _runtime_alias_files(str(runtime_alias))
            # The semantic key's catalog mapping remains scale authority.
            # Only the pixels are shared; aliases do not inherit a stale
            # visual-lock scale from the source key.
            runtime_mpt = canonical_mpt
            locked = False
        elif key in VISUAL_LOCKS:
            stem, runtime_mpt = VISUAL_LOCKS[key]
            normal_stem = re.sub(r"_worn_[^_]+$", "", stem)
            files = [stem + "_albedo.png", stem + "_rough.png",
                     normal_stem + "_normal.png"]
            locked = True
        else:
            files = _canonical_files(key)
            runtime_mpt = canonical_mpt
            locked = False
        spec = {
            "files": files,
            "meters_per_tile": runtime_mpt,
            "canonical_meters_per_tile": canonical_mpt,
            "metallic": float(entry.get("metallic", 0.0) or 0.0),
            "roughness_multiplier": float(policy.get(
                "roughness_multiplier", 1.0)),
            "alpha": bool(policy.get("alpha", False)),
            "visual_lock": locked,
            "catalog_mapping": mapped,
        }
        materials[key] = spec
    # Share exact duplicate images by channel. Substance, scale, albedo tint
    # and optical policy remain per material. A changed image automatically
    # stops sharing: semantic similarity never substitutes for byte equality.
    for channel in range(3):
        canonical = {}
        for spec in materials.values():
            filename = spec["files"][channel]
            path = GODOT_TEXTURES / filename
            if not path.is_file(): continue  # validate reports the missing map.
            identity = hashlib.sha256(path.read_bytes()).hexdigest()
            spec["files"][channel] = canonical.setdefault(identity, filename)
        # Storage retirement removed byte-identical runtime copies. Resolve a
        # missing canonical name only when its authoring bytes exactly match a
        # surviving runtime image in this channel. Never infer equivalence from
        # a semantic name, or bootstrap from yesterday's generated manifest.
        for key, spec in materials.items():
            if (GODOT_TEXTURES / spec["files"][channel]).is_file():
                continue
            if spec["visual_lock"] or RUNTIME_POLICY[key].get("runtime_alias"):
                continue
            source = ROOT / "art/textures" / spec["catalog_mapping"] / (
                "albedo.png", "roughness.png", "normal.png")[channel]
            if source.is_file():
                identity = hashlib.sha256(source.read_bytes()).hexdigest()
                if identity in canonical:
                    spec["files"][channel] = canonical[identity]
    return {"schema": 1, "materials": materials,
            "visual_locks": sorted(VISUAL_LOCKS)}


def _gd_value(spec: dict) -> str:
    values = [json.dumps(x) for x in spec["files"]]
    values += ["%.6g" % spec["meters_per_tile"],
               "%.6g" % spec["metallic"]]
    if spec["roughness_multiplier"] != 1.0 or spec["alpha"]:
        values.append("%.6g" % spec["roughness_multiplier"])
    if spec["alpha"]:
        values.append("true")
    return "[%s]" % ", ".join(values)


def render_gd(contract: dict) -> str:
    lines = [
        "extends RefCounted",
        "## GENERATED by art/tools/generate_runtime_materials.py.",
        "## Edit the catalog, mapping or runtime optical policy; never this file.",
        "const SETS := {",
    ]
    for key, spec in contract["materials"].items():
        suffix = " # visual lock" if spec["visual_lock"] else ""
        lines.append('\t%r: %s,%s' % (key, _gd_value(spec), suffix))
    lines += ["}", ""]
    # Runtime-only optical calibration is compiled directly from its policy.
    # Keep it out of the authoring-only JSON mirror and retain tuple ABI.
    lines += ["const OPTICS := {"]
    for key,policy in RUNTIME_POLICY.items():
        optics = {}
        if "normal_scale" in policy:
            optics["normal_scale"] = float(policy["normal_scale"])
        if "roughness_channel" in policy:
            if policy["roughness_channel"] not in ("red", "green"):
                raise RuntimeError("unsupported runtime roughness channel: "+key)
            optics["roughness_channel"] = policy["roughness_channel"]
        if optics:
            lines.append('\t%r: %s,' % (key,json.dumps(optics)))
    lines += ["}", ""]
    return "\n".join(lines)


def _json_bytes(contract: dict) -> bytes:
    return (json.dumps(contract, indent=2, sort_keys=True) + "\n").encode()


def _write_if_changed(path: Path, data: bytes) -> bool:
    if path.is_file() and path.read_bytes() == data:
        return False
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return True


def validate(contract: dict, require_current: bool = True) -> list[str]:
    errors = []
    if set(contract["materials"]) != set(RUNTIME_POLICY):
        errors.append("runtime material key set does not match policy")
    for key, spec in contract["materials"].items():
        if not spec["visual_lock"] and spec["meters_per_tile"] != \
                spec["canonical_meters_per_tile"]:
            errors.append("unlocked scale drift: %s" % key)
        for filename in spec["files"]:
            if not (GODOT_TEXTURES / filename).is_file():
                errors.append("runtime texture missing: %s/%s" % (key, filename))
    if require_current:
        expected_json = _json_bytes(contract)
        for path in MANIFESTS:
            if not path.is_file() or path.read_bytes() != expected_json:
                errors.append("generated manifest stale: %s" % path)
        expected_gd = render_gd(contract).encode()
        if not GDSCRIPT.is_file() or GDSCRIPT.read_bytes() != expected_gd:
            errors.append("generated GDScript stale: %s" % GDSCRIPT)
    return errors


def generate() -> list[Path]:
    contract = build_contract()
    errors = validate(contract, require_current=False)
    if errors:
        raise RuntimeError("\n".join(errors))
    changed = []
    data = _json_bytes(contract)
    for path in MANIFESTS:
        if _write_if_changed(path, data):
            changed.append(path)
    if _write_if_changed(GDSCRIPT, render_gd(contract).encode()):
        changed.append(GDSCRIPT)
    errors = validate(contract)
    if errors:
        raise RuntimeError("\n".join(errors))
    return changed


if __name__ == "__main__":
    changed = generate()
    print("runtime material contract: %d material(s), %d visual lock(s), %d file(s) changed"
          % (len(RUNTIME_POLICY), len(VISUAL_LOCKS), len(changed)))
