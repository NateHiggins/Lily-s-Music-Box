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
	if FileAccess.file_exists(folder + "/media.zip"):
		ProjectSettings.load_resource_pack(folder + "/media.zip")
	else:
		verify(
			ProjectSettings.get_setting("application/run/main_scene") == "res://showcase/v4.tscn",
			"pack entry scene"
		)
		verify(
			(
				ProjectSettings.get_setting("application/config/custom_user_dir_name")
				== "OrisonV4Private"
			),
			"separate settings"
		)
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
		change_scene_to_file("res://showcase/v4.tscn")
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
	await shot("menu")
	await press(KEY_1)
	verify(
		demo.table.mode == 1 and demo.table.net == null and not demo.bill.menu,
		"solo without a socket"
	)
	await press(KEY_F6)
	verify(demo.bill.signal_time > 0, "gesture key")
	await press(KEY_F4)
	verify(demo.bill.menu, "open table")
	await press(KEY_0)
	verify(not demo.table.mode, "leave")
	await press(KEY_F4)
	await press(KEY_3)
	verify(demo.bill.input_ip, "address field")
	await press(KEY_ESCAPE)
	await press(KEY_1)
	await shot("roof")
	verify(demo.table.mode == 1, "return solo")
	verify(demo.table.start(Table.HOST, "", 32416, "127.0.0.1") == OK, "host")
	verify(guest.start(Table.GUEST, "127.0.0.1", 32416) == OK, "connect")
	waving = true
	await create_timer(1.35).timeout
	verify(guest.connected and demo.neighbour and demo.neighbour.visible, "visible neighbour")
	await shot("wave")
	waving = false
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
	guest.stop()
	_save_checks()
	quit(failures)


const Table = preload("res://showcase/v4/evening.gd")
var guest = Table.new()
var waving = false
var offset = Vector3(0, 0, -1.69)


func _process(delta):
	if guest.mode and demo and is_instance_valid(demo.player):
		var p = demo.player
		guest.step(
			delta,
			[
				demo.district(),
				p.global_position + p.global_basis * offset,
				float(p.global_rotation.y + PI),
				waving,
				false,
				0
			]
		)
	return false


func press(k):
	var e = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await create_timer(.32).timeout


func route(street, w, c):
	var shop = street.grocery
	var rail = w.railway
	var host = demo.table
	var p = demo.player
	await place(shop, Vector3(.28, .12, -3.75), Vector3(1.6, 1.35, -4.796))
	print("HALF BAKED ", shop.to_local(p.global_position), " ", demo.district())
	verify(shop.action != "quart", "no duplicate delivery prompt")
	await shot("quart")
	await press(KEY_F7)
	verify(shop.carrying and shop.carried.visible, "fitted first person hold")
	await shot("hold")
	verify(host.state.owner == 0 and host.state.chapter == 1, "lift bottle")
	await press(KEY_F7)
	verify(host.state.owner == 1 and guest.state.chapter == 2, "handoff")
	verify(not shop.carrying and not shop.milk.visible, "one physical bottle")
	await shot("pass")
	await place(shop, Vector3(0, .12, -3.05), Vector3(-1.474, 1.769, -2.097))
	guest.action = true
	await create_timer(.55).timeout
	verify(host.state.chapter == 3 and guest.state.purse == 5, "guest delivers")
	await shot("till")
	if failures:
		return
	await place(street.bar, street.gateway + Vector3.UP * .08, street.gateway + Vector3(0, 1.4, 5))
	if not demo.bar_scene:
		street._enter()
	await create_timer(.9).timeout
	verify(demo.district() == "arcade", "arcade admitted")
	if failures:
		return
	for i in 3:
		await press(KEY_F7)
		if i == 1:
			await shot("relay")
		guest.action = true
		await create_timer(.36).timeout
	verify(host.state.chapter == 4, "relay complete")
	demo.bar_scene.post.encore.leave(true)
	await create_timer(.8).timeout
	await place(rail, Vector3(79, 16.8, 5.87), Vector3(79, 18, 9.2))
	Input.action_press("move_forward")
	var boarded = await until(func(): return rail.riding, 3.)
	Input.action_release("move_forward")
	verify(boarded, "board local")
	if not boarded:
		return
	await create_timer(7.).timeout
	await shot("train")
	verify(await until(func(): return rail.at_far and not rail.riding, 45.), "arrive")
	await create_timer(.65).timeout
	await press(KEY_F7)
	verify(host.state.chapter == 5, "both at overlook")
	await walk_to(rail.deck, Vector2(0, -4))
	await walk_to(rail.deck, Vector2(9, -4))
	await press(KEY_F7)
	verify(host.state.chapter == 6, "pocket the phrase")
	await shot("piano")
	await walk_to(rail.deck, Vector2(0, -4))
	aim(rail.cab, Vector3(0, 1.4, 0))
	Input.action_press("move_forward")
	boarded = await until(func(): return rail.riding, 3.)
	Input.action_release("move_forward")
	verify(boarded and await until(func(): return not rail.riding, 50.), "return")
	await place(street.bar, Vector3(4.875, .11, 27.), Vector3(4.875, 1.55, 29.))
	if not demo.bar_scene:
		street._enter()
	await create_timer(1.2).timeout
	verify(demo.district() == "bar", "bar admitted")
	await press(KEY_F7)
	guest.action = true
	await create_timer(3.).timeout
	verify(host.state.chapter == 7 and demo.record.playing, "duet record")
	await shot("dance")
	await until(func(): return host.state.time > 16., 25.)
	await shot("dream")
	for id in Table.DREAM:
		if id == 0:
			await press(KEY_F7)
		else:
			guest.action = true
			await create_timer(.38).timeout
	verify(host.state.chapter == 8 and guest.state.purse == 7, "dream to Orison")
	await shot("cases")
	demo.return_to_street(true)
	await create_timer(.6).timeout
	var h = street.house
	h.enter(true)
	offset = Vector3(-3., 0., -2.)
	await place(h, Vector3(1.85, 10.29, -3.15), Vector3(.18, 11.79, -3.15))
	await create_timer(.75).timeout
	for i in 3:
		await press(KEY_F7)
	verify(
		host.state.stock == 3 and guest.state.purse == 1 and demo.keepsake.car.visible,
		"buy three home improvements"
	)
	await shot("home")
	await press(KEY_F7)
	verify(host.state.stock == 3 and host.state.purse == 1, "no overdraft")


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_walk",
				"scope": "V4 player and scripted ENet guest",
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
