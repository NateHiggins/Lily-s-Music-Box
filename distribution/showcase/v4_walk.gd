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
	await casting()
	if failures:
		_save_checks()
		quit(failures)
		return
	await press(KEY_F6)
	verify(demo.bill.signal_time > 0, "gesture key")
	await press(KEY_F4)
	verify(demo.bill.menu, "open table")
	await press(KEY_0)
	verify(not demo.table.mode, "leave")
	await press(KEY_F4)
	await press(KEY_3)
	verify(demo.bill.input_ip, "address field")
	demo.bill.address = "127.0.0.1"
	await press(KEY_ENTER)
	await press(KEY_0)
	verify(demo.bill.entering_code and demo.bill.code == "0", "leading zero on invitation")
	await press(KEY_BACKSPACE)
	verify(demo.bill.code.is_empty(), "correct invitation")
	await press(KEY_ESCAPE)
	await press(KEY_ESCAPE)
	await press(KEY_1)
	await shot("roof")
	verify(demo.table.mode == 1, "return solo")
	verify(demo.table.start(Table.HOST, "", 32416, "127.0.0.1") == OK, "host")
	verify(guest.start(Table.GUEST, "127.0.0.1", 32416, "*", demo.table.invite) == OK, "connect")
	guest.appearance = [4, 4, 3, 2, 3]
	visit("roof", demo.player.to_global(Vector3(0, 0, -2.)))
	waving = true
	await create_timer(1.35).timeout
	verify(guest.connected and demo.neighbour and demo.neighbour.visible, "visible neighbour")
	verify(
		guest.partner_look == [5, 4, 2, 0, 0] and demo.neighbour.appearance == guest.appearance,
		"two different costumes"
	)
	await shot("wave")
	paused = true
	await create_timer(1.1, true).timeout
	verify(guest.away and demo.table.connected, "pause keeps live table")
	paused = false
	await create_timer(.65).timeout
	verify(not guest.away, "resume table")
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
	if not failures:
		await switch_seats()
	if not failures:
		await telephone_tour(h)
	guest.stop()
	_save_checks()
	quit(failures)


# Resolve after mounting the test package. A preload here pins the base
# client's save reader even when the overlay supplies a newer one.
var Table:
	get:
		if Table == null:
			Table = load("res://showcase/v4/evening.gd")
		return Table
var guest:
	get:
		if guest == null:
			guest = Table.new()
		return guest
var waving = false
var visitor = ["roof", Vector3.ZERO, 0., false, false, 0]
var line


func visit(zone, feet):
	visitor[0] = zone
	visitor[1] = feet
	var look = demo.player.global_position - feet
	visitor[2] = atan2(-look.x, -look.z)


func _process(delta):
	if guest.mode:
		# The second endpoint owns its pose. Its train clock comes from
		# the wire and it positions itself from the surveyed track.
		if line:
			var clock = guest.trains.clock() - guest.trains.DWELL
			var service = guest.trains.service
			if service[2] & 2 and clock >= 0.:
				guest.trains.ticket = -1
				var progress = line.progress_at(clock)
				var at = line.track(
					lerpf(line.HOME, line.far_end, progress if service[0] == 0 else 1. - progress)
				)
				visitor[0] = "car"
				visitor[1] = at * Vector3(.66, .025, 0.)
				visitor[2] = at.basis.get_euler().y + PI * .5
			elif visitor[0] == "car" and service[1] < 0.:
				visit(
					"overlook" if service[0] else "street",
					guest.trains.stops[service[0]] * Vector3(-2., 0., -3.6)
				)
		visitor[3] = waving
		guest.step(delta, visitor)
	return false


func press(k):
	var e = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	if k >= KEY_0 and k <= KEY_9:
		e.unicode = k
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await create_timer(.32).timeout
	# Existing route fixtures exercise the real first-frame skip on a fresh profile.
	if k == KEY_1 and demo.get("negative") and demo.negative.visible and demo.negative.beat=="car":
		await press(KEY_ESCAPE)


