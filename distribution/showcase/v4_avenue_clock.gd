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
		cars[str(car.id)] = [
			nameplate,
			car.paint.to_html(),
			pose[0],
			pose[1],
			car.phase,
			pose[2],
			car.coat.to_html(),
			car.speed
		]
	# Stock cross journeys have no ID. The native driver retains departure order.
	# Keep every car, even two identical models on the same branch.
	var side = {}
	for car in road._cross:
		var key = str(car.get("id", side.size()))
		side[key] = [
			str(road._kinds[car.kind].id),
			car.paint.to_html(),
			car.x,
			car.z,
			car.get("phase", "cross"),
			car.heading,
			car.coat.to_html(),
			car.speed
		]
	return {
		"cars": cars,
		"cross": road._cross.size(),
		"side": side,
		"rebuild_ms": road.timetable.rebuild_ms
	}


func advance(road, second, delta):
	var clock = road.timetable
	clock.now = EPOCH + second
	clock._civil = 705. + (second - 141.) / 60.
	return clock.advance(road, delta) and clock.active


func record(road, key, active):
	var result = inventory(road)
	metrics[key] = result
	check(
		(
			active
			and not result.cars.is_empty()
			and result.cars.size() == road._live.size()
			and result.side.size() == road._cross.size()
		),
		key + " has traffic and distinct journey IDs"
	)
	return result


func replay(join_second, end_second, fps):
	var road = street(321 + join_second * 7 + fps)
	if not road:
		check(false, "Traffic and rail tables configured")
		return {}
	var active = true
	for i in range(1 + (end_second - join_second) * fps):
		var second = join_second + float(i) / fps
		if not advance(road, second, 1. / fps):
			active = false
	var key = "%d_to_%d_at_%d" % [join_second, end_second, fps]
	var result = record(road, key, active)
	road.rail.free()
	road.free()
	return result


func compare(first, other, label):
	if first.is_empty() or other.is_empty():
		check(false, label + " both inventories available")
		return
	compare_cars(first.cars, other.cars, label)
	compare_cars(first.side, other.side, label + " cross streets", true)


func compare_cars(first, other, label, side = false):
	var count = 0
	var wrong = []
	var max_gap = 0.
	var max_speed_gap = 0.
	var max_turn = 0.
	for id in first:
		if not other.has(id):
			continue
		count += 1
		var a = first[id]
		var b = other[id]
		if a[0] != b[0] or a[1] != b[1] or a[4] != b[4] or a[6] != b[6]:
			wrong.append(id)
		max_gap = maxf(max_gap, Vector2(a[2], a[3]).distance_to(Vector2(b[2], b[3])))
		max_turn = maxf(max_turn, absf(angle_difference(a[5], b[5])))
		max_speed_gap = maxf(max_speed_gap, absf(a[7] - b[7]))
	metrics[label] = {
		"common": count,
		"different": wrong,
		"max_gap_m": max_gap,
		"max_turn_rad": max_turn,
		"max_speed_gap_mps": max_speed_gap
	}
	var required = side or count > 0
	check(
		required and count == first.size() and count == other.size(),
		label + (" same departures" if side else " identical journey IDs")
	)
	check(required and wrong.is_empty(), label + " identical kinds, paints, coats and phases")
	check(
		required and max_gap <= .01 and max_turn <= .001 and max_speed_gap <= .01,
		label + " positions within 1 cm and matching headings and speeds"
	)


# Count actual passages at the centre, not just nonempty arrays or wheel speeds.
func service(road, previous, stats):
	var moving = false
	var current = {}
	for car in road._live:
		if car.phase != "street":
			continue
		current[car.id] = car.p
		if not previous.has(car.id):
			continue
		if car.p > previous[car.id] + .2:
			moving = true
		if previous[car.id] < 0. and car.p >= 0.:
			stats.passages[int(car.lane_west)] += 1
			if car.kind == road.rail.kind_index:
				stats.trams += 1
	for car in road._cross:
		if absf(car.z - road.data.junctions.center_z) < 7. and car.speed > .2:
			stats.branch_samples[int(car.x > 0.) * 2 + int(car.heading > 0.)] += 1
	stats.quiet = 0 if moving else stats.quiet + 1
	stats.longest_quiet_s = maxi(stats.quiet, stats.longest_quiet_s)
	return current


# A one-second update runs all 30 native substeps and stays below the resync gap.
# Reuse the same unbroken early session to cover multiple late joiners cheaply.
func windows(begin, joins, monitor = false):
	var road = street(901 + begin)
	if not road:
		check(false, "Street configured for boundary playback")
		return
	var stats = {
		"passages": [0, 0],
		"trams": 0,
		"branch_samples": [0, 0, 0, 0],
		"quiet": 0,
		"longest_quiet_s": 0
	}
	var previous = {}
	var active = true
	var late
	var joined = -1
	for second in range(begin, joins.back() + 4):
		if not advance(road, second, 1.):
			active = false
		if monitor:
			previous = service(road, previous, stats)
		if second in joins:
			joined = second
			late = street(1928 + joined)
			if not late:
				check(false, "Late road configured at %d" % joined)
				break
		if not is_instance_valid(late):
			continue
		if not advance(late, second, 1.):
			active = false
		if second == joined or second == joined + 3:
			var first = record(road, "%d_to_%d_at_1" % [begin, second], active)
			var other = record(late, "%d_to_%d_at_1" % [joined, second], active)
			compare(first, other, "%d and %d meet at %d" % [begin, joined, second])
		if second == joined + 3:
			late.rail.free()
			late.free()
	road.rail.free()
	road.free()
	if monitor:
		metrics.service = stats
		check(
			stats.passages.min() > 0 and stats.trams > 0,
			"Both directions pass the centre, including trolleys"
		)
		check(
			stats.branch_samples.min() > 0,
			"Both T junctions have moving trade in each direction"
		)
		check(stats.longest_quiet_s <= 45, "No 45-second standstill across the hour")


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
		windows(59, [61, 301, 3601], true)
		windows(179, [181])
		windows(500, [1600])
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
