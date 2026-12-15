extends "v4_walk.gd"


## Fresh household with paired calls already answered. The phone route has
## its own full playthrough in v4_walk. Inspect its persistent street result.
func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	await press(KEY_1)
	var t = demo.table
	verify(demo.memorial.roots.is_empty(), "unresolved walk is dormant")
	t.state.chapter = 8
	t.state.cases = 1
	await create_timer(.5).timeout
	verify(t.trail.sites.size() == 6, "host can stay upstairs")
	demo._finish_roof(false)
	await create_timer(6.5).timeout
	var street = demo.street_scene
	street.house.next_practice = 99999.
	print("TRAIL MARKET ", street.house.exterior.service.market)
	verify(demo.memorial.roots.size() == 6, "all anchors mounted")
	if not failures:
		await visit_sites(street, t, demo.memorial)
	guest.stop()
	_save_checks()
	quit(failures)


func visit_sites(street, t, m):
	verify(m.roots[0].visible and not m.roots[1].visible, "only Mina revealed")
	t.state.cases = 6
	t.remember()
	t.start(Table.HOST, "", 32434, "127.0.0.1")
	guest.start(Table.GUEST, "127.0.0.1", 32434, "*", t.invite)
	visit("roof", Vector3.ZERO)
	verify(await until(func(): return guest.packet_count > 0, 5.), "restored paired cases")
	await press(KEY_F8)
	verify(m.touring, "walking directions")
	for i in [0, 1, 3, 4, 5, 2]:
		verify(not demo.book.owns(36 + i), "personal visit required " + str(i))
		verify(
			not demo.book.apply([36 + i, 4, 2, 0, 0], 0), "cannot wear before visiting " + str(i)
		)
		if i == 5:
			await place(
				street.bar, street.gateway + Vector3.UP * .08, street.gateway + Vector3(0, 1.4, 5)
			)
			if not demo.bar_scene:
				street._enter()
			await create_timer(1.).timeout
			verify(demo.district() == "arcade", "enter arcade")
		var site = m.roots[i]
		var at = Vector3(0, .1, [2.3, 1.6, 1.54, 1.39, 1.23, 1.53][i])
		var goal = Vector3(0, [1.85, 1.53, 1.38, .84, .71, 1.4][i], 0)
		await place(site, at, goal)
		print(
			"TRAIL ",
			i,
			" zone ",
			demo.district(),
			" at ",
			site.to_local(demo.player.global_position),
			" target ",
			site.global_position,
			" near ",
			m.nearest
		)
		verify(site.visible and m.nearest == i, "reachable stop " + str(i))
		await create_timer(1.).timeout
		await shot("stop" + str(i))
		verify(
			await until(func(): return bool(guest.state.visits & (1 << i)), 6.),
			"both see stop " + str(i)
		)
		verify(demo.book.owns(36 + i), "earned form " + str(i))
		if i == 0:
			verify(m.ran, "clock restarted")
		if i in [2, 3]:
			verify(m.songs[i].playing, "audio " + str(i))
		if i in [3, 4]:
			var old = demo.player.global_position
			var height = demo.player.camera.v_offset
			visit("street", m.sitting_at(i, 1))
			visitor[2] = site.global_rotation.y + PI - 1.41
			guest.room = "rest" + str(i)
			await press(KEY_F8)
			verify(m.seated == i and demo.player.camera.v_offset < height, "sit " + str(i))
			verify(
				demo.player.global_position.distance_to(visitor[1]) > .7, "separate seats " + str(i)
			)
			aim(site, Vector3(.45, 1.54, .21))
			await shot("seat" + str(i))
			if i == 3:
				guest.resting = true
				verify(await until(func(): return t.away, 2.), "partner paused")
				verify(
					site.visible and m.seated == 3 and not m.songs[3].playing,
					"bench remains during pause"
				)
				guest.resting = false
				verify(await until(func(): return not t.away, 2.), "partner returned")
				await press(KEY_F8)
			else:
				Input.action_press("move_forward")
				await create_timer(.09).timeout
				Input.action_release("move_forward")
			verify(
				(
					m.seated < 0
					and is_equal_approx(demo.player.camera.v_offset, height)
					and demo.player.global_position.distance_to(old) < .6
				),
				"stand " + str(i)
			)
			guest.room = ""
			visit("roof", Vector3.ZERO)
	guest.stop()
	await create_timer(.7).timeout
	verify(not m.songs[2].playing and m.roots[2].visible, "disconnect releases sound")
	t.start(Table.SOLO)
	await create_timer(.5).timeout
	verify(t.state.visits == 63 and m.count == 6, "six visits restored")
	print(
		"CASTING AT ",
		demo.district(),
		" ready ",
		demo.ready_for_input,
		" paused ",
		paused,
		" reel ",
		street.house.reel.visible
	)
	await press(KEY_F5)
	var room = demo.atelier
	verify(room.visible, "enter casting after walk")
	if not room.visible:
		return
	for i in 6:
		room.look[0] = 36 + i
		room.fit()
		await process_frame
		await process_frame
		await shot("reward" + str(i))
	await press(KEY_ENTER)
	var saved = demo.book.get_script().new()
	saved.load_profile()
	verify(
		saved.outfit == room.look and saved.earned >> 14 == 63, "all six persist and projector worn"
	)
