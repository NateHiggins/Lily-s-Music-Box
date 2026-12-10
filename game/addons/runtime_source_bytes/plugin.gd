@tool
extends EditorPlugin
## Resource import normally replaces glTF/source scripts, and tests are excluded.
## These specific files are also runtime inputs; keep their bytes without changing
## ResourceLoader's imported scenes or weakening existing source-hash validation.
class RuntimeSourceExport extends EditorExportPlugin:
    const READERS := ["orison_v2_millwork", "orison_v2_owner_building_finishes",
        "orison_v2_roof_base_flashings", "orison_v2_roof_drainage",
        "orison_v2_roof_service_weathering", "orison_v2_roof_public_weathering"]

    const ArcadeBundle := preload("res://scripts/building/orison_v2_arcade_runtime_bundle.gd")
    const Bake := preload("res://scripts/building/orison_v2_arcade_bake_manifest.gd")
    const Passage := preload("res://scripts/building/orison_v2_passage_region.gd")
    const DEMO_STORY_FILES := ["res://data/temporal/anchors.json",
        "res://data/temporal/performances.json", "res://data/mystery/companion_mystery.json",
        "res://data/mail_catalog.json"]

    func _get_name() -> String:
        return "OrisonRuntimeSourceBytes"

    func _collect_bindings(value: Variant, paths: Dictionary) -> void:
        if value is Dictionary:
            for key: Variant in value:
                var item: Variant = value[key]
                if item is String and item.begins_with("res://") and (
                        value.has(str(key) + "_sha256") or value.has("sha256") or value.has("sha256_lf")
                        or (key == "source_script" and value.has("source_sha256"))):
                    paths[item] = true
                if key == "source_sha256_lf" and item is Dictionary:
                    for source: String in item:
                        paths[source if source.begins_with("res://") else "res://" + source.trim_prefix("game/")] = true
                _collect_bindings(item, paths)
        elif value is Array:
            for item: Variant in value: _collect_bindings(item, paths)

    func _scan_data(directory: String, paths: Dictionary) -> void:
        for filename: String in DirAccess.get_files_at(directory):
            if filename.ends_with(".json"):
                _collect_bindings(JSON.parse_string(FileAccess.get_file_as_string(directory.path_join(filename))), paths)
        for child: String in DirAccess.get_directories_at(directory):
            _scan_data(directory.path_join(child), paths)

    func _scan_byte_readers(directory: String, paths: Dictionary, pattern: RegEx) -> void:
        for filename: String in DirAccess.get_files_at(directory):
            if not filename.ends_with(".gd"): continue
            var text := FileAccess.get_file_as_string(directory.path_join(filename))
            if "get_sha256" not in text and "get_file_as_bytes" not in text: continue
            for hit: RegExMatch in pattern.search_all(text):
                var path := hit.get_string()
                if "%" in path: continue # Authored data binds constructed resident paths.
                paths[path] = true
                if path.ends_with(".gltf") and FileAccess.file_exists(path.get_basename() + ".bin"):
                    paths[path.get_basename() + ".bin"] = true
        for child: String in DirAccess.get_directories_at(directory):
            _scan_byte_readers(directory.path_join(child), paths, pattern)

    func _scan_critter_sources(directory: String, paths: Dictionary) -> void:
        # DreamCritterBlenderAssets constructs both LOD paths from its species
        # registry, then inspects source GLB normal/morph accessor declarations.
        for filename: String in DirAccess.get_files_at(directory):
            if filename.ends_with(".glb"): paths[directory.path_join(filename)] = true
        for child: String in DirAccess.get_directories_at(directory):
            _scan_critter_sources(directory.path_join(child), paths)

    func _add_arcade_bake(directory: String) -> bool:
        var manifest_path := directory.path_join(Bake.MANIFEST)
        var manifest_text := FileAccess.get_file_as_string(manifest_path)
        var data: Variant = JSON.parse_string(manifest_text)
        if data is not Dictionary or not Bake.check_shape(data,Passage.CELLS) \
            or data.get("sources") != Bake.source_digests():
            return false
        var files := {}
        for cell: String in Passage.CELLS:
            for row: Dictionary in data.cells[cell]:
                var bytes := FileAccess.get_file_as_bytes(directory.path_join(str(row.file)))
                if bytes.size() != int(row.bytes): return false
                var digest := HashingContext.new()
                if digest.start(HashingContext.HASH_SHA256) != OK or digest.update(bytes) != OK \
                    or digest.finish().hex_encode() != str(row.sha256):
                    return false
                files[str(row.file)] = bytes
        for name: String in files:
            add_file(Bake.ROOT.path_join(name),files[name],false)
        add_file(Bake.ROOT.path_join(Bake.MANIFEST),manifest_text.to_utf8_buffer(),false)
        print("ARCADE STREAM PACKAGE: %d verified scene pieces" % files.size())
        return true

    func _add_demo_story(directory: String) -> bool:
        if not directory.is_absolute_path():
            return false
        var manifest: Variant = JSON.parse_string(
            FileAccess.get_file_as_string(directory.path_join("manifest.json")))
        if manifest is not Dictionary or manifest.size() != DEMO_STORY_FILES.size():
            return false
        var replacements := {}
        for path: String in DEMO_STORY_FILES:
            var row: Variant = manifest.get(path)
            if row is not Dictionary or row.get("filename") != path.get_file():
                return false
            var input := directory.path_join(path.get_file())
            if FileAccess.get_sha256(input) != row.get("projected_sha256", ""):
                return false
            var bytes := FileAccess.get_file_as_bytes(input)
            if bytes.is_empty():
                return false
            replacements[path] = bytes
        for path: String in DEMO_STORY_FILES:
            add_file(path, replacements[path], false)
        print("DEMO STORY PACKAGE: %d verified resources" % replacements.size())
        return true

    func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
        # Android remains a separate qualification track.
        if not features.has("windows") and not features.has("Windows"): return
        var is_demo := features.has("demo")
        if is_demo and not _add_demo_story(OS.get_environment("ORISON_DEMO_STORY_DIR")):
            push_error("DEMO STORY PACKAGE: use tools/export_friends_build.ps1 to prepare the Windows Demo")
            return
        var paths := {"res://assets/props/companion_time_register.glb": true,
            "res://assets/props/companion_typing_arm.glb": true}
        # Hash-bound source inputs are a runtime dependency, even when imported.
        # Retain only explicit bindings, rather than every source model/media file.
        _scan_data("res://data", paths)
        var byte_asset := RegEx.new()
        byte_asset.compile('res://assets/[^"\'\n]+\\.(glb|gltf|bin)')
        _scan_byte_readers("res://scripts", paths, byte_asset)
        _scan_critter_sources("res://assets/dream/critters_blender", paths)
        var fixture := RegEx.new()
        fixture.compile('res://tests/fixtures/[^"\n]+\\.json')
        for reader: String in READERS:
            var text := FileAccess.get_file_as_string("res://scripts/building/" + reader + ".gd")
            for hit: RegExMatch in fixture.search_all(text): paths[hit.get_string()] = true
        var arcade_sources := ArcadeBundle.required_source_paths()
        if arcade_sources.is_empty():
            push_error("Expanded arcade package source declaration is incomplete")
            return
        for path: String in arcade_sources:
            if not path.begins_with("res://") or ".." in path or not FileAccess.file_exists(path):
                push_error("Expanded arcade package input missing: " + path)
                return
            if path.ends_with(".import"):
                add_file(ArcadeBundle.settings_archive_path(path), FileAccess.get_file_as_bytes(path), false)
            else:
                paths[path] = true
        var total := 0
        for path: String in paths:
            if is_demo and path in DEMO_STORY_FILES:
                continue
            if not path.begins_with("res://") or ".." in path or not FileAccess.file_exists(path):
                push_error("Required runtime source bytes missing: " + path)
                continue
            var bytes := FileAccess.get_file_as_bytes(path)
            add_file(path, bytes, false)
            total += bytes.size()
        print("RUNTIME SOURCE BYTES: %d files / %d bytes retained" % [paths.size(), total])
        var marker := JSON.stringify({"schema":"orison.prepared-arcade-package.v1"})
        add_file(ArcadeBundle.PACKAGE_MARKER,marker.to_utf8_buffer(),false)
        print("EXPANDED ARCADE PACKAGE: %d bound source paths" % arcade_sources.size())
        var bake := OS.get_environment("ORISON_ARCADE_BAKE_DIR")
        if not bake.is_empty() and not _add_arcade_bake(bake):
            push_error("ARCADE STREAM PACKAGE: requested bake is missing, stale or corrupt")

var exporter := RuntimeSourceExport.new()

func _enter_tree() -> void:
    add_export_plugin(exporter)

func _exit_tree() -> void:
    remove_export_plugin(exporter)
