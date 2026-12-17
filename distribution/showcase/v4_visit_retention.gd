extends "v4_walk.gd"

var _closing := false
var roof_active := true
var bar_scene
var street_scene


func story_scope():
	return ["v4_visit_retention", "Synthetic opt-in timing counters after the recent frame buffer wraps"]


func run():
	var meter = load("res://showcase/visit_log.gd").new()
	meter.demo = self
	root.add_child(meter)
	meter.set_process(false)
	meter._process(0.)
	roof_active = false
	meter.last = Time.get_ticks_usec() - 2100000
	meter._process(0.)
	meter.last = Time.get_ticks_usec() - 3100000
	meter._process(0.)
	for i in meter.LIMIT + 1:
		meter._process(0.)
	meter.free()
	var report = JSON.parse_string(FileAccess.get_file_as_string(folder + "/visit_log.json"))
	verify(report.transfer.frames == 3603, "all intervals counted")
	verify(report.recent_frames.size() == 3600, "bounded recent frame buffer")
	verify(report.transfer.first_frame_ms >= 2100 and report.transfer.first_frame_ms < 3000, "initial crossing preserved")
	verify(report.transfer.longest_frame_ms >= 3100, "longest interval uncapped and retained")
	verify(report.transfer.p99_ms_capped_1000 < 1000, "rare stalls separate from percentile")
	verify(not report.roof.has("first_frame_ms"), "empty zone has no invented reading")
	_save_checks()
	quit(1 if failures else 0)
