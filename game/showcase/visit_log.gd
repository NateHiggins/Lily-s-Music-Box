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


func _ready():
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


func _process(_dt):
	if demo._closing:
		return
	var now = Time.get_ticks_usec()
	var ms = (now - last) * .001
	last = now
	var area = _zone()
	if current != area:
		current = area
		if not zones.has(area):
			zones[area] = {
				"frames": 0, "seconds": 0., "peak_draws": 0, "use_presses": 0, "bins": {}
			}
		return
	var z = zones[area]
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
	var file = FileAccess.open(
		("user://" if path.is_empty() else path).path_join("visit_log.json"), FileAccess.WRITE
	)
	if file:
		file.store_string(JSON.stringify(report, "  "))
