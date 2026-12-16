extends "v4_enamel.gd"
## Two independent mechanical tables under one roof and a third seat on the wire.
## Walk the final stretch. All play at a rendered table goes through input events.
var moon_counter
var sun_counter
var moon_desk
var sun_desk
var first_cash
var second_cash
var book_before
var observer
var guest_at
var metrics = {}
var _last_frame = 0
var _last_roles = []


func trace_cabinet():
	var now = Time.get_ticks_msec()
	var roles = []
	for club in [a, b]:
		var link = club.paper
		roles.append([link.active(), link.generation, link.role, link.phase, link.note,
			link._can_play, link.at_glass, club.resting, club.message])
	if roles != _last_roles or now - _last_frame > 200:
		print("PAPER seats ", now, " frame gap ", now - _last_frame, " ", roles)
		_last_roles = roles
	_last_frame = now


class Third:
	extends "res://showcase/v4/club.gd"

	func household_key_path():
		return "user://paper_spectator.key"


func printing():
	if not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	first_cash = demo.errands.pennies
	second_cash = sun.errands.pennies
	verify(a.seat != b.seat and a.coins == 4 and b.coins == 4, "independent club households")
	moon_counter = await enter_desk(demo, .30)
	if failures:
		return
	sun_counter = await enter_desk(sun, -.30)
	if failures:
		return
	moon_desk = moon_counter.machines[moon_counter.mode - moon_counter.MOTH]
	sun_desk = sun_counter.machines[sun_counter.mode - sun_counter.MOTH]
	verify(
		moon_desk != sun_desk and moon_desk.deck != sun_desk.deck
		and moon_counter.controls != sun_counter.controls,
		"two mechanical tables and separate controls"
	)
	book_before = records()
	verify(local_cash(), "looking costs neither player a penny")
	await together("ready")
	process_frame.connect(trace_cabinet)
	await invitation()
	if failures:
		process_frame.disconnect(trace_cabinet)
		return
	observer = Third.new()
	guest_at = demo.player.global_position + Vector3(.15, 0, -.20)
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	verify(observer.connect_club("127.0.0.1", code) == OK, "third seat dials the club")
	process_frame.connect(pump)
	verify(await until(func(): return observer.seat == 3 and observer.paper._can_play, 6.),
		"third visitor reaches the machine")
	if not failures:
		await play_pair()
	if not failures:
		await rematch()
	process_frame.disconnect(pump)
	observer.stop()
	process_frame.disconnect(trace_cabinet)
	if not failures:
		await solo()


func local_cash():
	return demo.errands.pennies == first_cash and sun.errands.pennies == second_cash


func records():
	var path = moon_desk.record_path
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"


func pump():
	if observer.net:
		observer.paper.at_glass = true
		observer.step(
			demo.get_process_delta_time(), ["arcade", guest_at, PI * .5, false],
			[1, 1, 1, 1, 1], 0.
		)


func enter_desk(city, offset):
	var hall = city.parked_bar.post.resident_hall
	locate(city, hall, Vector3(14., .06, 42.3))
	await create_timer(.5).timeout
	verify(await until(func(): return city.district() == "arcade", 5.), "entered arcade")
	var slot = hall.counter.paper_slot()
	verify(slot >= hall.counter.MOTH and slot < hall.MARKS.size(), "Paper Jam on today's bill")
	if failures:
		return null
	var at = hall.MARKS[slot]
	verify(at.is_equal_approx(Vector3(12.38, 0., 39.88)), "west bay by the vestibule")
	await reach(city, hall, Vector2(14., at.z + offset))
	look_from(city, hall.to_global(at + Vector3.UP * 1.31))
	verify(await until(func(): return hall.target == slot and hall._aim() == slot, 1.5),
		"sightline selects the sloped deck")
	print("PAPER approach ", city.player.global_position, " at ", hall.to_global(at),
		" target ", hall.target, " hint ", hall.post.hint.text)
	if city == demo:
		await shot("approach")
	await tap(city.get_viewport(), KEY_E)
	verify(hall.counter.mode == slot and hall.counter.controls.visible, "step up to the controls")
	verify(hall.counter.club_paper == city.stand.jam.paper, "mounted this player's club link")
	return hall.counter


