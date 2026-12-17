extends "v4_walk.gd"

var frames = []
var seen = {}
var readback_us = 0

func story_scope():
	return ["v4_marquee", "Observe the boot curtain on presented frames until controls unlock"]

func observe():
	if not is_instance_valid(demo) or not is_instance_valid(demo.loading_progress):
		return
	var meter = demo.loading_progress
	if not meter.is_visible_in_tree():
		return
	var line = demo.loading_caption
	var step = meter.value
	var stamp = Time.get_ticks_msec()
	var row = [stamp, step, line.text, line.size.x, line.get_minimum_size().x]
	frames.append(row)
	if step in seen:
		return
	seen[step] = true
	print("CURTAIN ", row)
	if frames.size() == 1 or int(step) in [4, 5, 9, 11, 13, 14]:
		var started = Time.get_ticks_usec()
		var image = root.get_texture().get_image()
		image.resize(960, roundi(960. * image.get_height() / image.get_width()))
		image.save_jpg(folder + "/step%02d.jpg" % step, .91)
		readback_us += Time.get_ticks_usec()-started

func run():
	RenderingServer.frame_post_draw.connect(observe)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	var size = OS.get_environment("ORISON_TEST_WIDTH").to_int()
	if size in [1024,1280]:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(size, 720))
	verify(await until(func(): return demo.ready_for_input, 280.), "controls unlock")
	RenderingServer.frame_post_draw.disconnect(observe)
	var ready = Time.get_ticks_msec()
	var file = FileAccess.open(folder + "/curtain.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"frames":frames, "ready":ready, "screenshot_us":readback_us,
		"world_stages":demo.world.startup_milestones, "world_ms":demo.world.startup_ms,
		"system":Engine.get_version_info().string, "adapter":RenderingServer.get_video_adapter_name(),
		"window":str(DisplayServer.window_get_size()), "vsync":DisplayServer.window_get_vsync_mode(),
		"fps_limit":Engine.max_fps
	},"  "))
	file.close()
	verify(frames.size() >= 5, "marquee presents ongoing work")
	verify(seen.has(14.0), "completed progress displayed")
	var ordered = true
	for i in range(1,frames.size()):
		if frames[i][1] < frames[i-1][1]:
			ordered = false
	verify(ordered, "progress never reverses")
	verify(frames.all(func(row): return not "Roof to Harukiya" in row[2]), "no legacy route title")
	await create_timer(.5).timeout
	await shot("welcome")
	verify(demo.bill.menu and not demo.table.net, "front menu ready offline")
	_save_checks()
	quit(failures)
