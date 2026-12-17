extends "v4_year_live.gd"
## Four complete April performances, standard / short / short / standard.
## Run as a private probe. No changes to the installed camera or scene.
var ranges = [3200., 12., 12., 3200.]
var rows = []
var normal_far = 3200.
var lens

func story_scope():
	return ["v4_counter_camera", "Four live April shows with a temporary far plane on the seltzer insert"]


func shot(label: String) -> void:
	await super("%d-" % (finished.size() + 1) + label)


func _start_voice_check(bar):
	super(bar)
	lens = bar.director
	normal_far = lens.far
	verify(is_equal_approx(normal_far, 3200.), "normal range at song start")
	verify(lens.cuts[4][1] == "fizz", "April seltzer cut")
	RenderingServer.frame_pre_draw.connect(_range_for_cut)
	RenderingServer.frame_post_draw.connect(_record_cost)


func _range_for_cut():
	var target = ranges[finished.size()] if lens.mark == 4 else normal_far
	if not is_equal_approx(lens.far, target):
		lens.far = target


func _record_cost():
	if lens.mark in [3,4,5]:
		rows.append([finished.size()+1, lens.mark, lens.score_time, lens.far,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])


func _end_voice_check(song):
	RenderingServer.frame_pre_draw.disconnect(_range_for_cut)
	RenderingServer.frame_post_draw.disconnect(_record_cost)
	verify(is_equal_approx(lens.far, normal_far), "range restored before credits")
	lens.far = normal_far
	super(song)
	var report = FileAccess.open(folder + "/counter-frames.json", FileAccess.WRITE)
	report.store_string(JSON.stringify(rows))
	report.close()
