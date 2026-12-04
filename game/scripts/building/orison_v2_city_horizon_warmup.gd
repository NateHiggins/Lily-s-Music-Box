extends RefCounted
## Starts reading the city horizon's stock on worker threads while the title is
## up. The world build later calls load() on the same paths and receives the
## finished resources instead of reading 56 scenes on the main thread. Nothing
## here builds, mounts or changes the horizon; release() drops the requests once
## the horizon has been composed, so lower-LOD stock it frees is not kept alive.
const Horizon := preload("res://scripts/building/orison_v2_city_horizon.gd")
static var _requested: Array[String] = []

## Request every horizon asset (base and complete-body LOD) once. Headless runs
## skip it: they have no title to overlap and would only add load to tests.
static func request() -> int:
	if not _requested.is_empty() or DisplayServer.get_name() == "headless":
		return 0
	var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(Horizon.FINISHES))
	if source is not Dictionary:
		return 0
	for path: String in Horizon.asset_paths(source):
		if ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
			_requested.append(path)
	return _requested.size()

static func requested() -> Array[String]:
	return _requested.duplicate()

## Collect each request so the loader forgets it. The horizon already holds what
## it uses; anything it freed (the lower-LOD carriers) is released here.
static func release() -> void:
	for path: String in _requested:
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(path)
	_requested.clear()
