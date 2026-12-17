extends "v4_duet_route.gd"
## Paired dance stress test. Run with --fixed-fps 24, as on the film desktop.
## Stage just the invitation. Real inputs start the dance and turn the dial.
var captures = 0
var paused_at = -1.
var queue_delay = 0.
var resumed = false


func route_pair():
	cities = [demo, sun]
	views = [root, panel]
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for city in cities:
		city._finish_roof(false)
		if not await until(func(): return city.street_scene and city.street_scene.phase == city.street_scene.Phase.WALK, 25.):
			verify(false, "street access")
			return
		city.street_scene.house.next_practice = 99999.
	demo.table.state.purse = 5
	demo.table.change(6)
	await milestone(6, 5)
	if failures:
		return
	RenderingServer.frame_post_draw.connect(_record)
	await dance()
	RenderingServer.frame_post_draw.disconnect(_record)
	verify(captures > 300 and paused_at >= 0. and resumed, "recorded dance including pause")
	print("DANCE ", captures, " frames, peak pair ", drift, " peak clock ", worst_clock_error)


func _record():
	if demo.table.state.chapter != 7:
		return
	var frame = root.get_texture().get_image()
	frame.resize(1920, 804, Image.INTERPOLATE_BILINEAR)
	frame.save_jpg_to_buffer(.95)
	captures += 1


func _sample_dance():
	if paused_at < 0. and demo.table.state.time > 6.:
		paused_at = demo.table.state.time
		paused = true
		queue_delay = .6
	if paused:
		queue_delay -= 1. / 24.
		if queue_delay <= 0.:
			verify(absf(demo.table.state.time - paused_at) < .1, "host clock holds")
			verify(absf(sun.table.state.time - paused_at) < .2, "partner clock holds")
			verify(absf(sun.record.get_playback_position() - paused_at) < .3, "music holds")
			paused = false
		return false
	if paused_at >= 0. and not resumed:
		if demo.record.stream_paused or sun.record.stream_paused:
			print("Holding on resume ", demo.table.state.time, " ", sun.table.state.time)
		elif demo.record.playing and sun.record.playing:
			resumed = true
			verify(demo.table.state.time - paused_at < .25, "both tracks resume promptly")
	return super()


func until(test: Callable, seconds: float) -> bool:
	# The test renders slower than real time. The lane keeps a wall-time ceiling.
	var frames = ceili(24. * seconds)
	while not test.call() and frames > 0:
		await process_frame
		frames -= 1
	return bool(test.call())
