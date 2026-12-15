extends "v4_club.gd"


func duet():
	var b = demo.bill
	var e = demo.errands
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await press(KEY_B)
	await shot("radio")
	await create_timer(6.).timeout
	verify(demo.stand.jam.tuned and not b.reading(), "radio continues offscreen")
	verify(not b.cues.visible and e.strip.self_modulate.a == 0., "roof free of idle labels")
	await shot("roof")
	await press(KEY_F1)
	verify(b.cues.pinned and b.cues.visible, "directions on demand")
	print("GUIDE ", b.cues.get_global_rect(), b.cues.text, b.cues.modulate, b.cues.get_line_count())
	verify(
		root.get_visible_rect().encloses(b.cues.get_global_rect()) and b.cues.get_line_count() > 0,
		"guide inside frame"
	)
	await shot("guide")
	await press(KEY_F1)
	await press(KEY_I)
	await create_timer(1.6).timeout
	verify(
		e.bag.visible and b.tucked() and is_instance_valid(b.cues.receipt), "purse inside carpetbag"
	)
	verify(
		(
			"¢" not in e.strip.text.split("   +")[0]
			and e.strip.text != ""
			and b.cues.receipt
			and "FAVOURS" in b.cues.receipt.text
		),
		"lining and errand separated"
	)
	await shot("purse")
	if e.bag.visible:
		await press(KEY_I)
		await create_timer(1.6).timeout
	demo._finish_roof(false)
	await create_timer(6.5).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await shot("arrival")
	await create_timer(6.).timeout
	verify(not b.reading() and demo.street_scene.hint.self_modulate.a == 0., "street guide tucked")
	await shot("street")
	await press(KEY_F1)
	await shot("directions")
	await press(KEY_F1)
	await press(KEY_F4)
	verify(b.menu, "table still reachable")
	await shot("menu")
	await press(KEY_F4)
	var road = demo.street_scene
	await place(road.bar, road.gateway + Vector3.UP * .08, road.gateway + Vector3(0, 1.4, 5))
	if not demo.bar_scene:
		road._enter()
	await create_timer(6.).timeout
	verify(demo.district() == "arcade", "arcade admitted")
	await shot("arcade")
	if demo.district() == "arcade":
		demo.bar_scene.post.encore.leave(true)
		await create_timer(1.).timeout
		await place(road.bar, Vector3(4.875, .11, 27.), Vector3(4.875, 1.55, 29.))
		if not demo.bar_scene:
			road._enter()
		await create_timer(2.).timeout
		verify(demo.district() == "bar", "bar admitted")
		await shot("bill")
		await create_timer(9.).timeout
		await shot("bar")
		var sailor = demo.orchestra.neighbours.actors[13]
		verify(
			sailor.node.global_position.distance_to(demo.player.global_position) > 1.1,
			"clear arrival aisle"
		)
