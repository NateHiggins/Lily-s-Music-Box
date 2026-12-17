extends Node
## Explicit local QA opt-in. Keep only counters and a bounded frame histogram.
var demo
var zones = {}
var current = ""
var last = 0
var samples = []
var cursor = 0
const LIMIT = 3600
var monitors = {}
var previous = {}
# Optional V4 playtest milestones. Keep names, raw inputs, locations, conversations,
# and peer identifiers out of the log. The first snapshot is a baseline, not a win.
var timeline = []
var prior = {}
var start_ms = -1
var next_sample = 0
var v4 = false
const MAX_CHANGES = 256
const FIRST_HALF_HOUR = 1800000


func _ready():
	# Sample paused frames too. Otherwise an entire read or pause looks like
	# one long stall on the first frame back on the street.
	process_mode = Node.PROCESS_MODE_ALWAYS
	v4 = demo.has_method("district") and demo.get("table") != null
	for item in ClassDB.class_get_integer_constant_list("Performance"):
		if item.begins_with("PIPELINE_COMPILATIONS_"):
			monitors[item.trim_prefix("PIPELINE_COMPILATIONS_")] = (
				ClassDB.class_get_integer_constant("Performance", item)
			)
	for k in monitors:
		previous[k] = Performance.get_monitor(monitors[k])


func _zone():
	if demo.roof_active:
		return "roof"
	if is_instance_valid(demo.bar_scene):
		var post = demo.bar_scene.post
		return "arcade" if post and post.encore else "bar"
	if is_instance_valid(demo.street_scene):
		var road = demo.street_scene
		if road.subway.inside:
			return "subway"
		if road.house and road.house.exterior.calls.room:
			return "workshops"
		if road.house and road.house.reel.visible:
			return "dream"
		if road.house and road.house.active:
			return "rooms" if road.house.address >= 0 else "hall"
		if road.grocery and road.grocery.inside:
			return "bodega"
		return "street"
	return "transfer"


func _milestone(now, area):
	if not v4 or now < next_sample or timeline.size() >= MAX_CHANGES:
		return
	next_sample = now + 250
	if start_ms < 0:
		if not demo.ready_for_input: return
		start_ms = now
	if now - start_ms > FIRST_HALF_HOUR: return
	var s = demo.table.state
	var bag = demo.errands
	var bank = demo.midway_prizes.bank
	var h = demo.street_scene.house if is_instance_valid(demo.street_scene) else null
	var snapshot = {
		"area": area,
		"intro": demo.negative.index if demo.negative.visible else -1,
		"mode": demo.table.mode,
		"chapter": s.chapter, "cases": s.cases, "purse": s.purse, "stock": s.stock,
		"at_home": is_instance_valid(h) and h.active and h.address == 6,
		"pennies": bag.pennies if is_instance_valid(bag) else -1,
		"tickets": bank.balance, "prize_types": bank.stock.size()
	}
	if snapshot != prior:
		timeline.append({"elapsed_ms": now - start_ms, "state": snapshot})
		prior = snapshot


func _process(_dt):
	if demo._closing:
		return
	var now = Time.get_ticks_usec()
	var ms = (now - last) * .001
	last = now
	var area = _zone()
	if not get_tree().paused:
		_milestone(floori(now / 1000.), area)
	if v4 and start_ms < 0 and not demo.ready_for_input:
		area = "loading"
	elif get_tree().paused:
		area = "paused"
	var initial = current.is_empty()
	if current != area:
		current = area
		if not zones.has(area):
			zones[area] = {
				"frames": 0, "seconds": 0., "peak_draws": 0, "use_presses": 0, "bins": {}
			}
		if initial:
			return
	var z = zones[area]
	# Preserve the first crossing and worst frame even after the ring rolls
	# over. Both can disappear from a 99th percentile during a long visit.
	if z.frames == 0:
		z.first_frame_ms = snappedf(ms, .01)
	z.longest_frame_ms = maxf(z.get("longest_frame_ms", 0.), snappedf(ms, .01))
	z.frames += 1
	z.seconds += ms * .001
	z.peak_draws = maxi(
		z.peak_draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	)
	var row = [
		now,
		area,
		snappedf(ms, .01),
		snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000., .01),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	]
	for k in monitors:
		var value = Performance.get_monitor(monitors[k])
		var count = maxi(0, int(value - previous[k]))
		previous[k] = value
		row.append(count)
		z[k] = z.get(k, 0) + count
	if samples.size() < LIMIT:
		samples.append(row)
	else:
		samples[cursor] = row
	cursor = (cursor + 1) % LIMIT
	var bin = mini(1000, roundi(ms))
	z.bins[bin] = z.bins.get(bin, 0) + 1


func _input(event):
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.keycode == KEY_E
		and not get_tree().paused
		and zones.has(current)
	):
		zones[current].use_presses += 1


func _exit_tree():
	var report = zones.duplicate(true)
	for z in report.values():
		var bins = z.bins.keys()
		bins.sort()
		var n = 0
		for b in bins:
			n += z.bins[b]
			if n >= z.frames * .99:
				z.p99_ms_capped_1000 = b
				break
		z.erase("bins")
		z.mean_ms = z.seconds * 1000. / maxi(1, z.frames)
	report["frame_columns"] = (
		["ticks_us", "zone", "frame_ms", "physics_ms", "video_bytes", "texture_bytes"]
		+ monitors.keys()
	)
	report["recent_frames"] = samples.slice(cursor) + samples.slice(0, cursor)
	var path = OS.get_environment("ORISON_SHOWCASE_QA")
	if not timeline.is_empty():
		var changes = FileAccess.open(
			("user://" if path.is_empty() else path).path_join("first_visit.json"), FileAccess.WRITE
		)
		if changes:
			changes.store_string(JSON.stringify({
				"ready_ms": start_ms, "events": timeline, "at_limit": timeline.size() == MAX_CHANGES
			}, "  "))
			changes.close()
	var file = FileAccess.open(
		("user://" if path.is_empty() else path).path_join("visit_log.json"), FileAccess.WRITE
	)
	if file:
		file.store_string(JSON.stringify(report, "  "))
