extends "v4_ensemble.gd"


func duet():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var host = demo.stand.jam
	var screen = SubViewport.new()
	screen.size = Vector2i(640, 360)
	screen.own_world_3d = true
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(screen)
	var other = Stage.new()
	screen.add_child(other)
	var base = demo.player.global_transform
	verify(
		other.start(demo.orchestra, 3, base, FileAccess.get_file_as_string(folder + "/invite")),
		"partner connects"
	)
	other.player.global_position = base * Vector3(1.3, 0, -2.6)
	other.player.look_at(base.origin)
	var guest = other.stand.jam
	verify(
		await until(func(): return demo.stand.actors.has(2) and guest.roster.has(1), 6.),
		"both on roof"
	)
	if not failures:
		await play_bells(host, guest)
	guest.stop()
	screen.queue_free()
	await process_frame


func play_bells(host, guest):
	await press(KEY_9)
	await press(KEY_2)
	guest.instrument = 2
	guest.pattern = 16
	await press(KEY_BRACKETLEFT)
	verify(demo.stand.selected == 2, "select second player")
	await press(KEY_J)
	verify(
		await until(func(): return guest.kind == guest.BELLS, 3.),
		"invitation reaches second player"
	)
	if failures:
		return
	await shot("offer")
	verify(guest.control(KEY_Y, 0), "accept")
	verify(
		await until(func(): return guest.kind == guest.RING and host.kind == host.RING, 3.),
		"shared shift"
	)
	if failures:
		return
	verify(
		host.instrument == 0 and guest.instrument == 0 and host.pattern == 0 and guest.pattern == 0,
		"stage two handbells"
	)
	verify(not demo.stand.actors[2].get_node("PlayerTag").visible, "partner label clears")
	for round_index in 2:
		verify(
			host.decor ^ guest.decor == 255 and host.gift_item == round_index,
			"complementary targets %d" % round_index
		)
		guest.pattern = guest.decor
		await press(KEY_0)
		for i in 8:
			if host.decor & (1 << i):
				await press(KEY_1 + i)
		verify(host.pattern == host.decor, "correct keys %d" % round_index)
		verify(
			await until(func(): return host.badges >= 3 and guest.badges >= 3, 2.),
			"both sustaining %d" % round_index
		)
		if not round_index:
			await press(KEY_1)
			verify(
				await until(func(): return host.badges == 0 and guest.badges == 0, 1.),
				"miss resets both"
			)
			await shot("miss")
			await press(KEY_1)
			verify(await until(func(): return host.badges >= 3, 1.), "resume on correct beat")
		await shot("round%d" % round_index)
		if round_index == 0:
			verify(
				await until(func(): return guest.gift_item == 1 and host.gift_item == 1, 3.),
				"new change"
			)
		else:
			verify(
				await until(func(): return guest.coins == 6 and host.coins == 6, 3.), "both paid"
			)
		if failures:
			return
	await shot("wages")
	verify(
		(
			host.pattern == 2
			and host.instrument == 1
			and guest.pattern == 16
			and guest.instrument == 2
		),
		"both original arrangements restored"
	)
	verify(
		(
			host.direction == 0
			and guest.direction == 0
			and host.notice.contains("2¢")
			and guest.notice.contains("2¢")
		),
		"both see pay"
	)
	await press(KEY_J)
	verify(await until(func(): return host.notice.contains("Five minutes"), 2.), "repeat limited")
