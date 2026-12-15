extends "v4_walk.gd"


func mark(name):
	var f = FileAccess.open(folder + "/" + name, FileAccess.WRITE)
	f.store_string("1")
	f.close()


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 550):
		mark("end")
		quit(3)
		return
	await press(KEY_6)
	demo.bill.address = "127.0.0.1"
	await press(KEY_ENTER)
	demo.bill.code = FileAccess.get_file_as_string(folder + "/invite")
	await press(KEY_ENTER)
	var jam = demo.stand.jam
	verify(await until(func(): return jam.seat == 1, 5.), "server accepts game")
	if not failures:
		await bar(jam)
	mark("end")
	_save_checks()
	quit(failures)


func bar(jam):
	demo._finish_roof(false)
	await create_timer(6.).timeout
	var street = demo.street_scene
	street.house.next_practice = 99999.
	await place(street.bar, Vector3(4.875, .11, 27.), Vector3(4.875, 1.55, 29.))
	if not demo.bar_scene:
		street._enter()
	await create_timer(1.3).timeout
	verify(demo.district() == "bar", "in bar")
	var p = demo.bar_scene.post.pool
	var centre = p._point(Vector2.ZERO)
	var point = centre + p.table.global_basis.z * 1.18
	point.y = demo.player.global_position.y + .05
	await place(p.table, p.table.to_local(point), p.CENTRE)
	await press(KEY_1)
	verify(await until(func(): return demo.gloves.jam_part.visible, 3.), "club instrument")
	mark("ready")
	var game = jam.billiards
	verify(await until(func(): return game.choices.size() == 2, 6.), "two musicians near table")
	if failures:
		return
	p.interact()
	verify(p.held, "pick up cue")
	verify(
		await until(
			func(): return not demo.gloves.jam_part.visible and demo.gloves.gesture == "cue", 2.
		),
		"cue takes hands"
	)
	if failures:
		return
	var original = p.centres.duplicate()
	await press(KEY_TAB)
	verify(game.selected == 3, "cycle to third musician")
	await press(KEY_TAB)
	verify(game.selected == 2, "select second musician")
	await shot("invite")
	await press(KEY_F9)
	verify(await until(func(): return game.active and not game.watching(), 4.), "mutual invitation")
	if failures:
		return
	for i in 2:
		p.bearing = [-.7480136752, -.8881055117][i]
		await click(true)
		p.manual_pull = true
		p.power = .52
		await create_timer(.25).timeout
		await shot("aim" + str(i))
		await click(false)
		verify(
			await until(func(): return game.shots == i * 2 + 1 and not game.pending, 3.),
			"shot acknowledged " + str(i)
		)
		verify(
			await until(func(): return game.watching() and p.drawing, 7.), "watch reply " + str(i)
		)
		await shot("reply" + str(i))
		verify(
			await until(func(): return game.shots == 2 * i + 2 and not p.rolling, 8.),
			"two strokes " + str(i)
		)
		print("RACK ", game.shots, " ", p.centres, " ", p.drops)
		verify(p.count == i * 2 + 2, "two more pocketed " + str(i))
		if failures:
			return
	verify(
		await until(
			func():
				return (
					FileAccess.file_exists(folder + "/clear2")
					and FileAccess.file_exists(folder + "/clear3")
				),
			3.
		),
		"partner and observer saw clear"
	)
	verify(demo.book.owns(42), "club reward")
	await shot("clear")
	await press(KEY_F9)
	verify(not game.active and p.centres == original, "restore practice")
	var earned = demo.book.earned
	demo.book.earned = 1
	mark("spectate")
	verify(await until(func(): return game.game_id == 2, 5.), "second rack on same server")
	await press(KEY_F9)
	verify(game.view_only and game.active and game.watching(), "join rail")
	await click(true)
	await click(false)
	verify(game.shots == 0 and not game.pending, "spectator cannot strike")
	mark("shoot")
	verify(
		await until(func(): return game.shots == 1 and not p.rolling and p.count == 1, 7.),
		"observe real pot"
	)
	await shot("watch")
	verify(
		await until(func(): return game.shots == 4 and not p.rolling and p.count == 4, 20.),
		"spectate the whole rack"
	)
	await create_timer(.45).timeout
	verify(not demo.book.owns(42), "spectators receive no player reward")
	demo.book.earned = earned
	mark("depart")
	verify(
		await until(func(): return not game.active and p.centres == original, 4.),
		"departure releases table"
	)
	p.put_down()
	verify(demo.player.is_physics_processing() and jam.seat == 1, "still at club")


func click(down):
	var e = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	Input.parse_input_event(e)
	await create_timer(.15).timeout
