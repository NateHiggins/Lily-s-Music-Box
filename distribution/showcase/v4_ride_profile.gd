extends "v4_negative.gd"
## Time real presentation frames without readback. The parent then exercises
## all interactive shots, including the photo, skip and rooftop controls.
var timings = {}


func sample(section, seconds):
	await RenderingServer.frame_post_draw
	var start = Time.get_ticks_usec()
	var last = start
	var ms = []
	var calls = []
	while last - start < seconds * 1000000:
		await RenderingServer.frame_post_draw
		var now = Time.get_ticks_usec()
		ms.append((now - last) * .001)
		last = now
		calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	ms.sort()
	calls.sort()
	var n = ms.size()
	timings[section] = {
		"frames": n, "seconds": (last-start) * .000001,
		"median_ms": ms[n/2], "p95_ms": ms[ceili(n*.95)-1],
		"p99_ms": ms[ceili(n*.99)-1], "max_ms": ms[-1],
		"over_33ms": ms.filter(func(value): return value > 1000./30.).size(),
		"median_draws": calls[n/2], "disabled": root.disable_3d
	}
	print("REEL ", section, " ", timings[section])


func ride():
	timings["display"] = [str(root.get_texture().get_size()), DisplayServer.window_get_vsync_mode(), Engine.max_fps,
		RenderingServer.get_video_adapter_name(), Engine.get_version_info().string]
	await create_timer(1.).timeout
	await sample("car", 6.)
	verify(film.beat == "car" and film.t >= 6., "uninterrupted opening car")
	await super()
	verify(not root.disable_3d, "roof restored after replay skip")
	await sample("return", 2.)
	var out = FileAccess.open(folder + "/frames.json", FileAccess.WRITE)
	out.store_string(JSON.stringify(timings, "  "))
	out.close()
