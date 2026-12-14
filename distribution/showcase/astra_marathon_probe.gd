extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0


## Scripted V3 astra_marathon regression. Use the isolated QA player with
## ORISON_SHOWCASE_QA pointing to a writable evidence directory.
## Stage at the poster and run each performance at native speed through credits.
func _initialize() -> void:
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


func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await process_frame


func mouse_button(btn):
	var event = InputEventMouseButton.new()
	event.button_index = btn
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame


func pad(btn):
	var event = InputEventJoypadButton.new()
	event.button_index = btn
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame


func run() -> void:
	create_timer(2200.).timeout.connect(
		func():
			verify(false, "timeout")
			_save_checks()
			quit(3)
	)
	if not current_scene:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
	demo = current_scene
	if demo.get_script() == null:
		quit(3)
		return
	if not await until(func() -> bool: return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	print("PLAYBILL READY ms ", Time.get_ticks_msec())
	await pennies(4)
	demo._finish_roof(true)
	await create_timer(1.).timeout
	var arcade = demo.bar_scene.post.encore
	verify(is_instance_valid(arcade) and arcade._street_open(), "roof shortcut links street")
	if not is_instance_valid(arcade):
		_save_checks()
		quit(1)
		return
	await key(KEY_Q)
	await create_timer(1.).timeout
	verify(
		demo.parked_bar != null and demo.street_scene.phase == demo.street_scene.Phase.WALK,
		"shortcut to street"
	)
	if not demo.parked_bar:
		_save_checks()
		quit(1)
		return
	var street = demo.street_scene
	var p = demo.player
	var poster = street.poster
	var bar = demo.parked_bar
	var cal = load("res://showcase/programme.gd")
	var d = bar.director
	await pennies(0)
	await test_errands(street)
	var slots = OS.get_environment("ASTRA_SLOTS").split(",", false)
	if slots.is_empty():
		for i in 12:
			slots.append(str(i))
	for number in slots:
		var slot = int(number)
		var id = cal.ORDER[slot]
		var prefix = "%02d-" % (slot + 1)
		print("ASTRA BEGIN ", id)
		await place(
			street.bar, Vector3(1.32, .06, 25.55), street.bar.to_local(poster.global_position)
		)
		verify(street._reading_bill(), id + " poster reached")
		await key(KEY_E)
		for step in 12:
			if bar.show_id == id:
				break
			await key(KEY_RIGHT)
		await create_timer(1.85).timeout
		verify(
			(
				bar.show_id == id
				and demo.booked_show == id
				and bar.trim.month == slot
				and poster.get_meta("performance") == id
				and demo.preview_clock.position_minutes == demo.concert_minute(id)
			),
			id + " booked"
		)
		verify(
			bar.act == bar.Act.BEFORE_SHOW and not bar.post.stacy_bar.at_counter,
			id + " stage ready"
		)
		await shot(prefix + "poster")
		p.camera.rotation = Vector3.ZERO
		for waypoint in [
			Vector2(5.14, 25.45), Vector2(5.14, 28.08), Vector2(5.14, 30.7), Vector2(5.14, 33.8)
		]:
			verify(await walk_mark(street, waypoint), "stairs " + str(waypoint))
		p.global_rotation.y = street.bar.global_rotation.y + PI * .5
		Input.action_press("move_forward")
		var entered = await until(func(): return demo.bar_scene != null, 5.)
		Input.action_release("move_forward")
		verify(entered and demo.bar_scene == bar and bar.show_id == id, id + " entered")
		if not entered or not await until(func(): return bar.post.can_start_song(), 18.):
			verify(false, id + " no cue")
			break
		if number == slots[0]:
			await create_timer(.58).timeout
			await pennies(3)
			var jobs = demo.errands
			var roundtrip = p.global_transform
			var view = p.camera.transform
			if is_instance_valid(jobs.mina):
				var person = bar.room.to_local(jobs.mina.global_position)
				await place(bar.room, person + Vector3(.0, .05, -1.59), person + Vector3.UP * 1.35)
				aim(bar.room, bar.room.to_local(jobs.mina.global_position) + Vector3.UP * 1.33)
				await process_frame
				await key(KEY_G)
				verify(jobs.client == "Mina Vale", "Mina offers a bar errand")
				await shot("mina")
				p.global_transform = roundtrip
				p.camera.transform = view
				p.reset_physics_interpolation()
			else:
				verify(false, "Mina present")
		await key(KEY_F)
		await create_timer(1.5).timeout
		await shot(prefix + "walk")
		if not await until(func(): return bar.act == bar.Act.LIVE, 85.):
			verify(false, id + " no live")
			break
		var seen = []
		var limit = Time.get_ticks_msec() + int((d.duration + 65) * 1000)
		while bar.act == bar.Act.LIVE and Time.get_ticks_msec() < limit:
			await process_frame
			if d.mark < 0 or d.mark in seen:
				continue
			var k = d.mark
			var label = d.cuts[k][1]
			seen.append(k)
			var length = (d.cuts[k + 1][0] if k + 1 < d.cuts.size() else d.duration) - d.cuts[k][0]
			await create_timer(clampf(length * .42, .08, 1.65)).timeout
			verify(
				(
					d.mark == k
					and (p.camera.current if label == "floor" else d.current)
					and d.get_cull_mask_value(19) == (d.is_outside(k) and d.outdoor_precipitation)
				),
				id + " %02d " % k + str(label)
			)
			await shot(prefix + "%02d-" % k + str(label))
		verify(
			seen.size() == d.cuts.size() and bar.whole_song_heard and bar.act == bar.Act.CREDITS,
			id + " finished bow"
		)
		verify(
			(
				demo.borrowed_sky.is_empty()
				and demo.preview_clock.position_minutes == demo.concert_minute(id)
			),
			id + " sky restored"
		)
		await create_timer(.72).timeout
		verify(
			bar.credit_song.text.contains(bar.selection()) and bar.card.is_visible_in_tree(),
			id + " credits"
		)
		await shot(prefix + "credits")
		_save_checks()
		if bar.act != bar.Act.CREDITS or number == slots[-1]:
			break
		bar.explore_button.pressed.emit()
		await create_timer(1.1).timeout
		verify(bar.act == bar.Act.EXPLORE and bar.post.stacy_bar.at_counter, id + " aftershow")
		# Leave via the normal street transition, then stage at the next poster.
		demo.return_to_street(true)
		await create_timer(.65).timeout
	_save_checks()
	quit(failures)


func pennies(zone):
	var purse = demo.errands
	var c = purse.change
	var start = demo.player.global_transform
	var view = demo.player.camera.transform
	var balance = purse.pennies
	var base = c.anchor(zone)
	await create_timer(.35).timeout
	verify(
		c.area == zone and c.drops.keys().any(func(k): return int(k / 10) == zone),
		"first find " + str(zone)
	)
	# Stage every candidate in turn so we can verify sightlines independent of RNG.
	for k in c.drops.keys():
		if int(k / 10) == zone:
			c.drops[k].queue_free()
			c.drops.erase(k)
	for index in 4:
		var id = 10 * zone + index
		var local = base.to_local(c.site_position(zone, index))
		var coin = c.prototype.duplicate()
		c.add_child(coin)
		coin.global_position = base.to_global(local)
		coin.show()
		c.drops[id] = coin
		c.due = c.clock + 50.
		for offset in [
			Vector3(0, .05, 1.09),
			Vector3(0, .05, -1.1),
			Vector3(1.08, .05, 0),
			Vector3(-1.08, .05, 0)
		]:
			if zone == 4 and local.z + offset.z < -10.39:
				continue
			if zone == 1 and (local.z + offset.z > -.5 or absf(local.x + offset.x) > 1.13):
				continue
			if zone == 4:
				# Seat the capsule clear of the pitched deck before gravity settles it.
				offset.y = .39
			await place(base, local + offset, local)
			if c.target == id:
				break
		print(
			"PENNY ", id, " site ", local, " target ", c.target, " at ", base.to_local(demo.player.global_position)
		)
		verify(c.target == id, "sight " + str(id))
		await shot("coin" + str(id))
		if c.target == id:
			var before = purse.pennies
			if index == 1:
				await pad(JOY_BUTTON_DPAD_DOWN)
			else:
				await key(KEY_G)
			if index == 0:
				await create_timer(.29).timeout
				await shot("pocket" + str(zone))
			await create_timer(.76).timeout
			verify(purse.pennies == before + 1 and not c.drops.has(id), "pocket " + str(id))
		else:
			c.drops.erase(id)
			coin.queue_free()
	# Force the next tick to exercise cooldown and the simultaneous cap.
	for count in 3:
		c.due = c.clock
		await process_frame
		await process_frame
	var sites = c.drops.keys().filter(func(k): return int(k / 10) == zone)
	verify(
		sites.size() == 2 and not c.previous.get(zone, -1) in sites,
		"rotated and capped " + str(zone)
	)
	demo.player.global_transform = start
	demo.player.camera.transform = view
	demo.player.velocity = Vector3.ZERO
	demo.player.reset_physics_interpolation()
	purse.pennies = balance
	purse.remaining = 0.
	await create_timer(.34).timeout
	_save_checks()


func meet_peter(j, street):
	var at = street.bar.to_local(j.passers[0].global_position) + Vector3.UP * 1.29
	await place(street.bar, Vector3(at.x, .04, at.z + 1.96), at)
	aim(street.bar, street.bar.to_local(j.passers[0].global_position) + Vector3.UP * 1.29)
	await process_frame
	await key(KEY_G)


func test_errands(street):
	var j = demo.errands
	var hall = j.hall
	verify(j.passers.size() == 2, "two promenade walkers")
	if j.passers.size() < 2:
		return
	await meet_peter(j, street)
	verify(j.order == 11 and j.client == "Peter Wren", "first milk order")
	await shot("peter")
	var shop = street.grocery
	await place(shop, Vector3(.2, .05, -3.55), shop.till.position)
	await pennies(1)
	await place(shop, Vector3(.04, .06, -5.92), Vector3(-.34, 1.44, -9.34))
	await shot("pantry")
	verify(
		shop.rear.find_children("Fused", "MeshInstance3D", true, false).size() > 10,
		"grocery rear batches"
	)
	await place(shop, Vector3(.32, .07, -2.25), shop.till.position)
	await key(KEY_G)
	verify(j.fetched and j.pennies == 3, "collect milk paid on account")
	await shot("counter")
	# Measure the release before the counter's continuous focus resumes.
	var released = {}
	var cam = demo.player.camera
	j.bag.visibility_changed.connect(
		func():
			if not j.bag.visible:
				released["restored"] = (
					is_equal_approx(cam.fov, j.bag.lens)
					and cam.global_transform.is_equal_approx(j.bag.home)
				)
				print("BAG RELEASE ", cam.fov, " saved ", j.bag.lens)
	)
	await key(KEY_I)
	await create_timer(.34).timeout
	await shot("carry")
	await create_timer(.46).timeout
	await shot("drop")
	await create_timer(.86).timeout
	verify(j.bag.visible and j.bag.focus == 11 and paused, "paused on selected milk")
	await shot("case")
	await key(KEY_ENTER)
	await create_timer(.46).timeout
	await shot("grip")
	await create_timer(.40).timeout
	await shot("lift")
	await create_timer(1.88).timeout
	verify(
		not paused and j.selected == 11 and released.get("restored", false),
		"milk in hand and lens restored"
	)
	if paused:
		await key(KEY_ESCAPE)
		await create_timer(2.).timeout
	await meet_peter(j, street)
	verify(j.client == "" and j.pennies == 6 and not j.has_good(11), "delivered once for 3 pennies")
	await shot("paid")
	await place(shop, Vector3(.32, .07, -2.25), shop.till.position)
	await key(KEY_G)
	verify(j.owned.has(11) and j.pennies == 5, "buy keepsake")
	await key(KEY_G)
	verify(j.pennies == 5, "no double purchase")
	var at = shop.to_local(j.passers[1].global_position)
	await place(shop, Vector3(.19, .05, at.z + (-1.6 if at.z > -3.3 else 1.54)), at + Vector3.UP * 1.29)
	verify(j.nearby == "Evelyn Marsh", "bodega neighbour")
	await shot("evelyn")
	await place(
		street.bar,
		street.gateway + Vector3.UP * .05,
		street.gateway + Vector3.UP * 1.4 + Vector3.BACK
	)
	street._enter()
	await create_timer(1.).timeout
	verify(demo.bar_scene and demo.bar_scene.post.encore == hall, "arcade entered")
	if not demo.bar_scene or demo.bar_scene.post.encore != hall:
		return
	await pennies(2)
	var first = hall.to_local(j.passers[0].global_position)
	await place(hall, Vector3(14., .04, first.z + 1.7), first + Vector3.UP * 1.27)
	aim(hall, hall.to_local(j.passers[0].global_position) + Vector3.UP * 1.27)
	await create_timer(.12).timeout
	await shot("arcadewalk")
	verify(j.nearby != "", "arcade neighbour")
	var mark = hall.MARKS[0]
	await place(hall, Vector3(14., .04, mark.z), mark + Vector3.UP * 1.31)
	var use = InputEventKey.new()
	use.physical_keycode = KEY_F8
	InputMap.action_add_event("interact", use)
	await key(KEY_F8)
	InputMap.action_erase_event("interact", use)
	verify(hall.counter.mode == 0 and j.pennies == 4, "one penny to play")
	if hall.counter.mode >= 0:
		await pad(JOY_BUTTON_B)
		await pad(JOY_BUTTON_B)
		verify(
			hall.counter.mode < 0 and demo.bar_scene and demo.bar_scene.post.encore == hall,
			"double back stays in arcade"
		)
	# Seed a separate shopping allowance after verifying earned money.
	j.pennies = 11
	var shops = hall.shops
	for i in 11:
		var focus = shops.marks[i].origin + Vector3.UP * .26
		var center = hall.to_local(shops.doors[i].to_global(Vector3.RIGHT))
		var seat = focus + (center - focus).normalized() * 1.33
		seat.y = .055
		await place(hall, seat, focus)
		await key(KEY_G)
		verify(j.owned.has(i) and j.pennies == 10 - i, "shop " + str(i))
		await shot("shop" + str(i))
	await place(hall, Vector3(14., .04, mark.z), mark + Vector3.UP * 1.31)
	await key(KEY_E)
	verify(hall.counter.mode < 0 and j.pennies == 0, "no overdraft")
	if hall.counter.mode >= 0:
		hall.counter.close()
	await pad(JOY_BUTTON_RIGHT_STICK)
	await create_timer(1.66).timeout
	await shot("collection")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	await create_timer(.46).timeout
	await shot("keygrab")
	await create_timer(2.4).timeout
	verify(not paused and j.selected == 2, "pad takes key")
	if paused:
		await key(KEY_ESCAPE)
		await create_timer(2.).timeout
	await shot("keepsake")
	hall.leave(true)
	await create_timer(.7).timeout
	_save_checks()


func walk_mark(street, mark: Vector2, tolerance := .32) -> bool:
	var stop_at := Time.get_ticks_msec() + 12000
	var body = street.player
	var where := Vector3.ZERO
	while Time.get_ticks_msec() < stop_at and is_instance_valid(street):
		where = street.bar.to_local(body.global_position)
		var flat := Vector2(where.x, where.z)
		if mark.distance_to(flat) < tolerance:
			Input.action_release("move_forward")
			print("SHOWCASE WALK reached ", mark, " actual ", where)
			return true
		var direction: Vector3 = (
			street.bar.global_basis * Vector3(mark.x - flat.x, 0, mark.y - flat.y)
		)
		body.global_rotation.y = atan2(-direction.x, -direction.z)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	var hits := []
	for i in body.get_slide_collision_count():
		var contact: KinematicCollision3D = body.get_slide_collision(i)
		hits.append(str(contact.get_collider().get_path()))
	print(
		"SHOWCASE WALK end local ",
		where,
		" toward ",
		mark,
		" enabled=",
		body.is_physics_processing(),
		" paused=",
		paused,
		" velocity=",
		body.velocity,
		" hits=",
		hits,
		" hint=",
		street.hint.text
	)
	return not is_instance_valid(street)


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v2",
				"production_runtime": true,
				"suite": "astra_marathon",
				"scope": "Isolated V3 packaged player",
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
