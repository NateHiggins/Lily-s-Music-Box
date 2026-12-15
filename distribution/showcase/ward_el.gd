extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0


## Source QA via the Godot lane with fresh APPDATA and ORISON_SHOWCASE_QA.
## Stage each approach, then walk in, play and walk out with normal inputs.
func _initialize() -> void:
	if (
		folder.is_empty()
		or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder.trim_suffix("/") + "/")
	):
		quit(9)
		return
	ProjectSettings.load_resource_pack(folder + "/media.zip")
	run.call_deferred()


func verify(ok: bool, label: String) -> void:
	checks.append({"claim": label, "passed": ok})
	print("SHOWCASE CHECK ", label, " ", ok)
	if not ok:
		failures += 1


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	print(
		"PROFILE ",
		label,
		" fps ",
		Engine.get_frames_per_second(),
		" draws ",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	)
	var frame := root.get_texture().get_image()
	if frame.get_width() > 1920:
		frame.resize(1920, roundi(1920.0 * frame.get_height() / frame.get_width()))
	frame.save_jpg(folder + "/" + label + ".jpg", .9)


func run() -> void:
	create_timer(2200.).timeout.connect(
		func():
			verify(false, "timeout")
			_save_checks()
			quit(3)
	)
	if not current_scene:
		change_scene_to_file("res://showcase/main.tscn")
		await scene_changed
	demo = current_scene
	if demo.get_script() == null:
		quit(3)
		return
	if not await until(func() -> bool: return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	print("PLAYBILL READY ms ", Time.get_ticks_msec())
	await create_timer(.65).timeout
	verify(demo.player.flashlight.visible and demo.player.flashlight.light_energy > .1, "roof beam")
	demo._finish_roof(false)
	await create_timer(6.5).timeout
	var road = demo.street_scene
	var p = demo.player
	var h = road.house
	var w = h.exterior
	var c = w.calls
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	h.next_practice = 99999.
	await route(road, w, c)
	_save_checks()
	quit(failures)


func route(street, w, c):
	var station = demo.world.find_child("EasternPlazaStation", true, false)
	var train = w.row.plaza.train
	print(
		"FRAME ",
		station.global_transform,
		" car ",
		train.global_transform,
		" ward ",
		w.global_transform
	)
	await place(station, Vector3(29, .13, -4.2), Vector3(36, 1.9, -4.2))
	for j in 110:
		await process_frame
	await shot("entry")
	for step in [
		[37.84, -4.2, 3.1],
		[37.84, -5.75, 3.1],
		[30.75, -5.75, 6.2],
		[30.75, 4.775, 6.2],
		[36.96, 4.775, 8.79],
		[36.96, 3.225, 8.79],
		[30.83, 3.225, 11.38],
		[30.83, 6., 11.38],
		[59., 6., 11.38],
		[60.9, 4.775, 11.38],
		[67.25, 4.775, 14.03],
		[67.25, 3.225, 14.03],
		[60.9, 3.225, 16.68],
		[60.9, 5.9, 16.68],
		[74., 5.9, 16.68]
	]:
		await walk_to(station, Vector2(step[0], step[1]))
		var p = station.to_local(demo.player.global_position)
		print("POINT ", step, " ", p)
		verify(absf(p.y - step[2]) < .28, "height")
		await shot("at" + str(checks.size()))
		if failures:
			return
	var rail = w.railway
	var wallet = demo.errands.pennies
	await walk_to(station, Vector2(79, 5.9))
	for stop in 2:
		var car = rail.cab
		aim(car, Vector3(0, 1.34, 0))
		await create_timer(.4).timeout
		await shot("board" + str(stop))
		Input.action_press("move_forward")
		var ok = await until(func(): return rail.riding, 2.4)
		Input.action_release("move_forward")
		print("BOARD ", stop, " ", car.to_local(demo.player.global_position))
		verify(ok, "walk aboard " + str(stop))
		if not ok:
			return
		for t in [2., 7., 12., 18., 23.]:
			await until(func(): return rail.elapsed >= t, 12.)
			aim(
				car,
				Vector3(0, 1.37, -8) if t == 12. else Vector3(8 if stop == 0 else -8, 1.47, -.65)
			)
			await create_timer(.12).timeout
			await shot("trip" + str(stop) + "_" + str(int(t)))
			var loc = car.to_local(demo.player.global_position)
			print("RIDE ", car.global_position, " ", loc)
			verify(loc.length() < .11 and rail.wheels.playing, "on rail " + str(t))
		if stop == 0:
			aim(car, Vector3(0, 1.45, 9))
			Input.action_press("move_forward")
		verify(await until(func(): return not rail.riding, 8.), "arrive")
		await create_timer(.67).timeout
		Input.action_release("move_forward")
		verify(not rail.riding and rail.trips == stop + 1, "no accidental return")
		await create_timer(.24).timeout
		verify(demo.player.is_physics_processing() and demo.player.is_on_floor(), "footing")
		if stop == 0:
			await walk_to(rail.deck, Vector2(0, -4))
			aim(rail.deck, Vector3(8, 1., -4))
			await shot("keys")
			await walk_to(rail.deck, Vector2(9, -4))
			verify(w.galleries.piano.phrase == [4, 7, 12, 9, 2], "pocket tune")
			aim(rail.deck, Vector3(9, 1.57, -11))
			verify(
				await until(func(): return rail.answered >= 5, 3.) and rail.echo.playing,
				"rail canary answers five notes"
			)
			await shot("view")
			await walk_to(rail.deck, Vector2(0, -4))
			verify(w.galleries.piano.phrase == [2, 9, 12, 7, 4], "reverse melody")
			await walk_to(rail.deck, Vector2(-9, -4))
			aim(rail.deck, Vector3(-38, 4., -4))
			await shot("north")
			var zoom = InputEventMouseButton.new()
			zoom.button_index = MOUSE_BUTTON_RIGHT
			zoom.pressed = true
			Input.parse_input_event(zoom)
			await create_timer(.7).timeout
			verify(demo.player.camera.fov < 38., "north end zoom")
			await shot("glass")
			zoom = zoom.duplicate()
			zoom.pressed = false
			Input.parse_input_event(zoom)
			await walk_to(rail.deck, Vector2(0, -4))
			verify(demo.player.camera.fov > 70., "normal view restored")
	verify(
		rail.trips == 2 and not rail.at_far and demo.errands.pennies == wallet, "free round trip"
	)
	for mark in [
		[61, 6],
		[61, 3.225],
		[67.2, 3.225],
		[67.2, 4.775],
		[61, 4.775],
		[61, 6],
		[46, 6],
		[30.8, 6],
		[30.8, 3.225],
		[36.97, 3.225],
		[36.97, 4.775],
		[30.8, 4.775],
		[30.8, -5.75],
		[37.8, -5.75],
		[37.8, -4.2],
		[30., -4.2]
	]:
		await walk_to(station, Vector2(mark[0], mark[1]))
		print("HOME ", mark, " ", station.to_local(demo.player.global_position))
		if not checks.back().passed:
			await shot("miss")
			return
	verify(absf(station.to_local(demo.player.global_position).y) < .25, "back at grade")
	await shot("home")


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_el",
				"scope": "Isolated V3 source player",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()


func place(shop, at, target):
	stage(shop, at, target)
	await create_timer(.25).timeout
	aim(shop, target)
	await create_timer(.21).timeout


func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())


func stage(parent, at, target):
	demo.player.global_position = parent.to_global(at)
	demo.player.velocity = Vector3.ZERO
	demo.player.reset_physics_interpolation()
	aim(parent, target)


func aim(parent, target):
	var body = demo.player
	var dir = parent.to_global(target) - body.camera.global_position
	body.global_rotation.y = atan2(-dir.x, -dir.z)
	body.camera.rotation = Vector3(atan2(dir.y, Vector2(dir.x, dir.z).length()), 0, 0)


func walk_to(h, mark):
	var deadline = Time.get_ticks_msec() + 12500
	var p = demo.player
	while Time.get_ticks_msec() < deadline:
		var at = h.to_local(p.global_position)
		var diff = mark - Vector2(at.x, at.z)
		if diff.length() < .17:
			break
		var heading = h.global_basis * Vector3(diff.x, 0., diff.y)
		p.global_rotation.y = atan2(-heading.x, -heading.z)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	await create_timer(.25).timeout
	var pos = h.to_local(p.global_position)
	verify(mark.distance_to(Vector2(pos.x, pos.z)) < .5, "walked to " + str(mark))
