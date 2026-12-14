extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0


## Scripted V3 night_calls regression. Use the isolated QA player with
## ORISON_SHOWCASE_QA pointing to a writable evidence directory.
## Trace Vantry, the six calls and the edge of the ward.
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
	await create_timer(.65).timeout
	verify(demo.player.flashlight.visible and demo.player.flashlight.light_energy > .1, "roof beam")
	demo._finish_roof(false)
	var source = demo.street_scene
	for mark in [1.2, 1.54, 2.44, 3.11, 3.59, 3.93, 4.36, 4.82, 5.35]:
		var start = Time.get_ticks_msec()
		while (
			source.phase in [source.Phase.FALL, source.Phase.REBOUND]
			and Time.get_ticks_msec() - start < 6000
		):
			var at = (
				source.elapsed
				+ (source.FALL_SECONDS if source.phase == source.Phase.REBOUND else 0.)
			)
			if at >= mark:
				break
			await physics_frame
		print(
			"ASSIST ",
			mark,
			" ",
			source.escort.claw_screen,
			" ",
			source.escort.carrier.rig.arm_door_opening
		)
		await shot("fall" + str(roundi(mark * 100)))
	await create_timer(1.3).timeout
	var road = demo.street_scene
	var p = demo.player
	var bar = road.bar
	var h = road.house
	var bot = road.escort
	var carrier = demo.world.service_set_carrier
	var lamp = p.flashlight
	verify(
		bot.present and not bot.rescuing and carrier.rig.arm_door_opening < .025,
		"bot stowed and escorting"
	)
	verify(not p.text_input_owner, "no keyboard lock")
	verify(
		demo.world.period_traffic._live.all(func(car): return not car.has("showcase_cruise")),
		"traffic released"
	)
	for pt in [Vector3(-3., 1., 0.), Vector3(3., 1.35, 0.), Vector3(.2, 0., 3.)]:
		await place(bar, bar.to_local(h.gate + Vector3(.2, .14, 5.)), bar.to_local(h.gate + pt))
		await create_timer(.86).timeout
		var lens = carrier.device.teletype.torch_lens
		var origin = lens.to_global(lens.mesh.get_aabb().get_center())
		var point = carrier.motion.light_target
		var dot = -lamp.global_basis.z.dot(lamp.global_position.direction_to(point))
		print(
			"BEAM ",
			pt,
			" range ",
			lamp.spot_range,
			" position ",
			origin,
			" lamp ",
			lamp.global_position,
			" power ",
			lamp.light_energy,
			" sight ",
			dot,
			" target ",
			point
		)
		verify(
			(
				lamp.is_visible_in_tree()
				and lamp.light_energy > .1
				and dot > .995
				and origin.distance_to(lamp.global_position) < .07
			),
			"beam " + str(pt)
		)
		await shot("look" + str(int(pt.x)))
	verify(not bar.has_node("PavementWorks"), "no barricades")
	verify(
		h.threshold.get_node("TemporaryExteriorLimit").get_meta("radius_m") == 255., "fog backstop"
	)
	print("HOUSE gate ", h.gate, " mask ", p.collision_mask)
	for dir in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var terrain = []
		for r in range(20, 251, 10):
			var pt = h.gate + dir * r
			var hit = p.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(pt + Vector3.UP * 5., pt + Vector3.DOWN * 35., 1)
			)
			terrain.append("void" if hit.is_empty() else snappedf(hit.position.y, .1))
		print("GRADES ", dir, terrain)
	await place(
		bar, bar.to_local(h.gate) + Vector3(0, .15, 2.1), bar.to_local(h.gate) + Vector3.UP * 1.5
	)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await shot("entry")
	await mouse_button(MOUSE_BUTTON_LEFT)
	await create_timer(.66).timeout
	verify(h.active, "threshold")
	if not h.active:
		h.enter()
	verify(lamp.is_visible_in_tree(), "lamp follows indoors")
	await shot("lobby")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await place(h, Vector3(1.82, .05, -.24), Vector3(1.82, 1.7, 1.17))
	await key(KEY_E)
	await create_timer(.22).timeout
	var glove = demo.gloves
	print("TAP ", glove.gesture, " ", glove.tap_age, " ", glove.tap_actor)
	verify(
		is_instance_valid(glove.tap_actor) and glove.tap_actor.has_meta("visit_tap"),
		"porter blinks on contact"
	)

	print("SHADOW_MASK ", lamp.get("shadow_caster_mask"))
	var fov = p.camera.fov
	var drift = 0.
	var frames = 0
	if is_instance_valid(glove.tap_actor):
		for x in 2:
			p.camera.fov = fov - 7. * (x + 1)
			await RenderingServer.frame_post_draw
			if glove.tap_age > .23 and glove.tap_release <= 0.:
				var arm = glove.arms[1]
				var rig = arm.skeleton
				var tip = (
					rig.global_transform
					* rig.get_bone_global_pose(arm._fingers[1])
					* Vector3(0, .041, 0)
				)
				var screen = glove.camera.unproject_position(tip) / Vector2(glove.view.size)
				var expected = (
					p.camera.unproject_position(glove.tap_actor.global_position)
					/ p.camera.get_viewport().get_visible_rect().size
				)
				drift = maxf(drift, screen.distance_to(expected))
				frames += 1
	p.camera.fov = fov
	await shot("porter")
	print("DRIFT ", drift, " n ", frames)
	verify(frames > 0 and drift < .025, "moving target FOV drift")
	await create_timer(.59).timeout
	verify(glove.tap_age < 0., "glove releases")
	await place(h, Vector3(-1.53, .05, -.76), Vector3(-1.53, 1.54, -1.75))
	await key(KEY_E)
	await create_timer(.24).timeout
	print("TAP ", glove.gesture, " ", glove.tap_age, " ", glove.tap_actor)
	verify(glove.tap_age > 0. and not glove.tap_actor, "hall wall tap")
	await shot("tap")
	await create_timer(.45).timeout
	await walk_to(h, Vector2(4.13, .28))
	aim(h, Vector3(4.13, 1.61, 1.82))
	await create_timer(.3).timeout
	verify(h.near_lift and h.stops == 1, "lift default 2")
	await mouse_button(MOUSE_BUTTON_WHEEL_DOWN)
	verify(h.stops == 2, "mouse wheel selects 3")
	await mouse_button(MOUSE_BUTTON_WHEEL_UP)
	await shot("lift")
	await mouse_button(MOUSE_BUTTON_LEFT)
	await create_timer(2.5).timeout
	verify(absf(h.to_local(p.global_position).y - 3.4) < .15, "ride")
	await shot("floor2")
	verify("2A" in road.hint.text and not h.near_lift, "arrival points to 2A")
	await walk_to(h, Vector2(-3., .25))
	aim(h, Vector3(-3, 5.35, -1.77))
	await create_timer(.27).timeout
	await shot("door2a")
	await walk_to(h, Vector2(-3., -3.15))
	verify(h.address == 0, "walked into Mina's room")
	for i in 7:
		var x = h.FLATS[i][1]
		var y = h.FLATS[i][0] * 3.4
		if i > 0:
			var prior = h.FLATS[i - 1][1]
			await walk_to(h, Vector2(prior, .2))
			await walk_to(h, Vector2(4.13, .28))
			aim(h, Vector3(4.13, p.global_position.y - h.global_position.y + 1.6, 1.8))
			await create_timer(.26).timeout
			verify(h.near_lift and h.stops == h.FLATS[i][0], "correct lift preset " + str(i))
			await mouse_button(MOUSE_BUTTON_LEFT)
			await create_timer(2.95).timeout
			verify(absf(h.to_local(p.global_position).y - y) < .15, "ride to " + str(i))
			if absf(h.to_local(p.global_position).y - y) > .3:
				break
			await walk_to(h, Vector2(x, .25))
			await walk_to(h, Vector2(x, -3.15))
		aim(h, Vector3(x, y + 1.38, -6.))
		await create_timer(.32).timeout
		verify(h.address == i and p.is_on_floor(), "flat " + str(i))
		await shot("room" + str(i))
		if i == 6:
			await key(KEY_LEFT)
			await key(KEY_E)
			await create_timer(.41).timeout
			verify(h.reel.visible and h.reel.practice and h.reel.id == 4, "4B rehearsal")
			await key(KEY_ESCAPE)
			await create_timer(.26).timeout
			verify(p.is_physics_processing() and h.open_case == 6, "cancel practice")
			break
		if i == 0:
			await mouse_button(MOUSE_BUTTON_LEFT)
			await create_timer(.37).timeout
			await mouse_button(MOUSE_BUTTON_RIGHT)
			await create_timer(.25).timeout
			verify(
				(
					not h.reel.visible
					and p.is_physics_processing()
					and h.open_case == 0
					and road.hint.visible
				),
				"wake without cost"
			)
		await mouse_button(MOUSE_BUTTON_LEFT)
		await create_timer(.44).timeout
		if not h.reel.visible:
			verify(false, "missing reel " + str(i))
			break
		await shot("listen" + str(i))
		await mouse_button(MOUSE_BUTTON_LEFT)
		await create_timer(.45).timeout
		await shot("dream" + str(i))
		var started = Time.get_ticks_msec()
		while h.reel.stage == "play" and Time.get_ticks_msec() - started < 8500:
			var g = h.reel
			if i == 0 and g.time > .32 + g.score * .84:
				await mouse_button(MOUSE_BUTTON_LEFT)
			elif i == 1 and g.jump <= 0 and g.time > [1.24, 3.12, 8.][g.score]:
				await mouse_button(MOUSE_BUTTON_LEFT)
			elif i == 2:
				if (g.dial < .5) != g.held:
					var e = InputEventMouseButton.new()
					e.button_index = MOUSE_BUTTON_LEFT
					e.pressed = not g.held
					Input.parse_input_event(e)
			elif i == 3 and g.dial > .4:
				await mouse_button(MOUSE_BUTTON_LEFT)
			elif i == 4:
				var target = [0, 2, 1][mini(2, int(g.time / 1.42))]
				if target != g.tray:
					await mouse_button(
						MOUSE_BUTTON_WHEEL_DOWN if target > g.tray else MOUSE_BUTTON_WHEEL_UP
					)
			elif i == 5:
				await mouse_button(
					MOUSE_BUTTON_WHEEL_UP if g.score in [0, 3] else MOUSE_BUTTON_WHEEL_DOWN
				)
			await process_frame
		verify(h.reel.stage == "reply", "dream " + str(i))
		await create_timer(.4).timeout
		if i == 0:
			await mouse_button(MOUSE_BUTTON_WHEEL_DOWN)
			await mouse_button(MOUSE_BUTTON_LEFT)
			await create_timer(.38).timeout
			await shot("retry")
			verify(
				h.reel.reconsider and h.open_case == 0 and demo.errands.pennies == 3,
				"unhelpful reply stays open"
			)
			await mouse_button(MOUSE_BUTTON_WHEEL_UP)
		if h.reel.YES[i]:
			await mouse_button(MOUSE_BUTTON_WHEEL_DOWN)
		await mouse_button(MOUSE_BUTTON_LEFT)
		await create_timer(2.1).timeout
		verify(h.open_case == i + 1, "response " + str(i))
		if i == 0:
			await shot("reward")
			verify(
				(
					h.stops == 3
					and "4A" in road.hint.text
					and "+3" in road.hint.text
					and demo.errands.pennies == 6
				),
				"paid and next lift preset"
			)
	await place(h, Vector3(-5.1, .05, .84), Vector3(-5.1, 2.6, 5.2))
	await shot("stair")
	for mark in [Vector2(-5.1, 5.83), Vector2(-3.42, 5.83), Vector2(-3.42, .6)]:
		var stop_at = Time.get_ticks_msec() + 6200
		while Time.get_ticks_msec() < stop_at:
			var at = h.to_local(p.global_position)
			var diff = mark - Vector2(at.x, at.z)
			if diff.length() < .2:
				break
			p.global_rotation.y = atan2(-diff.x, -diff.y)
			Input.action_press("move_forward")
			await physics_frame
		Input.action_release("move_forward")
		await create_timer(.24).timeout
		var actual = h.to_local(p.global_position)
		print("DOGLEG ", mark, " reached ", actual)
		verify(mark.distance_to(Vector2(actual.x, actual.z)) < .55, "stair " + str(mark))
		if mark.distance_to(Vector2(actual.x, actual.z)) > .55:
			break
	verify(absf(h.to_local(p.global_position).y - h.H) < .18, "walked upstairs")
	await shot("top")
	await place(h, Vector3(-.28, .06, .55), Vector3(-.28, 1.5, 1.5))
	await key(KEY_E)
	await create_timer(.55).timeout
	verify(not h.active and p.is_physics_processing(), "return")
	await shot("outside")
	verify(demo.errands.pennies == 21, "six one-time payments")
	for x in [-46, 55, -123, 166, 211]:
		var pt = h.gate + Vector3(x, 0, 10.)
		var hit = p.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(pt + Vector3.UP * 1.7, pt + Vector3.DOWN * 18, 1)
		)
		if hit.is_empty():
			verify(false, "missing road " + str(x))
			continue
		await place(
			bar,
			bar.to_local(hit.position) + Vector3.UP * .06,
			bar.to_local(hit.position) + Vector3(14, 1.52, 7)
		)
		await create_timer(2.25).timeout
		print(
			"CITY ",
			x,
			" player ",
			p.global_position,
			" hatches ",
			h.exterior.hatches,
			" fronts ",
			h.exterior.windows
		)
		await shot("ward" + str(x))
		verify(absf(p.global_position.x - x) < 3 and p.is_on_floor(), "walkable " + str(x))
	p.global_position = h.gate + Vector3(251, .2, 2.)
	await create_timer(1.).timeout
	verify(h.active and h.address == 6, "fog delivers home")
	_save_checks()
	quit(failures)


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v2",
				"production_runtime": true,
				"suite": "night_calls",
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


func walk_to(h, mark):
	var deadline = Time.get_ticks_msec() + 6000
	var p = demo.player
	while Time.get_ticks_msec() < deadline:
		var at = h.to_local(p.global_position)
		var diff = mark - Vector2(at.x, at.z)
		if diff.length() < .17:
			break
		p.global_rotation.y = atan2(-diff.x, -diff.y)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	await create_timer(.25).timeout
	var pos = h.to_local(p.global_position)
	verify(mark.distance_to(Vector2(pos.x, pos.z)) < .5, "walked to " + str(mark))
