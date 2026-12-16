extends SceneTree
## Deterministic packet playback. Real road curves and timetable, no rendered fleet or socket.
const Schedule = preload("res://showcase/v4/traffic_timetable.gd")
const PLAYER = Vector3(0, 20, 0)
const EPOCH = 2280.
var ward_script
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var checks = []
var failures = 0
var metrics = {}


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
	print("TRAFFIC CLOCK ", label, " ", ok)
	if not ok:
		failures += 1


func fleet():
	var blocks = ward_script.new()
	# The original eight drivers precede all additional shifts in wire order.
	var lines = ward_script.MOTORS.duplicate()
	for lane in ward_script.MOTORS.size():
		for extra in range(1, ward_script.SHIFTS[lane].size()):
			lines.append(ward_script.MOTORS[lane])
	for line in lines:
		blocks.motors.append(
			{
				"index": blocks.motors.size(),
				"line": line,
				"peers": [],
				"car": {"visible": true},
				"spec": {"extent": [-2.45, 2.18]},
				"travel": 0.,
				"speed": 0.,
				"brake": false,
				"queued": false,
				"warned": false
			}
		)
	for car in blocks.motors:
		for other in blocks.motors:
			if car.index != other.index and car.line == other.line:
				car.peers.append(other.index)
	blocks.timetable = Schedule.new(blocks)
	return blocks


func packet(blocks, stamp):
	var data = PackedByteArray()
	data.resize(64)
	data[0] = 1
	for car in blocks.motors:
		var along = blocks.timetable.scheduled(car, EPOCH + stamp)
		var earlier = blocks.timetable.scheduled(car, EPOCH + stamp - .01)
		var cm = roundi(fposmod(along, 2. * car.half_road) * 100.)
		data.encode_u16(1 + 3 * car.index, 0 if cm >= 200. * car.half_road else cm)
		data[3 + 3 * car.index] = roundi((along - earlier) * 800.)
	return data


func positions(blocks):
	var snapshot = []
	for car in blocks.motors:
		snapshot.append(car.travel)
	return snapshot


func tick(blocks, jam):
	blocks.timetable.advance_club(blocks, EPOCH + jam.clock, PLAYER, [], jam)
	return blocks.timetable.authoritative


func sample(blocks, elapsed):
	# 80 ms between updates, 35 ms transit, drop one packet per second.
	var slot = floori((elapsed - .035) / .08)
	var stamp = (slot - 1 if slot % 13 == 4 else slot) * .08
	return {"clock": elapsed, "traffic_now": elapsed, "traffic_at": stamp,
		"traffic": packet(blocks, stamp)}


func run_clock(fps):
	var blocks = fleet()
	var last = []
	var peak_error = 0.
	var max_speed = 0.
	var min_speed = 0.
	var duplicates_ok = true
	var live = true
	var trace = []
	for frame in range(10 * fps + 1):
		var jam = sample(blocks, 1. + float(frame) / fps)
		var accepted = tick(blocks, jam)
		live = live and accepted
		var here = positions(blocks)
		if fps == 18:
			tick(blocks, jam)
			duplicates_ok = duplicates_ok and positions(blocks) == here
		for car in blocks.motors:
			var target = blocks.timetable.scheduled(car, EPOCH + jam.clock)
			peak_error = maxf(peak_error, absf(car.travel - target))
			if frame > 0:
				var rate = (car.travel - last[car.index]) * fps
				max_speed = maxf(max_speed, rate)
				min_speed = minf(min_speed, rate)
		if (frame * 6) % fps == 0:
			trace.append_array(here)
		last = here
	metrics[str(fps)] = {"peak_error_m": peak_error, "max_mps": max_speed, "min_mps": min_speed}
	check(
		live and last.size() == 21,
		"%d FPS uses all 21 server drivers across dropped packets" % fps
	)
	check(peak_error < .15, "%d FPS stays within 15 cm of common timetable" % fps)
	check(min_speed >= 0. and max_speed <= 7.001, "%d FPS forward travel stays bounded" % fps)
	if fps == 18:
		check(duplicates_ok, "A second physics tick at the same time moves no wheels")
		fallback(blocks)
	blocks.free()
	return trace


func fallback(blocks):
	var jam = sample(blocks, 11.08)
	jam.traffic_at = 10.45
	check(not tick(blocks, jam), "Expired snapshot hands off to local timetable")
	var prior = positions(blocks)
	jam = sample(blocks, 11.16)
	jam.traffic.encode_u16(1, 65535)
	check(not tick(blocks, jam), "Out-of-lane coordinate rejects the whole frame")
	check(tick(blocks, sample(blocks, 11.24)), "Fresh data resumes club traffic")
	var smooth = true
	for car in blocks.motors:
		var motion = car.travel - prior[car.index]
		smooth = smooth and motion > 0. and motion <= .16 * 7. + .001
	check(smooth, "Moving cars keep rolling through local fallback and rejoin")
	jam = sample(blocks, 11.32)
	jam.traffic[3] = Schedule.BRAKE
	jam.traffic[6] = Schedule.QUEUED
	check(
		tick(blocks, jam) and blocks.motors[0].brake and blocks.motors[1].queued,
		"Remote brake and queue flags reach distinct cars"
	)


func late_update():
	var blocks = fleet()
	var frame = packet(blocks, 0.)
	var slowest = 7.
	var fastest = 0.
	for i in 11:
		var stamp = float(i) / 18.
		if i == 7:
			frame = packet(blocks, stamp)
		var at = 0. if i < 7 else 7. / 18.
		tick(blocks, {"clock": stamp, "traffic_now": stamp, "traffic_at": at, "traffic": frame})
		var speed = blocks.motors[0].speed
		slowest = minf(slowest, speed)
		fastest = maxf(fastest, speed)
	metrics["cruise_mps"] = [slowest, fastest]
	check(slowest > 4.7 and fastest < 5.3, "Cruise holds through a 389 ms gap and recovery")
	blocks.free()


func start():
	ward_script = load("res://showcase/ward_streets.gd")
	late_update()
	var slow = run_clock(18)
	var fast = run_clock(60)
	var worst = 0.
	for i in mini(slow.size(), fast.size()):
		worst = maxf(worst, absf(slow[i] - fast[i]))
	metrics["cross_rate_error_m"] = worst
	check(
		slow.size() == fast.size() and worst < .10,
		"All drivers agree within 10 cm at 61 shared instants"
	)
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
				"suite": "v4_traffic_clock",
				"scope": "Synthetic club packets on real ward roads at 18 and 60 FPS",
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