func route(street, w, c):
	var shop = street.grocery
	var rail = w.railway
	line = rail
	var host = demo.table
	var p = demo.player
	await place(shop, Vector3(.28, .12, -3.75), Vector3(1.6, 1.35, -4.796))
	print("HALF BAKED ", shop.to_local(p.global_position), " ", demo.district())
	verify(shop.action != "quart", "no duplicate delivery prompt")
	verify(
		not demo.neighbour.visible and host.players[1][0] == "roof",
		"different venues stay separate"
	)
	visit("shop", shop.to_global(Vector3(.2, 0, -5.14)))
	await create_timer(.35).timeout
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
	visit("shop", shop.to_global(Vector3(-.31, 0., -2.7)))
	guest.action = true
	await create_timer(.55).timeout
	verify(host.state.chapter == 3 and guest.state.purse == 5, "guest delivers")
	verify(not demo.neighbour.visible and host.connected, "close partner clears the register")
	await shot("till")
	visit("shop", shop.to_global(Vector3(1.25, 0., -3.6)))
	await create_timer(.4).timeout
	verify(demo.neighbour.visible, "partner returns when separated")
	if failures:
		return
	await place(street.bar, street.gateway + Vector3.UP * .08, street.gateway + Vector3(0, 1.4, 5))
	if not demo.bar_scene:
		street._enter()
	await create_timer(.9).timeout
	verify(demo.district() == "arcade", "arcade admitted")
	if failures:
		return
	await press(KEY_F7)
	verify(host.state.beat == 0, "cannot start while guest is in the bodega")
	var hall = demo.bar_scene.post.encore
	verify(hall.house_bill.self_modulate.a == 0., "visiting machines clear the relay guide")
	if hall.house_bill.visible:
		verify(
			demo.bill.cues.text.begins_with("Visiting machines"),
			"visiting programme in walking captions"
		)
	visit(
		"arcade",
		hall.to_global(hall.to_local(p.global_position).snapped(Vector3.ONE) + Vector3(1., 0., -2.))
	)
	await create_timer(.35).timeout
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
	await create_timer(1.38).timeout
	visit("street", rail.to_global(Vector3(79.48, 16.68, 7.22)))
	guest.trains.ticket = 0
	var boarded = await until(func(): return rail.riding, 6.)
	Input.action_release("move_forward")
	verify(boarded, "board local")
	if not boarded:
		return
	await create_timer(7.).timeout
	verify(guest.trains.service[2] == 3 and visitor[0] == "car", "independent ticket on same train")
	verify(
		absf(rail.elapsed - (guest.trains.clock() - guest.trains.DWELL)) < .32, "rail clocks agree"
	)
	verify(absf(rail.cab.to_local(visitor[1]).x - .66) < 1.2 and rail.seat_x < 0, "distinct seats")
	aim(rail.cab, Vector3(.66, 1.17, 0.))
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
	visit("overlook", rail.deck.to_global(Vector3(.41, 0., -2.)))
	guest.trains.ticket = 1
	boarded = await until(func(): return rail.riding, 6.)
	Input.action_release("move_forward")
	verify(boarded and await until(func(): return not rail.riding, 50.), "return")
	await place(street.bar, Vector3(4.875, .11, 27.), Vector3(4.875, 1.55, 29.))
	if not demo.bar_scene:
		street._enter()
	await create_timer(1.2).timeout
	verify(demo.district() == "bar", "bar admitted")
	var entry = demo.bar_scene.post.entry
	visit("bar", entry + Vector3(1.46, 0., 0.))
	aim(street.bar, street.bar.to_local(visitor[1] + Vector3.UP * 1.04))
	await create_timer(.38).timeout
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
	visit("orison", h.to_global(Vector3(3., 10.2, -2.)))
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


func switch_seats():
	line = null
	await press(KEY_F4)
	await press(KEY_0)
	guest.stop()
	# Stage a different household, with enough money to attempt a purchase.
	guest.save_path = ""
	guest.anchors = demo.table.anchors.duplicate()
	if guest.start(Table.HOST, "", Table.PORT, "127.0.0.1") != OK:
		verify(false, "loopback seat swap")
		return
	guest.state.chapter = 8
	guest.state.purse = 9
	guest.state.stock = 1
	guest.minute = demo.preview_clock.position_minutes
	visit("orison", guest.anchors.box + Vector3(.9, -1., .3))
	await press(KEY_F4)
	await press(KEY_3)
	await press(KEY_ENTER)
	for digit in guest.invite:
		await press(KEY_0 + int(digit))
	await press(KEY_ENTER)
	verify(await until(func(): return demo.table.packet_count > 0, 5.), "join from keyboard")
	if failures:
		return
	verify(
		demo.table.seat == 1 and demo.table.state.stock == 1 and demo.neighbour.visible,
		"visit Moon in 4B"
	)
	await press(KEY_F7)
	verify(guest.state.purse == 9 and demo.table.state.stock == 1, "visitor cannot spend")
	await shot("visit")
	await press(KEY_F4)
	await press(KEY_0)
	guest.stop()
	await press(KEY_F4)
	await press(KEY_1)
	verify(demo.table.state.stock == 3 and demo.table.state.purse == 1, "personal household intact")


func story_scope():
	return ["v4_walk", "V4 player and scripted ENet guest"]


func _save_checks():
	# Collect after the route so startup measurements do not include file I/O.
	if is_instance_valid(demo) and is_instance_valid(demo.get("world")):
		var skyline = demo.world.find_child("CityHorizon", true, false)
		if skyline and skyline.has_meta("window_optical_preparation_ms"):
			print("SKYLINE windows ms ", skyline.get_meta("window_optical_preparation_ms"),
				" collision parts ", skyline.collision_parts, " out of reach ", skyline.unreachable_parts)
		var milestones = demo.world.get("startup_milestones")
		if milestones is Array and not milestones.is_empty():
			var startup = FileAccess.open(folder + "/startup.json", FileAccess.WRITE)
			if startup:
				startup.store_string(JSON.stringify(milestones, "  "))
				startup.close()
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": story_scope()[0],
				"scope": story_scope()[1],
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


