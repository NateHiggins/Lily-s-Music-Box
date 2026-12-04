extends Node
## The title's threaded horizon read: it asks for exactly the horizon's stock,
## the horizon built afterwards uses those same resources, and release() leaves
## no request behind. Windowed: headless runs skip the warmup by design.
const Horizon := preload("res://scripts/building/orison_v2_city_horizon.gd")
const Warmup := preload("res://scripts/building/orison_v2_city_horizon_warmup.gd")
var failures: Array[String] = []
var checks := 0
var _reached: Array[String] = []

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("CITY HORIZON WARMUP: " + label)

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	CampaignTime.set_frozen_for_tests(true)
	check(DisplayServer.get_name() != "headless", "runs in a real window, where the title warms the horizon")
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Horizon.FINISHES))
	var expected := Horizon.asset_paths(source)
	check(expected.size() > 0, "the horizon declares stock to read")
	var count := Warmup.request()
	check(count == expected.size(), "requests every base and lower-LOD asset once (%d of %d)" % [count, expected.size()])
	check(Warmup.requested() == expected, "requests exactly the horizon's own asset paths, in its order")
	check(Warmup.request() == 0, "a second title visit adds no duplicate request")
	for path: String in expected:
		check(ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "a threaded request exists for " + path)
	# The horizon's own load() joins the threaded reads: the same instances.
	var horizon := Horizon.new()
	add_child(horizon)
	var pending := 0
	for path: String in expected:
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED: pending += 1
	check(pending == expected.size(), "every request finished and is still held for release (%d of %d)" % [pending, expected.size()])
	# One request collected here: the build's load() returned that same instance.
	var probe := expected[0]
	check(load(probe) == ResourceLoader.load_threaded_get(probe), "the build receives the threaded resource itself")
	check(horizon.collision_parts + horizon.unreachable_parts > 0, "the horizon composed its stock")
	_reached.append("composed")
	Warmup.release()
	check(Warmup.requested().is_empty(), "release clears the request list")
	var left := 0
	for path: String in expected:
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE: left += 1
	check(left == 0, "release leaves no threaded request behind (%d left)" % left)
	_reached.append("released")
	check(_reached == ["composed", "released"], "both sections reached their end")
	horizon.queue_free()
	print("CITY HORIZON WARMUP: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures: print("FAIL: " + failure)
	get_tree().quit(1 if failures.size() > 0 else 0)