func invitation():
	await tap(root, KEY_F10)
	verify(not a.paper.active() and not a.playback, "no phantom game or record on watch")
	await tap(root, KEY_F9)
	verify(await until(func(): return a.paper.phase == 1 and a.paper.role == 1, 2.),
		"Moon claims only the left stapler")
	await tap(panel, KEY_ESCAPE)
	var hall = sun_counter.get_parent()
	look_from(sun, hall.to_global(hall.MARKS[sun_counter.paper_slot()] + Vector3.UP * 1.31))
	verify(await until(func(): return not b.paper.display.is_empty() and sun_desk.club_role == 0,
		2.), "aisle glass shows a live round")
	verify(sun_counter.mode < 0 and not b.paper.active() and not a.paper.audience,
		"looking from the aisle does not take a seat")
	verify(await until(func(): return b.paper.display in hall.post.hint.text, 1.),
		"passerby can read invitation")
	await together("window")
	look_from(sun, hall.to_global(Vector3(14., 1.5, 55.)))
	verify(await until(func(): return b.paper.display == "" and sun_desk.club_role < 0, 2.),
		"looking away releases the aisle display")
	look_from(sun, hall.to_global(hall.MARKS[sun_counter.paper_slot()] + Vector3.UP * 1.31))
	await create_timer(.36).timeout
	await tap(panel, KEY_E)
	verify(sun_counter.mode == sun_counter.paper_slot() and not b.paper.active(),
		"step back up without automatically playing")


func pad(button, down):
	var event = InputEventJoypadButton.new()
	event.device = 5
	event.button_index = button
	event.pressed = down
	panel.push_input(event, true)


func both(stage):
	return a.paper.phase == stage and b.paper.phase == stage


func at_stage(stage):
	return both(stage) and observer.paper.phase == stage


func play_pair():
	print("PAPER applying X ", a.paper.role, " ", a.paper.phase, " ", b.paper.role)
	pad(JOY_BUTTON_X, true)
	await process_frame
	pad(JOY_BUTTON_X, false)
	verify(await until(func(): return both(2), 2.), "Sun joins with controller X")
	verify(a.paper.role == 1 and b.paper.role == 2, "one stapler per player")
	await together("start")
	verify(await until(func(): return both(3), 4.), "the club starts both clocks")
	if failures:
		print("PAPER start ", a.paper.note, " / ", b.paper.note)
		return
	observer.paper.join(true)
	verify(await until(func(): return observer.paper.role == 3 and a.paper.audience == 1, 2.),
		"late observer watches without a control")
	verify(at_stage(3) and a.paper.generation == b.paper.generation
		and a.paper.generation == observer.paper.generation, "three sockets agree on the game")
	if failures:
		return
	await test_controls()
	if not failures:
		await launch()
	if not failures:
		await result()


func test_controls():
	await tap(root, KEY_SPACE)
	verify(a.paper.state.waiting and b.paper.state.waiting and a.paper.state.charge == 0.,
		"left seat cannot launch")
	await send_key(root, KEY_A, true)
	verify(await until(func(): return moon_desk.lift[0] > .85 and sun_desk.lift[0] > .85, 1.),
		"Moon moves both models of the left stapler")
	verify(await until(func(): return moon_counter.controls.pressure.x > .35, .5)
		and sun_desk.lift[1] == 0.,
		"left key depresses without moving the opposite stapler")
	pad(JOY_BUTTON_RIGHT_SHOULDER, true)
	verify(await until(func(): return moon_desk.lift[1] > .85 and sun_desk.lift[1] > .85, 1.),
		"Sun moves both models of the right stapler")
	verify(await until(func(): return sun_counter.controls.pressure.y > .35, .5),
		"right key depresses")
	await together("staplers")
	verify(sun_counter.controls.pressure.x < .01 and moon_counter.controls.pressure.y < .01,
		"partner flippers never press the local glove")
	for desk in [moon_desk, sun_desk]:
		var l = desk.deck.get_node("flip0")
		var r = desk.deck.get_node("flip1")
		verify(l.is_visible_in_tree() and r.is_visible_in_tree()
			and l.rotation.z > .2 and r.rotation.z > 2.6, "both physical flippers rise")
	pad(JOY_BUTTON_RIGHT_SHOULDER, false)
	await send_key(root, KEY_A, false)
	verify(await until(func(): return moon_desk.lift.max() < .05 and sun_desk.lift.max() < .05,
		1.), "neither stapler sticks on release")