func hold_key(down):
	var e = InputEventKey.new()
	e.physical_keycode = KEY_F7
	e.keycode = KEY_F7
	e.pressed = down
	Input.parse_input_event(e)
	await process_frame


func telephone_tour(h):
	var host = demo.table
	host.start(Table.HOST, "", 32419, "127.0.0.1")
	guest.start(Table.GUEST, "127.0.0.1", 32419, "*", host.invite)
	verify(
		await until(func(): return host.connected and guest.packet_count > 0, 5.),
		"household reconnect"
	)
	var d = host.line
	for i in 6:
		var loc = h.FLATS[i]
		var point = Vector3(loc[1], loc[0] * h.H + .09, -2.96)
		visit("orison", h.to_global(point + Vector3(1.05, 0, -.38)))
		guest.room = "line" + str(i)
		await place(h, point, point + Vector3(0, 1.2, -2.))
		verify(host.joint_call() == i, "telephone " + str(i))
		if failures:
			return
		await press(KEY_F7)
		guest.action = true
		verify(
			await until(func(): return d.ready == 3 and d.age > 0., 4.), "two answered " + str(i)
		)
		if failures:
			return
		await shot("call" + str(i))
		match i:
			0:
				guest.held = true
				await create_timer(.3).timeout
				for j in 3:
					await press(KEY_F7)
					await create_timer(.75).timeout
				guest.held = false
			1:
				for j in 2:
					await press(KEY_F7)
					guest.action = true
					await create_timer(.45).timeout
			2:
				await hold_key(true)
				await until(func(): return d.dial > .39, 3.)
				guest.held = true
				await until(func(): return d.dial > .635, 2.)
				await hold_key(false)
				await until(func(): return d.done, 2.)
				guest.held = false
			3:
				await until(func(): return d.dial > .38 and d.dial < .59, 4.)
				guest.action = true
				await hold_key(true)
				await until(func(): return d.done, 3.5)
				await hold_key(false)
			4:
				for j in 3:
					await until(func(): return absf(d.dial - .5) < .065, 3.)
					guest.held = true
					await create_timer(.18).timeout
					await until(func(): return d.progress > .65 and d.progress < .87, 3.)
					await press(KEY_F7)
					guest.held = false
					await create_timer(.23).timeout
			5:
				guest.action = true
				await press(KEY_F7)
		verify(
			await until(func(): return h.reel.stage == "reply" and guest.line.done, 5.),
			"private handoff " + str(i)
		)
		if failures:
			return
		guest.room = "answered"
		await create_timer(.55).timeout
		if i == 0:
			await press(KEY_RIGHT)
			await press(KEY_SPACE)
			verify(h.reel.reconsider and host.state.cases == 0, "reconsider in private")
		if h.reel.choice != h.reel.YES[i]:
			await press(KEY_RIGHT)
		await press(KEY_SPACE)
		verify(await until(func(): return h.open_case == i + 1, 3.), "personal answer " + str(i))
		if failures:
			return
		verify(
			h.rings[i + 1].visible and (i == 5 or not h.rings[i + 2].visible),
			"waking cell " + str(i)
		)
		verify(host.state.cases == i, "no joint credit before peer " + str(i))
		visitor[5] = i + 1
		verify(await until(func(): return guest.state.cases == i + 1, 1.5), "joint case " + str(i))
		await create_timer(.2).timeout
	verify(host.state.purse == 19 and demo.personal == 6, "six paired calls paid once")
	var saved = ConfigFile.new()
	verify(
		saved.load("user://v4_calls.cfg") == OK and saved.get_value("calls", "completed") == 6,
		"six private calls on disk"
	)
	await place(h, Vector3(3., 10.3, -2.64), Vector3(3., 11.66, -5.5))
	await shot("six")
	var final_book = demo.book.get_script().new()
	final_book.load_profile()
	verify(
		final_book.earned == 16383 and final_book.outfit == [5, 4, 2, 0, 0],
		"all stamps and personal outfit on disk"
	)


func casting():
	var room = demo.atelier
	await press(KEY_F5)
	verify(paused and room.visible and room.doll, "casting room opens")
	if not room.visible:
		return
	for i in demo.book.FORMS.size():
		room.look[0] = i
		room.fit()
		await process_frame
		await process_frame
		await shot("look%02d" % i)
	room.look = [5, 4, 2, 0, 0]
	room.fit()
	await press(KEY_ENTER)
	verify(
		room.visible and demo.book.outfit.is_empty() and not demo.book.owns(5),
		"locked preview cannot equip"
	)
	await press(KEY_ESCAPE)
	verify(not paused and not room.visible, "cancel wardrobe")
	await press(KEY_F6)
	verify(demo.book.owns(5), "wave earns rabbit")
	await press(KEY_F5)
	for i in 5:
		await press(KEY_RIGHT)
	await press(KEY_UP)
	await press(KEY_UP)
	await press(KEY_RIGHT)
	await press(KEY_ENTER)
	var saved = demo.book.get_script().new()
	saved.load_profile()
	verify(
		not paused and saved.outfit == [5, 4, 2, 0, 0] and saved.gender == 1,
		"wear and reload rabbit"
	)
