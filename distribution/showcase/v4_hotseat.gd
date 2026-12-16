extends "v4_walk.gd"
## Stage each approach. Real cabinet events and real scoring. Shorten the last
## seconds of idle hands to test timeouts. The two optional cards are fixtures.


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
	var hall = demo.parked_bar.post.resident_hall
	for choice in 5:
		await visit_cup(hall, choice, 2 + choice % 3)
		if failures:
			break
	for kind in ["lights", "tram"]:
		guest_test(kind)
	_save_checks()
	quit(failures)


func button(code, pad = false):
	for down in [true, false]:
		var event
		if pad:
			event = InputEventJoypadButton.new()
			event.button_index = code
			event.device = 5
		else:
			event = key_test(code)
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func key_test(code):
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	return event


func visit_cup(hall, choice, players):
	var counter = hall.counter
	var slot = counter.MOTH + maxi(0, choice - 2)
	var mark = hall.MARKS[slot]
	await place(hall, Vector3(14., .06, mark.z), mark + Vector3.UP * 1.31)
	verify(await until(func(): return hall.target == slot and hall._aim() == slot, 4.),
		"face cabinet %d" % slot)
	if failures:
		return
	var before = demo.errands.pennies
	await button(KEY_E)
	verify(counter.mode == slot and before - 1 == demo.errands.pennies, "one credit")
	if failures:
		return
	var m = counter.machines[slot - counter.MOTH]
	var group = m.hotseat
	var title = m.TITLES[choice]
	verify(group.count == 1 and not group.scores, title + " fresh solo")
	if m.choice != choice:
		await button(KEY_E)
	verify(m.choice == choice, title + " selected")
	await button(JOY_BUTTON_Y if choice < 3 else JOY_BUTTON_LEFT_SHOULDER, true)
	for i in players - 2:
		await button(KEY_TAB)
	verify(group.count == players and m.phase == m.READY, title + " size %d" % players)
	if failures:
		return
	if choice == 2:
		await shot("four-hands")
	var seed_value = 0
	var image = ""
	for i in players:
		if i:
			await button(JOY_BUTTON_A, true)
		else:
			await button(KEY_ENTER)
			seed_value = group.seed_value
			image = m.last_print
		verify(m.phase == m.PLAY and m.left > 55. and m.left <= 60., "turn %d" % (i + 1))
		verify(group.seed_value == seed_value and m.last_print == image, "same challenge")
		verify(m.hint().begins_with("P%d / %d" % [i + 1, players]), "player in guide")
		if failures:
			return
		if i == 0:
			await play_first(m)
		if m.phase == m.PLAY:
			m.left = .025
		verify(await until(func(): return m.phase == m.BELL, 2.), "bell")
		verify(group.scores.size() == i + 1, "exactly one score for the hand")
		if failures:
			return
		if i + 1 < players:
			await button(KEY_TAB)
			await button(KEY_Q)
			verify(group.passing() and group.count == players and m.choice == choice,
				"handoff locks cabinet and roster")
	verify(group.complete() and is_inf(m.best_seconds) and is_inf(m.memory_best),
		"cup closed without a solo record")
	if choice in [2, 4]:
		verify(group.headline() == "P1 wins", "winner")
	if choice >= 2:
		await shot("final-%d" % choice)
	await button(KEY_ENTER)
	verify(m.phase == m.PLAY and not group.scores and group.count == players, "rematch")
	await button(KEY_ESCAPE)
	verify(counter.mode < 0 and before - 1 == demo.errands.pennies, "no extra charge")
	verify(group.count == 1 and not group.scores, "exit clears scores")


func play_first(m):
	await button(KEY_TAB)
	verify(m.phase == m.PLAY and m.hotseat.count > 1, "cannot change during play")
	match m.choice:
		0, 1:
			await button(KEY_RIGHT)
			await button(KEY_ENTER)
		2:
			await button(KEY_ENTER)
			var partner = m.game.deck.find(m.game.deck[0], 1)
			for i in partner:
				await button(KEY_RIGHT)
			await button(KEY_ENTER)
			verify(m.game.matched == 1, "pair turned")
		3:
			await button(KEY_UP)
			await button(KEY_ENTER)
			verify(m.dial == 2 and m.game.target == 2, "send the car")
		4:
			for i in m.game.tray.size():
				var target = m.bins.find(m.game.current().answer)
				for j in posmod(target - m.dial, m.bins.size()):
					await button(KEY_RIGHT)
				await button(KEY_ENTER)
			verify(m.phase == m.BELL and not m.game.missed, "perfect tray ends early")


func guest_test(kind):
	var g = load("res://showcase/guest_cabinet.gd").new()
	var glass = MeshInstance3D.new()
	var box = Node3D.new()
	root.add_child(box)
	box.add_child(glass)
	var rounds = [1] if kind == "tram" else [1 << 5]
	g.install(box, glass, {"id": "cup", "game": kind, "rounds": rounds})
	g.reset(true)
	g.handle(key_test(KEY_TAB), Vector2.ZERO)
	g.handle(key_test(KEY_ENTER), Vector2.ZERO)
	g.handle(key_test(KEY_ENTER), Vector2.ZERO)
	verify(g.phase == g.BELL and g.hotseat.passing(), kind + " first solved")
	g.handle(key_test(KEY_ENTER), Vector2.ZERO)
	g._process(60.1)
	verify(g.phase == g.BELL and g.hotseat.headline() == "P1 wins" and not g.best,
		kind + " win over timeout and no solo score")
	box.queue_free()


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var report = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_hotseat",
		"scope": "Penny Cup. Real cabinets, shortened idle hands, two guest fixtures.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}
	receipt.store_string(JSON.stringify(report, "  "))
	receipt.close()
