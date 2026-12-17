extends "v4_first_errand.gd"
## Reuse the walking route, without any screen copies or JPEG compression.
## Raw wall-clock samples include stalls. Keep settle time outside each sample.
var stations = {}

func story_scope():
	return ["v4_frame_walk", "Fixed gaze after walking, no screenshots"]

func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	if label not in ["menu", "edge", "landing", "milk", "till", "arcade", "station_route"]:
		return
	await create_timer(1.).timeout
	var samples = []
	var draws = []
	var start = Time.get_ticks_usec()
	var prev = start
	while prev - start < 12000000:
		await process_frame
		var now = Time.get_ticks_usec()
		samples.append(now - prev)
		draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prev = now
	stations[label] = {"us":samples, "draws":draws, "viewport":str(root.size)}
	var file = FileAccess.open(folder + "/frame_times.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(stations))
	file.close()
	print("FRAME SAMPLE ", label, " ", samples.size(), " frames, mean ms ", (prev-start)*.001/samples.size())
