extends "v4_walk.gd"
## One real credit, three complete hotseat cards. Stage at the case, then
## use game inputs throughout. A dry first card forces the precision playoff.


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.ready_for_input, 240.):
		quit(3)
		return
	await press(KEY_1)
	demo._finish_roof(false)
	await create_timer(8.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	demo.street_scene.house.next_practice = 99999.
	demo.errands.pennies = 5
	await visit_orbit(demo.parked_bar.post.resident_hall)
	if failures:
		await shot("orbit-failed")
	_save_checks()
	quit(failures)


func send(code, down, pad = false):
	var event
	if pad:
		event = InputEventJoypadButton.new()
		event.device = 5
		event.button_index = code
	else:
		event = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
	event.pressed = down
	root.push_input(event, true)


func tap(code, pad = false):
	send(code, true, pad)
	await process_frame
	send(code, false, pad)
	await process_frame


func visit_orbit(hall):
	var c = hall.counter
	var spot = Vector3(15.62, 0, 49.45)
	await place(hall, Vector3(14., .06, spot.z), spot + Vector3.UP * 1.277)
	verify(c.ring_mode >= c.MOTH and await until(
		func(): return hall.target == c.ring_mode and hall._aim() == c.ring_mode, 4.),
		"face Brass Orbit")
	if failures:
		return
	var m = c.machines[c.ring_mode - c.MOTH]
	verify(m.phase == m.CARD and await until(func(): return m.airborne, 3.), "idle flight")
	await shot("orbit-aisle")
	await tap(KEY_E)
	verify(c.mode == c.ring_mode and demo.errands.pennies == 4, "one credit")
	verify(m.phase == m.READY and m.players == 1 and not m.airborne, "fresh solo")
	if failures:
		return
	await create_timer(.6).timeout
	for n in [2, 3, 4]:
		if n == 3:
			await tap(JOY_BUTTON_DPAD_UP, true)
		else:
			await tap(KEY_UP)
		verify(m.phase == m.READY and m.players == n, "seat %d" % n)
		if n == 2:
			await tap(KEY_LEFT)
			verify(m.aim < 0. and m._sight.position.x < 0., "aim left")
		if failures:
			return
		await play_card(m, n)
		if failures:
			return
		await tap(KEY_SPACE)
		verify(m.phase == m.READY and m.scores.max() == 0 and m.players == n, "clear card")
	await tap(KEY_ESCAPE)
	verify(c.mode < 0 and demo.errands.pennies == 4, "leave after one credit")
	verify(m.phase == m.CARD and m.players == 1, "back in attract")


func play_card(m, n):
	if n == 4:
		await shot("orbit-four")
	for stage_number in range(1, 4):
		for person in n:
			for hand in 2:
				verify(m.round_no == stage_number and m.seat == person and m.toss == hand
					and m._hand == hand and not m.tie, "R%d P%d hand%d" % [
						stage_number, person + 1, hand])
				await throw_ring(m, n > 2 and person == 0)
				if failures:
					return
	if n == 2:
		verify(m.tie and m.phase == m.PLAY and m.seat == 0, "precision playoff")
		await shot("orbit-playoff")
		await throw_ring(m, true)
		verify(m.tie and m.seat == 1, "second finalist")
		await throw_ring(m, false)
	verify(m.phase == m.BELL and m.ranks.size() == n and m.ranks[0] == 0, "P1 first")
	verify(m.scores[0] == (0 if n == 2 else 60) and m.scores[1] == 0, "regulated points")
	if n == 4:
		await shot("orbit-final")


func throw_ring(m, score):
	var pad = m._hand == 1
	var key = JOY_BUTTON_A if pad else KEY_SPACE
	send(key, true, pad)
	if score:
		verify(await until(func(): return m.charge >= .175, 2.), "pull near")
	send(key, false, pad)
	verify(m.phase == m.PLAY and m.airborne, "ring in flight")
	if failures:
		return
	if m.players == 4 and m.round_no == 1 and score and not pad:
		await create_timer(.23).timeout
		await shot("orbit-arc")
	verify(await until(func(): return m._elapsed >= m._duration + .32, 3.), "land")
	if score:
		var collar = m._field[0].position + Vector3.UP * .008
		verify(m._result == 0 and m._hoop.position.distance_to(collar) < .001, "ring on peg")
		if m.players == 4 and m.round_no == 1 and pad:
			await shot("orbit-hit")
	else:
		verify(m._result == -1, "short throw misses")
	verify(await until(func(): return not m.airborne, 2.), "return ring")
