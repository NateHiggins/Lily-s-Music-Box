extends "v4_walk.gd"


func mark(key, value = "1"):
	var file = FileAccess.open(folder + "/" + key, FileAccess.WRITE)
	file.store_string(value)
	file.close()


func enter(key):
	await press(KEY_6)
	demo.bill.address = "127.0.0.1"
	await press(KEY_ENTER)
	demo.bill.code = FileAccess.get_file_as_string(folder + "/" + key)
	await press(KEY_ENTER)
	return await until(func(): return demo.stand.jam.seat == 1, 5.)


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	var seeded = FileAccess.file_exists(folder + "/three")
	if seeded:
		if (
			FileAccess.file_exists("user://v4_house.key")
			or not FileAccess.file_exists(folder + "/seed")
		):
			mark("end")
			quit(9)
			return
		var f = FileAccess.open("user://v4_house.key", FileAccess.WRITE)
		f.store_buffer(FileAccess.get_file_as_bytes(folder + "/seed"))
		f.close()
	verify(not demo.book.owns(43) and not demo.book.owns(44), "locked before joining")
	verify(await enter("invite"), "first club seat")
	if not failures:
		verify(demo.book.owns(43) == seeded and not demo.book.owns(44), "prior issues restored")
		await report()
		if not failures:
			await rewards(seeded)
	mark("end")
	_save_checks()
	quit(failures)


func report():
	var b = demo.stand
	var jam = b.jam
	demo._finish_roof(false)
	await create_timer(6.).timeout
	var street = demo.street_scene
	street.house.next_practice = 99999.
	var spot = demo.player.global_transform
	var at = spot.origin
	mark("ready", JSON.stringify([at.x, at.y, at.z]))
	verify(await until(func(): return b.actors.has(2), 7.), "critic on street")
	await press(KEY_BRACKETLEFT)
	await press(KEY_J)
	verify(
		await until(func(): return jam.kind == jam.PRESS and jam.gift_item == 4, 5.),
		"bar story filed"
	)
	await shot("assignment")
	if failures:
		return
	await place(street.bar, street.gateway + Vector3.UP * .08, street.gateway + Vector3(0, 1.4, 5))
	if not demo.bar_scene:
		street._enter()
	verify(await until(func(): return jam.where == "arcade", 6.), "in arcade")
	await create_timer(1.).timeout
	await shot("arcade")
	await press(KEY_K)
	verify(await until(func(): return jam.gift_item == 6, 3.), "file penny revolt")
	if failures:
		return
	demo.bar_scene.post.encore.leave(true)
	verify(await until(func(): return jam.where == "street", 6.), "back outside")
	await create_timer(1.).timeout
	demo.player.global_transform = spot
	verify(await until(func(): return b.actors.has(2), 5.), "rendezvous")
	await create_timer(.45).timeout
	await press(KEY_J)
	verify(
		await until(func(): return jam.coins == 6 and jam.edition == 6 and jam.direction == 0, 3.),
		"both stories printed"
	)
	verify(
		await until(func(): return FileAccess.file_exists(folder + "/paid"), 3.),
		"other reporter paid"
	)
	await shot("paper")
	await press(KEY_K)
	verify(jam.paper_until < jam.age, "fold")
	await press(KEY_K)
	verify(jam.paper_until > jam.age and paused, "reopen")
	await press(KEY_K)
	verify(not paused and jam.paper_until < jam.age, "return to street")
	if not b.selected:
		await press(KEY_BRACKETLEFT)
	verify(b.selected == 2, "reselect critic after splitting up")
	await press(KEY_J)
	verify(
		(
			await until(func(): return jam.notice.contains("cooling"), 2.)
			and jam.coins == 6
			and not jam.direction
		),
		"cannot double collect"
	)
	await shot("cooldown")


func rewards(seeded):
	var jam = demo.stand.jam
	verify(demo.book.owns(43) and demo.book.owns(44) == seeded, "press rewards")
	verify(jam.archive == (15 if seeded else 2), "personal collection")
	if seeded:
		await press(KEY_PERIOD)
		verify(jam.reading == 10, "turn to old issue")
		await shot("back_issue")
		await press(KEY_PERIOD)
		verify(jam.reading == 5, "wrap round")
		await press(KEY_COMMA)
		verify(jam.reading == 10 and jam.edition == 9, "original preserved")
	await press(KEY_F5)
	var room = demo.atelier
	verify(room.visible, "enter casting room")
	if not room.visible:
		return
	room.look[0] = 0
	await press(KEY_LEFT)
	verify(room.look[0] == 44, "preview gazette")
	await shot("gazette")
	if not seeded:
		await press(KEY_ENTER)
		verify(room.visible and not demo.book.owns(44), "cannot wear incomplete set")
		await press(KEY_LEFT)
		await shot("inkpot")
	await press(KEY_ENTER)
	var expected = 44 if seeded else 43
	verify(not room.visible and demo.book.outfit[0] == expected, "wear reward")
	verify(
		await until(func(): return FileAccess.file_exists(folder + "/costume_seen"), 4.),
		"partner sees form"
	)
	var restored = preload("res://showcase/v4/closet.gd").new()
	restored.load_profile()
	verify(restored.outfit == demo.book.outfit and restored.owns(44) == seeded, "saved costume")