func launch():
	var knob = sun_desk.plunger_knob
	pad(JOY_BUTTON_A, true)
	verify(await until(func(): return moon_desk.charge > .999 and sun_desk.charge > .999, 2.),
		"both coils compress to the stop")
	if failures:
		pad(JOY_BUTTON_A, false)
		return
	await together("spring")
	verify(sun_desk.plunger_knob.distance_to(knob) > .05 and sun_counter.controls.grip > .95,
		"right hand follows the moving plunger")
	verify(sun_counter.controls.points[1].distance_to(sun_desk.plunger_knob) < .004,
		"hand target meets the charged knob")
	var serving = [moon_desk.deck.get_node("ball").position, sun_desk.deck.get_node("ball").position]
	pad(JOY_BUTTON_A, false)
	verify(await until(func(): return not moon_desk.waiting and not sun_desk.waiting, 1.),
		"Sun releases the spring")
	await send_key(root, KEY_A, true)
	pad(JOY_BUTTON_RIGHT_SHOULDER, true)
	if not failures:
		await flight(serving)
	if not failures:
		await cradle()
	await send_key(root, KEY_A, false)
	pad(JOY_BUTTON_RIGHT_SHOULDER, false)


func flight(serving):
	var peaks = [0., 0.]
	var seen = [0, 0]
	var desks = [moon_desk, sun_desk]
	var start = Time.get_ticks_msec()
	var live = false
	# Sample actual ball transforms rather than the packet coordinates. The
	# two views update at different times, then converge in the left cradle.
	while Time.get_ticks_msec() - start < 6000 and both(3):
		await process_frame
		for i in 2:
			var ball = desks[i].deck.get_node("ball")
			var travel = ball.position.distance_to(serving[i])
			if ball.is_visible_in_tree() and travel > .15:
				seen[i] += 1
				peaks[i] = maxf(peaks[i], travel)
		if not live and moon_desk.points > 0 and sun_desk.points > 0:
			live = true
			await together("live")
		if live and moon_desk.points >= 1000 and sun_desk.points >= 1000:
			break
	print("PAPER flight ", [seen, peaks, moon_desk.points, sun_desk.points])
	metrics.flight = [seen, peaks]
	verify(seen.min() >= 4 and peaks.min() > .46, "both visible marbles travel up the table")
	verify(live and moon_desk.points >= 1000 and sun_desk.points >= 1000,
		"both machines score the three bumper sequence")
	verify(both(3) and a.coins == 4 and b.coins == 4,
		"points alone cannot settle a shift")


func cradled():
	if not at_stage(3):
		return false
	for link in [a.paper, b.paper, observer.paper]:
		if link.state.ball.distance_to(Vector2(251, 379)) > 3. or link.state.speed.length() > 16.:
			return false
	return true


func cradle():
	verify(await until(cradled, 10.), "all three players see the ball settle in the left cradle")
	if failures:
		print("PAPER missed cradle ", [a.paper.phase, a.paper.state, b.paper.state])
		return
	await together("cradle")
	verify(a.paper.state.flips == 3 and not a.paper.state.returns and cradled(),
		"both staplers used without yet making a return")
	verify(moon_desk.ball.distance_to(sun_desk.ball) <= 3.
		and moon_desk.ball.distance_to(a.paper.state.ball) <= 3.,
		"both marble positions agree within 5.4 mm at rest")
	# Let the marble roll down the left stapler and send it back up.
	var start = Time.get_ticks_msec()
	await send_key(root, KEY_A, false)
	while Time.get_ticks_msec() - start < 430:
		await process_frame
	metrics.release_ms = Time.get_ticks_msec() - start
	await send_key(root, KEY_A, true)
	verify(await until(func(): return at_stage(4), 2.), "Moon returns the ball and wins the shift")
	print("PAPER return ", [metrics.release_ms, a.paper.phase, a.paper.state, b.paper.phase])


