extends "v4_walk.gd"
## Packaged solo roof, real camera and weather owners. The clear October
## evening and held aurora are staged to straddle a late-year phase boundary.
const WRAP = 1000.
const RATE = 24.
const AT = 346 * 86400. + 21 * 3600. - 1.5
var metrics = {"looks": {}, "frames": [], "max_error": 0.}
var sky
var palette


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810.):
		verify(false, "world ready")
		_finish()
		return
	await press(KEY_1)
	verify(demo.roof_active and not demo.bill.menu and not demo.negative.visible, "solo roof")
	var boot = root.get_node("GameBoot")
	var prior = boot.look_override
	for node in demo.player.get_children():
		if node.has_method("look") and node.get("_look") != null:
			palette = node
	sky = demo.manager.sky
	metrics.renderer = RenderingServer.get_current_rendering_method()
	metrics.shader = sky.shader.resource_path
	metrics.size = str(root.size)
	metrics.default_look = boot.world_look()
	verify(metrics.renderer == "forward_plus" and palette != null, "roof palette present")
	verify(metrics.shader == "res://shaders/queens_weather_sky.gdshader", "Queens sky")
	verify(demo._stops[0].id == "aurora", "first stop is northern lights")
	if failures:
		_finish()
		return
	demo._sky_speed = 0.
	demo._visit_stop(0, true)
	demo.preview_clock.seek(AT / 60.)
	demo._published_position = INF
	demo.refresh_weather()
	demo.player.set_physics_process(false)
	demo.overlay.hide()
	demo.bill.modulate.a = 0.
	for i in 32:
		await RenderingServer.frame_post_draw
	metrics.date = demo.preview_clock.local_datetime()
	metrics.camera = str(demo.player.camera.global_transform)
	metrics.fov = demo.player.camera.fov
	metrics.bearing = sky.get_shader_parameter("spectacle_bearing")[demo._stops[0].slot]
	verify(sky.get_shader_parameter("spectacle")[demo._stops[0].slot] > .95, "aurora on")
	await _looks(boot)
	boot.look_override = prior
	for i in 8:
		await RenderingServer.frame_post_draw
	await _motion()
	_finish()


# Mean RGB difference on the same sky and city patches, in eight-bit units.
func _difference(a, b, start, end):
	var amount = 0.
	var count = 0
	for y in range(int(start * a.get_height()), int(end * a.get_height()), 4):
		for x in range(int(.32 * a.get_width()), int(.66 * a.get_width()), 4):
			var d = a.get_pixel(x, y) - b.get_pixel(x, y)
			amount += absf(d.r) + absf(d.g) + absf(d.b)
			count += 1
	return 85. * amount / count


func _looks(boot):
	var stock
	for mode in ["stock", "cel", "comic"]:
		boot.look_override = mode
		for i in 8:
			await RenderingServer.frame_post_draw
		var passes = palette._active.passes if palette._active else 0
		var image = root.get_texture().get_image()
		verify(image.save_png(folder + "/" + mode + ".png") == OK, "save " + mode)
		verify(palette.look() == mode and (mode == "stock" or passes > 0), "applied " + mode)
		if mode == "stock":
			stock = image
		var air = _difference(stock, image, .15, .39)
		var city = _difference(stock, image, .77, .89)
		metrics.looks[mode] = {"passes": passes, "sky_mae": air, "city_mae": city}
		print("CLEAR SKY ", mode, " ", metrics.looks[mode])
		if mode != "stock":
			verify(air < 2.5, "sky retains stock colour in " + mode)
			verify(city > 1., "city retains " + mode)


func _motion():
	var file = FileAccess.open(folder + "/aurora.mjpeg", FileAccess.WRITE)
	var pose = demo.player.camera.global_transform
	var last = float(sky.get_shader_parameter("spectacle_time"))
	var wraps = 0
	var backwards = 0
	for part in [[1., 72], [0., 8], [-60., 8], [12., 8]]:
		demo._sky_speed = part[0]
		var worst = 0.
		for i in part[1]:
			await RenderingServer.frame_post_draw
			var seconds = demo.preview_clock.position_minutes * 60.
			var value = float(sky.get_shader_parameter("spectacle_time"))
			var step = wrapf(value - last, -WRAP * .5, WRAP * .5)
			worst = maxf(worst, absf(step - part[0] / RATE))
			if value < last - WRAP * .5:
				wraps += 1
			if value > last + WRAP * .5:
				backwards += 1
			metrics.frames.append([seconds, value, step, part[0]])
			last = value
			var image = root.get_texture().get_image()
			image.resize(960, roundi(960. * image.get_height() / image.get_width()))
			file.store_buffer(image.save_jpg_to_buffer(.98))
		print("CLEAR SKY rate ", part[0], " max step error ", worst)
		metrics.max_error = maxf(metrics.max_error, worst)
		verify(worst < .00025, "continuous phase at speed " + str(part[0]))
	file.close()
	verify(wraps == 1 and backwards == 1, "crossed phase wrap both ways")
	verify(demo.player.camera.global_transform.is_equal_approx(pose), "stationary roof lens")
	verify(metrics.frames.size() == 96, "96 rendered frames")


func _finish():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var report = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_clear_sky",
		"scope": "One stationary solo roof. Forced October aurora at fixed 24 fps.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"metrics": metrics,
		"status": "PASS" if not failures else "FAIL"
	}
	receipt.store_string(JSON.stringify(report, "  "))
	receipt.close()
	quit(1 if failures else 0)
