"""Preserve authored UV precision on the small charts proven to collapse on import.

This is a narrow source policy, not a global disabling of mesh compression.
Run --check in the gate board; run without it before a single batch import.
"""
import json
import sys
from pathlib import Path
from fix_runtime_texture_imports import ROOT, patch

ASSETS = (
    "props/arcade_entry_threshold.glb", # entry_threshold_loaded_01: compressed ramp charts exceed the 50 micron gate at 91.55 microns.
    "props/arcade_storefront_identity.glb", # storefront_loaded_01: compressed charts exceeded the 50 micron bound by up to 209.52 microns.
    "props/arcade_public_fittings.glb", # public_fittings_loaded_01: compressed stem tangent dot0.99535 and photo/stem UV excess59.37/52.37microns exceed unchanged derivative/50micron gates.
    "props/arcade_darkroom_curtain.glb", # darkroom_loaded_01: default import stretches thin closed hems0.5056%, beyond unchanged0.5% metric gate.
    "props/arcade_cobbler_field.glb", # cobbler_loaded_01: default compression moves supporting felt metre-chart edges146.9microns beyond retained50micron gate.
    "props/harukiya_destination.glb", "props/harukiya_drumkit.glb", # destination runtime_02: 18 small native metre-chart surfaces exceed the retained 0.5% limit under default compression.
    # Preserve the small ebony and soundboard UV charts on Lily's bass.
    "props/harukiya_bass.glb",
    "props/harukiya_jukebox.glb", # Lounge cabinet: compression stretches the chrome rail chart by 6.69% in the installed bar.
    "props/city_bridge.glb", "props/city_bridge_lod1.glb", # bridge isolated01: default compression stretches metric charts up to41.24%; native derivatives pass. Complete authored body LODs retain all structural stocks.
    "props/service_companion_v2.glb", # mechanism_v1: small worked charts stretch 1-4% and tangent derivatives fail under default compression; original native charts pass.
    "props/lift_frame_mitres.glb", # loaded_v3: grooved landing head metre chart stretches 0.618%, beyond the unchanged 0.5% limit.
    "props/door_lining_mitres.glb", # lining loaded_v1: a complete frame's imported metre chart exceeds its edge by 51.23 micrometres, past the retained 50 micrometre bound.
    "props/bar_cafe_seating.glb", # loaded_v6: imported oak metre charts stretch 1.481% under default compression.
    "props/bar_resident_alcove.glb", # loaded_v6: small cloth/oak/brass charts stretch 0.586-6.293% under default compression.
    "props/door_casing_mitres.glb", # mitre_stock_v1: small native casing charts stretch1.177% under default compression, beyond the retained0.5% metric gate.
    "props/service_alley.glb", # Rebuilt bored boundary and worked coping now use authored metric charts, including millimetre arrises.
    "props/c_stove_stack.glb", # Same thin mortar, bored collar and worked arris charts as the fitted flue family; source precision preflight retained.
    "props/flue_breast_fitting.glb", # Same small annular anchor, slotted head and thin casting charts as the measured flue-wall family.
    "props/flue_wall_thimble.glb", # stock1: small anchor charts stretch 1.15% and 228 tangent derivatives fail under default compression.
    "props/nook_readable_books.glb", # Same thin binding charts and tangent precision as the readable native library.
    "props/readable_library.glb", # Thin printed ink, page gatherings and binding bevels retain authored metre charts.
    "props/fire_cabinet_skin.glb", # Retain fine wire, hinge-bore and folded sheet metre charts.
    "props/kitchen_plumbing.glb", # bench1: default import distorts small wheel/union charts and tangent derivatives.
    "props/kitchen_prep_stations.glb", # Preserve the worked-edge metre charts validated by the kitchen prep bench.
    "props/fire_capacity_candidate.glb", # stage22_capacity1: default import stretches small cloth charts21.2% and produces3593 bad tangent derivatives; texture mip policy is unchanged.
    "props/fire_floor_enamel.glb", # stage19_floor_uv1: default compression stretches thin coating edge charts by 0.508%, exceeding metric gate.
    "props/fire_nozzle_joint.glb", # nozzle_joint_stock1: default import stretches all three small thread/seat charts by up to33.6%.
    "props/fire_nozzle_detail.glb", # nozzle_detail_stock1: small fabricated charts lose scale and tangent derivatives under default compression.
    "props/fire_fold_stock.glb", # fold_stock1: default import collapses small annular UV derivatives on all seven templates.
    "props/fire_hose_rack.glb", # rack_stock1: default UV quantization stretches the small worked charts by up to72.8%, with collapsed derivatives.
    "props/fire_nozzle_hose.glb", # nozzle_stock2: default import stretches native hose/socket metre charts by up to2.74%.
    "props/fire_joint_stock.glb", # joint_stock1: loaded small thread charts stretch by up to32.6% under default compression.
    "props/house_switchboard.glb", # stock2: loaded jack UVs collapse and small stock metrics stretch under default compression.
    "props/city_ground_apron.glb", # source_bench1: default import stretches thin-edge metre charts by 1.69%.
    "props/city_ground_edges.glb", # edge loaded_02: default compression exceeds 50-micrometre UV bounds and fails4795 tangent derivatives; native export passes.
    "props/city_ground_edges_lod1.glb", # Same bench: lower-body charts exceed bounds and fail70 derivatives. Preserve strict loaded metrics at both levels.
    "props/city_frontage.glb", # imported_bench_01: default quantization stretches barricade stock charts by 6.07%, beyond the retained 0.5% metric gate.
    "props/city_transport.glb", # transport bench_01: default compression stretches small bevel charts99.97% and fails UV tangent derivatives; native export passes.
    "props/city_transport_lod1.glb", # Same bench: replacement charts stretch9.98%, with3888 bad derivatives under default compression.
    "props/city_streets.glb", # street bench_04: default compression stretches near charts2.509% and fails6 UV tangent derivatives; native export passes.
    "props/city_streets_lod1.glb", # Same bench: replacement charts stretch8.679% and fail12 derivatives; retain strict loaded metric gates.
    "props/v2_street_lamps_lod1.glb", # isolated lamp bench02: compressed small charts stretch17.133%, exceed98 micrometres and fail198 tangent derivatives; native export passes.
    "props/city_elevations.glb", # Preserve the validated metric charts of retained cap bevels and recessed window stock.
    "props/arcade_clock.glb", # bench2: fine dial/hand charts deform by up to 64% under default import quantization.
    "props/arcade_lantern.glb", # Folded 2 mm roof skin and small closed seams retain metric charts.
    "building/orison_v2/passage/passage.gltf", # Shared long-range UV quantization stretches thin terrazzo border charts by 1.66%.
    "props/arcade_canopy.glb", "props/arcade_throat.glb", # Source-fitted glass and small mortar/bevel charts retain metric UVs.
    "props/construction_shed.glb", # Native small stock bevels and mirrored charts require full UV precision.
    "props/light_switch.glb", # Imported metre charts stretch 9.3% and their tangent derivatives fail under quantization.
    "props/annunciator_controls.glb", # Loaded bearing cap charts collapse even after periodic UV rebasing.
    "props/annunciator_dispatch.glb", # Loaded collar/cap UV metrics and tangent derivatives fail under default quantization.
    "props/radiator_service_stock.glb", # Blind pockets and worked screw/bevel charts collapse under UV quantization.
    "props/radiator_mechanisms.glb", "props/radiator_air_vent.glb",
    "props/radiator_wall_support.glb", "props/radiator_pitch_shims.glb", # Preserve fitted bores, cloth folds and shim charts.
    "props/front_lighting_trim.glb", # Preserve the small drilled wood passage charts.
    "props/front_lighting_supply.glb", "props/front_lighting_fixtures.glb", # Preserve small fitted bores and stock bevel charts.
    "props/heating_distribution.glb", # Imported small pipe charts collapsed in the native candidate check.
    "props/watch_stations.glb", # Involute tooth and shaft bevel charts collapse under import quantization.
    "props/front_restoration_details.glb", # Keep thin cornice and seat edge metric charts.
    "props/fire_repairs.glb", # Thin masonry/iron edge charts retain authored metric precision.
    "props/washer_controls.glb", # 96 fine thread/seal UV triangles collapse under import quantization.
    "props/stair_ironwork_service.glb", "props/boiler_body.glb",
    "props/bath_shower.glb", "props/bath_lavatory.glb", "props/bath_lavatory_fitted.glb",
    "props/bath_water_closet_services.glb", # Retain fine service bores and metric UV/tangent charts.
    "props/clawfoot_bath.glb", # hand_imported_surfaces: source tangents pass; three compressed fixed surfaces fall to 0.990/0.865/-0.776 derivative agreement.
    "props/bedding.glb", "props/roof_coping.glb",
    "building/v2_lift_drive.glb", "props/fire_service.glb",
    "props/roof_lighting_supply.glb",
    "props/active_household_radios.glb", "props/media_ac_supply.glb", "props/media_battery_supply.glb",
)

def main():
    missing, wrong, fixed = [], [], []
    # These are the same exact city chart stocks, split into whole-building
    # blocks. Default compression's demonstrated derivative defect is unchanged.
    sys.path.insert(0,str(ROOT/'art/blender/scripts'))
    from city_horizon_assets import manifest_paths
    city=json.loads((ROOT/'game/data/orison_v2/exterior/city_horizon.json').read_text(encoding='utf-8'))
    assets=(*ASSETS,*(p.removeprefix('res://assets/') for p in manifest_paths(city)))
    for asset in assets:
        path = ROOT / "game/assets" / (asset + ".import")
        if not path.is_file(): missing.append(asset); continue
        if "meshes/force_disable_compression=true" in path.read_text(): continue
        wrong.append(asset)
        if "--check" not in sys.argv and patch(path, {"meshes/force_disable_compression":"true"}):
            fixed.append(asset)
    print(json.dumps({"scope":"v2_uv_precision","referenced":len(assets),
                      "missing":missing,"wrong":wrong,"fixed":fixed}))
    return int(bool(missing or ("--check" in sys.argv and wrong)))

if __name__ == "__main__": raise SystemExit(main())