func result():
	var impact = moon_desk.ball
	var rods = [moon_desk.deck.get_node("flip0"), sun_desk.deck.get_node("flip0")]
	var points = a.paper.state.points
	var hit = a.paper.tick
	verify(await until(func(): return (
		moon_desk.ball.y < impact.y - 26. and sun_desk.ball.y < impact.y - 26.
		and moon_desk.lights == 7 and sun_desk.lights == 7
	), 1.5), "winning return rises visibly as the three caps light")
	metrics.rise = impact.y - moon_desk.ball.y
	verify(rods[0].rotation.z > .2 and rods[1].rotation.z > .2,
		"winning flipper follows through on both playfields")
	await together("result")
	verify(points == b.paper.state.points and a.paper.tick == hit and observer.paper.tick == hit,
		"slow motion cannot add points or advance play")
	var score = a.paper.state.points
	metrics.score = score
	verify(score >= 1000 and score == b.paper.state.points and score == observer.paper.state.points,
		"three sockets finish on one score")
	verify(moon_desk.points == score and sun_desk.points == score and a.paper.state.returns == 1,
		"the physical machines show the result after a left return")
	verify(a.paper.paid and b.paper.paid and not observer.paper.paid
		and a.coins == 5 and b.coins == 5 and observer.coins == 4,
		"one club penny per player and none for the watcher")
	verify(local_cash() and not moon_counter.paper_solo and not sun_counter.paper_solo,
		"no carpetbag debits or solo game underneath")
	verify(not moon_desk.best_dirty and not sun_desk.best_dirty and records() == book_before,
		"shared score leaves local records alone")


func rematch():
	await tap(root, KEY_F9)
	await tap(panel, KEY_F9)
	observer.paper.leave()
	await create_timer(.38).timeout
	verify(not a.paper.active() and not b.paper.active(), "withdraw from the finished round")
	await tap(panel, KEY_F9)
	await tap(root, KEY_F10)
	verify(a.paper.role == 3 and b.paper.role == 1 and b.paper.audience == 1,
		"Sun takes the left side and Moon watches")
	observer.paper.join(false)
	verify(await until(func(): return at_stage(2), 2.), "former watcher takes the free side")
	if failures:
		return
	await together("audience")
	verify(await until(func(): return at_stage(3), 4.), "second game reaches play")
	await tap(root, KEY_SPACE)
	await tap(root, KEY_A)
	verify(a.paper.state.waiting and not b.paper.state.flips and moon_desk.club_role == 3,
		"watching gives neither launch nor flip")
	await tap(root, KEY_F10)
	verify(not a.paper.active() and b.paper.phase == 3, "watcher can leave a live game")
	await tap(panel, KEY_ESCAPE)
	verify(sun_counter.mode == -1 and not b.paper.active(), "Escape frees the machine")
	verify(await until(func(): return observer.paper.phase == 6, 2.), "other player sees departure")
	verify(local_cash() and a.coins == 5 and b.coins == 5 and observer.coins == 4,
		"abandoning a game never pays")
	verify(records() == book_before, "leaving the shared table never saves a solo record")


func solo():
	demo.errands.pennies = 0
	await tap(root, KEY_SPACE)
	verify(not moon_counter.paper_solo and a.coins == 5 and demo.errands.pennies == 0,
		"no club charge or solo credit with empty carpetbag")
	await tap(root, KEY_F9)
	verify(await until(func(): return a.paper.phase == 1, 3.), "empty carpetbag can still pair")
	await tap(root, KEY_F9)
	demo.errands.pennies = first_cash
	await send_key(root, KEY_SPACE, true)
	verify(await until(func(): return moon_counter.paper_solo and moon_desk.charge > .98, 2.),
		"local credit engages original plunger")
	await send_key(root, KEY_SPACE, false)
	verify(not a.paper.active() and moon_desk.phase == moon_desk.PLAY and not moon_desk.waiting,
		"solo physics take over")
	await shot("solo")
	verify(demo.errands.pennies == first_cash - 1 and a.coins == 5, "one local credit only")
	await tap(root, KEY_ESCAPE)
	verify(moon_counter.mode < 0 and not a.paper.at_glass, "step away to arcade")
	demo.stand.clear()
	await create_timer(.38).timeout
	verify(moon_counter.club_paper == null, "no stale paper link after leaving club")
	look_from(demo, moon_counter.get_parent().to_global(Vector3(12.38, 1.31, 39.88)))
	await tap(root, KEY_E)
	verify(moon_counter.mode == moon_counter.paper_slot() and demo.errands.pennies == first_cash - 2,
		"ordinary admission still costs a local penny")
	await tap(root, KEY_SPACE)
	verify(not moon_desk.waiting and demo.errands.pennies == first_cash - 2,
		"no further charge to launch outside a club")
	await tap(root, KEY_ESCAPE)


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_paper",
		"scope": "Two rendered cities and a third TCP seat on one PC. Staged approaches.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"metrics": metrics, "checks": checks, "status": "PASS" if not failures else "FAIL"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
