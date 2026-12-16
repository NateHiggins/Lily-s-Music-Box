extends SceneTree
## Real stock traffic and tram data, no render tree, pedestrians or network sockets.
const EPOCH = 2280.
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var checks = []
var failures = 0
var metrics = {}
var traffic_script
var tram_script
var avenue_script
var seen_rail = false


func _initialize():
	if (
		folder.is_empty()
		or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/")
	):
		quit(9)
		return
	start.call_deferred()


func check(ok, label):
	checks.append({"claim": label, "passed": ok})
	print("AVENUE CLOCK ", label, " ", ok)
	if not ok:
		failures += 1


func street(seed_value):
	var road = traffic_script.new()
	if not road.configure(null, seed_value):
		road.free()
		return null
	# Register exactly the traffic part of StreetTrams.attach, skipping GLBs,
	# paint, wires and scene nodes. The real timetable dispatches both tracks.
	var data = tram_script.load_table()
	if data.is_empty():
		road.free()
		return null
	var line = tram_script.new()
	line.data = data
	line.kind_index = road._kinds.size()
	var kind = data.kind.duplicate(true)
	kind.rail = true
	road._kinds.append(kind)
	var klass = data["class"]
	road._classes[str(klass.id)] = klass
	road.rail = line
	road.timetable = avenue_script.new()
	return road


func inventory(road):
	var cars = {}
	for car in road._live:
		var pose = road._world_pose(car)
		var nameplate = str(road._kinds[car.kind].id)
		if car.kind == road.rail.kind_index:
			seen_rail = true
		cars[str(car.id)] = [nameplate, car.paint.to_html(), pose[0], pose[1], car.phase]
	return cars


func replay(join_second, end_second, fps):
	var road = street(321 + join_second * 7 + fps)
	if not road:
		check(false, "Traffic and rail tables configured")
		return {}
	var clock = road.timetable
	var active = true
	for i in range(1 + (end_second - join_second) * fps):
		var second = join_second + float(i) / fps
		clock.now = EPOCH + second
		clock._civil = 705. + (second - 141.) / 60.
		if not clock.advance(road, 1. / fps):
			active = false
	var key = "%d_to_%d_at_%d" % [join_second, end_second, fps]
	var cars = inventory(road)
	metrics[key] = {"cars": cars, "cross": road._cross.size(), "rebuild_ms": clock.rebuild_ms}
	check(
		active and clock.active and not cars.is_empty() and cars.size() == road._live.size(),
		key + " has traffic and distinct journey IDs"
	)
	road.rail.free()
	road.free()
	return cars


func compare(first, other, label):
	var count = 0
	var wrong = []
	var max_gap = 0.
	for id in first:
		if not other.has(id):
			continue
		count += 1
		var a = first[id]
		var b = other[id]
		if a[0] != b[0] or a[1] != b[1] or a[4] != b[4]:
			wrong.append(id)
		max_gap = maxf(max_gap, Vector2(a[2], a[3]).distance_to(Vector2(b[2], b[3])))
	metrics[label] = {"common": count, "different": wrong, "max_gap_m": max_gap}
	check(
		count > 0 and count == first.size() and count == other.size(),
		label + " identical journey IDs"
	)
	check(count > 0 and wrong.is_empty(), label + " identical kinds, paints and phases")
	check(count > 0 and max_gap <= .01, label + " same road positions within a centimetre")


func start():
	# Bind after autoloads. Traffic uses CampaignClock, material and lighting classes.
	traffic_script = load("res://scripts/building/orison_v2_street_traffic.gd")
	tram_script = load("res://scripts/building/orison_v2_street_trams.gd")
	avenue_script = load("res://showcase/v4/shared_avenue.gd")
	var loaded = true
	for source in [traffic_script, tram_script, avenue_script]:
		if source == null or not source.can_instantiate():
			loaded = false
	check(loaded, "Packaged road, trams and club timetable load")
	if loaded:
		var early = replay(131, 141, 18)
		compare(early, replay(136, 141, 60), "131 and 136 meet at 141")
		compare(early, replay(141, 141, 30), "Fresh join at 141")
		compare(replay(100, 153, 18), replay(151, 153, 60), "Both see 2430 tram departure")
		compare(replay(180, 252, 60), replay(237, 252, 18), "Long session and late join at 252")
		check(seen_rail, "At least one trolley played on the shared road")
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	if not file:
		quit(9)
		return
	file.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_avenue_clock",
				"scope":
				"Independent native traffic histories with stock tram data and no walkers",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"metrics": metrics,
				"checks": checks,
				"status": "FAIL" if failures else "PASS"
			},
			"  "
		)
	)
	file.close()
	quit(1 if failures else 0)
