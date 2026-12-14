extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0


## Scripted V3 quarter_cast regression. Use the isolated QA player with
## ORISON_SHOWCASE_QA pointing to a writable evidence directory.
## --company includes all 45. --compare records matched views. Run twice with
## one NEW isolated user data folder to check recognition and one-time payouts.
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
	await create_timer(.65).timeout
	verify(demo.player.flashlight.visible and demo.player.flashlight.light_energy > .1, "roof beam")
	var q = demo.orchestra.neighbours
	var sound = q.sound
	var recorder = AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, recorder)
	var repeat = demo.errands.memory.greetings.has("Kip Washer")
	if repeat:
		verify(demo.errands.memory.greetings.size() == 45, "remember all")
		verify(demo.errands.memory.helped.has("Kip Washer") and demo.errands.pennies == 4 and demo.errands.owned.has(3), "purse and favour")
	var p = demo.player

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var route = [0, 3, 6, 4, 7, 8, 12, 18, 9, 10, 11, 1, 2, 13, 5, 14, 15, 16, 17, 19, 20]
	if "--company" in OS.get_cmdline_user_args():
		route = (
			[
				0,
				21,
				22,
				23,
				3,
				24,
				25,
				26,
				27,
				6,
				4,
				7,
				8,
				12,
				18,
				9,
				10,
				11,
				1,
				2,
				13,
				40,
				41,
				42,
				43,
				44,
				5,
				14,
				15,
				16,
				17,
				19,
				20
			]
			+ range(28, 40)
		)
	if repeat:
		route = [0, 21]
	if "--framing" in OS.get_cmdline_user_args():
		route = [0, 3, 6]
	for i in route:
		if i == 3:
			demo._finish_roof(false)
			await create_timer(7.).timeout
			verify(q.actors.size() == 45, "all 45")
		if i == 1:
			demo._start_bar(false)
			await create_timer(.8).timeout
		if i == 5:
			demo.bar_scene.post.visit_arcade(true)
			await create_timer(.8).timeout
		if i == 25:
			# Meet the walker during the planted pause. Never extend reach to force a pass.
			if int(demo.preview_clock.local_datetime().hour) >= 17:
				await until(func(): return absf(fposmod(q.route_time, 34.) - 15.) < 1., 45.)
		var a = q.actors[i]
		var n = a.node
		var base = n.get_parent()
		p.set_physics_process(false)
		var dir = Vector3(sin(a.yaw), 0, cos(a.yaw))
		var gap = 1.55
		if i == 6:
			dir = Vector3(4.48, 0., 2.31)
			gap = 1.
		if i in [10, 11, 9]:
			dir = Vector3(.6 if i == 9 else -.6, 0, .8)
		if i == 11:
			dir = Vector3(-.76, 0, .65)
		# Stand inside the display cases' rooms and clear of the bar staircase.
		if i == 22:
			# The west aisle runs between the tank supports and parapet.
			dir = Vector3(-.215, 0, .977)
			gap = 1.28
		if i in [34, 38, 39]:
			dir = Vector3.RIGHT
			gap = 1.23
		if i in [35, 36, 37]:
			dir = Vector3.BACK
			gap = 1.19
		if i == 37:
			# Approach the large plate along the counter aisle, beside the stool.
			dir = Vector3(-.48, 0, .877)
		if i in [40, 43, 44]:
			dir = Vector3.RIGHT
			gap = 1.08
		if i in [41, 42]:
			dir = Vector3.BACK
			gap = 1.19
		stage(base, n.position + dir * gap, n.position + Vector3.UP * (3.5 if i == 6 else .94))
		await create_timer(.68).timeout
		aim(base, base.to_local(a.mark.global_position))
		if "--compare" in OS.get_cmdline_user_args() and i in [0, 3, 9, 1, 5, 12, 15, 16, 19, 20]:
			for mode in [false, true]:
				for resident in q.actors.values():
					resident.draw.visible = mode
				await create_timer(1.35).timeout
				await shot(("after" if mode else "before") + str(i))
		var count = 0
		var clear = 0
		for resident in q.actors.values():
			if (
				resident.node.is_visible_in_tree()
				and p.camera.is_position_in_frustum(resident.mark.global_position)
			):
				count += 1
				var check = PhysicsRayQueryParameters3D.create(
					p.camera.global_position, resident.mark.global_position, 1, [p.get_rid()]
				)
				if p.get_world_3d().direct_space_state.intersect_ray(check).is_empty():
					clear += 1
		print("ONSCREEN ", i, " ", count, " clear ", clear)

		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		aim(base, base.to_local(a.mark.global_position))
		print(
			"AIM ",
			i,
			" ",
			demo.errands.area(),
			" ",
			demo.gloves._action(),
			" ",
			p.camera.global_position.distance_to(a.mark.global_position),
			" ",
			base.to_local(p.global_position)
		)
		recorder.set_recording_active(true)
		await key(KEY_E)
		await create_timer(.56).timeout
		var tapped = a.time >= 0.
		verify(tapped, "glove " + str(i))
		print("GLOVE ", i, " ", tapped)

		verify(a.time >= 0. and n.is_visible_in_tree(), "response " + str(i))
		verify(sound.index == i and sound.voice.playing and sound.effect.stream != null, "voice " + str(i))
		verify(sound.strip.offset.y < -50, "caption clearance " + str(i))
		verify(sound.strip.visible and sound.strip.shown_text() == sound.rows[i].lines[sound.take], "subtitle " + str(i))
		if i == 6:
			await shot("close6")
			stage(base, n.position + Vector3.BACK * 11., n.position + Vector3.UP * 3.5)
			await create_timer(.24).timeout
			verify(sound.index == 6 and sound.voice.playing, "Nell wide")

		await shot("actor" + str(i))
		await create_timer(2.9 if i in [0, 1, 3, 6, 9, 25, 31, 40] else .29).timeout
		recorder.set_recording_active(false)
		var mixed = recorder.get_recording()
		if mixed:
			mixed.save_to_wav(OS.get_environment("ORISON_SHOWCASE_QA") + "/mix" + str(i) + ".wav")
		if i == 0:
			verify(sound.duck.is_empty(), "mix restored")
			demo.errands.owned[3] = true
			demo.errands.selected = 3
			aim(base, base.to_local(a.mark.global_position))
			await key(KEY_E)
			await create_timer(.62).timeout
			verify(sound.index == 0 and sound.take == 2 and sound.voice.playing, "show paper")
			verify(demo.errands.pennies == 4, "reward once")
			await shot("favour")
			demo.errands.selected = -1
			await create_timer(2.).timeout
	if not repeat:
		demo.errands.client = "Peter Wren"
		demo.errands.address = 0
		demo.errands.order = 11
		demo.errands.fetched = true
		demo.errands.memory.checkpoint(demo.errands)
	else:
		verify(demo.errands.client == "Peter Wren" and demo.errands.has_good(11), "parcel restored")
	for cycle in [0., 34.]:
		for j in range(341):
			var point = q.delivery(cycle + j * .1)
			if Vector2(point.x, 8.).length() > 247.001:
				verify(false, "line")
		verify(abs(Vector2(q.delivery(cycle + 16.).x, 8.).length() - 247.) < .001, "turn")
	_save_checks()
	quit(1 if failures else 0)


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v2",
				"production_runtime": true,
				"suite": "quarter_cast",
				"scope": "Isolated V3 packaged player",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()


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
