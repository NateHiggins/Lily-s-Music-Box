extends "v4_walk.gd"
## Fresh V4 solo client. Skip the ride, stage the approach to the lobby, then
## walk to each phone, play its dream and submit the private reply through input.

func story_scope():
	return ["v4_solo_stories", "Solo campaign from staged lobby"]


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



func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.ready_for_input, 260.):
		quit(3)
		return
	await create_timer(.55).timeout
	await press(KEY_ENTER)
	verify(demo.negative.visible and demo.table.mode == 1, "first ride, offline")
	await press(KEY_ESCAPE)
	verify(not demo.negative.visible and demo.player.is_physics_processing(), "skip into city")
	demo._finish_roof(false)
	if not await until(func(): return demo.street_scene and demo.street_scene.phase == demo.street_scene.Phase.WALK, 36.):
		quit(4)
		return
	await cases()
	_save_checks()
	quit(failures)


func check_reward(_house,_case):
	pass

func cases():
	var road = demo.street_scene
	var h = road.house
	var p = demo.player
	if not h.active:
		h.enter()
		h.next_practice = 99999.
	await create_timer(.8).timeout
	var purse = demo.errands.pennies
	verify(demo.personal == 0, "new household")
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
	verify(h.route_case() == 0 and not h.near_lift, "arrival points to 2A")
	await walk_to(h, Vector2(-3., .25))
	aim(h, Vector3(-3, 5.35, -1.77))
	await create_timer(.27).timeout
	await shot("door2a")
	await walk_to(h, Vector2(-3., -3.15))
	verify(h.address == 0, "walked into Mina's room")
	for i in 6:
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
					and demo.personal == 0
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
				h.reel.reconsider and h.open_case == 0 and demo.errands.pennies == purse,
				"unhelpful reply stays open"
			)
			await mouse_button(MOUSE_BUTTON_WHEEL_UP)
		if h.reel.YES[i]:
			await mouse_button(MOUSE_BUTTON_WHEEL_DOWN)
		await mouse_button(MOUSE_BUTTON_LEFT)
		await create_timer(2.1).timeout
		verify(h.open_case == i + 1, "response " + str(i))
		verify(demo.personal == i+1 and demo.pending_reply < 0, "progress " + str(i))
		verify(demo.errands.pennies == purse + 3 * (i+1), "payment " + str(i))
		var data = ConfigFile.new()
		verify(data.load(demo.calls_path) == OK and data.get_value("calls","completed",-1) == i+1 and not data.has_section_key("calls","pending"), "saved " + str(i))
		check_reward(h,i)
		await shot("resolved" + str(i))
		if h.open_case != i + 1:
			return
	verify(h.open_case == 6 and demo.personal == 6, "all six cases")
