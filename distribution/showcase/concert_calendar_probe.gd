extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0


## Scripted V3 concert_calendar regression. Use the isolated QA player with
## ORISON_SHOWCASE_QA pointing to a writable evidence directory.
## Stage at the poster, preview the exterior cues, then walk to the live April set.
func _initialize() -> void:
	run.call_deferred()


func verify(ok: bool, label: String) -> void:
	checks.append({"claim": label, "passed": ok})
	print("SHOWCASE CHECK ", label, " ", ok)
	if not ok:
		failures += 1


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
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
	print("PLAYBILL READY")
	demo._finish_roof(false)
	await create_timer(5.8).timeout
	var street = demo.street_scene
	var p = demo.player
	var poster = street.poster
	var bar = demo.parked_bar
	var cal = load("res://showcase/programme.gd")
	var d = bar.director
	var base = cal.ORDER.find(bar.show_id)
	await place(street.bar, Vector3(1.32, .06, 25.55), street.bar.to_local(poster.global_position))
	await shot("first")
	verify(street._reading_bill(), "paper in reach")
	await key(KEY_E)
	verify(demo.booked_show == bar.show_id, "first activation")
	await pad(JOY_BUTTON_DPAD_LEFT)
	verify(bar.show_id == cal.ORDER[posmod(base - 1, 12)], "previous month")
	await mouse_button(MOUSE_BUTTON_WHEEL_DOWN)
	verify(bar.show_id == cal.ORDER[base], "wheel next")
	var seen = {}
	for i in 12:
		if i % 3 == 0:
			await key(KEY_E)
		elif i % 3 == 1:
			await mouse_button(MOUSE_BUTTON_LEFT)
		else:
			await pad(JOY_BUTTON_DPAD_RIGHT)
		var id = cal.ORDER[(base + i + 1) % 12]
		var slot = cal.ORDER.find(id)
		await create_timer(1.85).timeout
		var when = demo.preview_clock.local_datetime()
		var stamp = (
			"%04d-%02d-%02d %02d:%02d" % [when.year, when.month, when.day, when.hour, when.minute]
		)
		var night = cal.NIGHTS[id]
		print(
			"NIGHT ",
			id,
			" ",
			stamp,
			" rain ",
			demo.manager.current.get("precipitation_intensity"),
			" snow ",
			demo.manager.current.get("snowfall_cm"),
			" lightning ",
			demo.manager.current.get("thunderstorm")
		)
		verify(stamp == night[0] + " " + night[1] and demo.bill_elapsed < 0., id + " date")
		verify(
			(
				poster.get_meta("performance") == id
				and poster.texture == poster.get_parent().prints[id]
				and bar.show_id == id
				and bar.selection().to_upper() == poster.get_parent().get_node("Tonight").text
			),
			id + " bill"
		)
		await shot("poster" + str(slot))
		verify(
			(
				bar.trim.month == slot
				and bar.trim.pins.size() == 11
				and bar.trim.pins[0][1].mesh == bar.trim.pins[8][1].mesh
			),
			id + " paired dressing"
		)
		var swing = bar.trim.pins[1][0].rotation.z
		var row = cal.arrangement(id)
		d.cuts = (
			d.EDIT
			if slot == 11
			else (load("res://showcase/cloudburst.gd").CUTS if slot == 3 else row.cuts)
		)
		d.duration = 185. if slot == 11 else (31. if slot == 3 else row.duration)
		d.score_exteriors(id)
		d.begin(null)
		demo.gloves.set_process(false)
		demo.gloves.hide()
		d.make_current()
		street.hud.hide()
		d._frame(bar.room, Vector3(-1.53, -1., 33.4), Vector3(-1.53, -.88, 37.3), 43.)
		await create_timer(.29).timeout
		await shot("stage" + str(slot))
		verify(bar.trim.pins[1][0].rotation.z != swing, id + " responsive movement")
		for idx in d.exterior_frames:
			var end = d.cuts[idx + 1][0]
			d.sample((d.cuts[idx][0] + end) * .5)
			await create_timer(.22).timeout
			verify(
				(
					d.current
					and d.get_cull_mask_value(19) == d.outdoor_precipitation
					and not d.walking
				),
				id + " exterior " + str(idx)
			)
			await shot("scene" + str(slot) + "-" + str(idx))
		d.finish()
		demo.gloves.set_process(true)
		demo.gloves.show()
		street.hud.show()
		await process_frame
		seen[id] = true
	d.cuts = d.EDIT
	verify(seen.size() == 12 and p.camera.current, "complete loop")
	await place(street.bar, Vector3(3.2, .06, 25.55), Vector3(4.875, 1.6, 28.3))
	await key(KEY_E)
	verify(bar.show_id == cal.ORDER[base] and not street._reading_bill(), "off poster stays put")
	await place(street.bar, Vector3(1.32, .06, 25.55), street.bar.to_local(poster.global_position))
	verify(street._reading_bill(), "back at poster")
	for i in 12:
		if bar.show_id == "waiting_for_the_cloudburst":
			break
		await key(KEY_RIGHT)
	await create_timer(1.75).timeout
	await shot("booking")
	p.camera.rotation = Vector3.ZERO
	for waypoint in [
		Vector2(5.14, 25.45), Vector2(5.14, 28.08), Vector2(5.14, 30.7), Vector2(5.14, 33.8)
	]:
		verify(await walk_mark(street, waypoint), "stairs " + str(waypoint))
	p.global_rotation.y = street.bar.global_rotation.y + PI * .5
	Input.action_press("move_forward")
	var entered = await until(func(): return demo.bar_scene != null, 5.)
	Input.action_release("move_forward")
	verify(
		entered and demo.bar_scene == bar and bar.show_id == "waiting_for_the_cloudburst",
		"booked act enters"
	)
	if entered and await until(func(): return bar.post.can_start_song(), 12.):
		await shot("inside")
		await key(KEY_F)
		verify(await until(func(): return bar.act == bar.Act.LIVE, 85.), "live")
		var seen_live = []
		var limit = Time.get_ticks_msec() + 75000
		while bar.act == bar.Act.LIVE and Time.get_ticks_msec() < limit:
			await process_frame
			if d.mark < 0 or d.mark in seen_live:
				continue
			seen_live.append(d.mark)
			await create_timer(.39).timeout
			await shot("live" + str(d.mark))
		verify(seen_live.size() == d.cuts.size() and bar.whole_song_heard, "entire April edit")
		verify(
			(
				demo.borrowed_sky.is_empty()
				and demo.preview_clock.position_minutes == demo.concert_minute(bar.show_id)
			),
			"calendar retained after set"
		)
	else:
		verify(false, "could not start performance")
	_save_checks()
	quit(failures)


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
				"suite": "concert_calendar",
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
