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
	verify(await enter("invite"), "first club seat")
	if not failures:
		await duet()
	mark("end")
	_save_checks()
	quit(failures)


func duet():
	var b = demo.stand
	var jam = b.jam
	var base = demo.player.global_transform
	var at = base * Vector3(1.25, 0, -3.4)
	mark("spot", JSON.stringify([at.x, at.y, at.z, base.basis.get_euler().y + PI]))
	verify(await until(func(): return b.actors.has(2), 6.), "independent guest on roof")
	if failures:
		return
	verify(jam.roster[2][4][0] == 41 and jam.roster[2][5] == 85, "projector and alternating notes")
	for k in [KEY_2, KEY_4, KEY_6, KEY_8]:
		await press(k)
	verify(FileAccess.file_exists(folder + "/heard"), "guest heard my part")
	await press(KEY_F9)
	await create_timer(2.4).timeout
	verify(jam.offer and not jam.record, "no recording without guest consent")
	await shot("offer")
	await press(KEY_F9)
	mark("agree")
	await create_timer(2.5).timeout
	verify(not jam.offer and not jam.record, "cancel before other player accepts")
	await press(KEY_F9)
	verify(
		await until(func(): return jam.record == 1 and jam.count == 1, 7.),
		"disc survives guest exit"
	)
	verify(
		(
			FileAccess.file_exists(folder + "/recorded")
			and jam.tracks == PackedByteArray([170, 85, 0, 0, 0, 0, 0, 0])
		),
		"both parts recorded"
	)
	await press(KEY_0)
	await press(KEY_F10)
	var before = b.played
	await create_timer(2.3).timeout
	verify(jam.playback and b.played >= before + 8, "listen to disc alone")
	await shot("solo")
	await press(KEY_F4)
	await press(KEY_0)
	mark("restart")
	verify(
		await until(func(): return FileAccess.file_exists(folder + "/reopened"), 6.),
		"server restarted"
	)
	await press(KEY_F4)
	verify(await enter("reopened"), "return to club")
	verify(
		b.jam.record == 1 and b.jam.tracks == PackedByteArray([170, 85, 0, 0, 0, 0, 0, 0]),
		"venue record persisted"
	)
	await press(KEY_F10)
	demo._finish_roof(false)
	await create_timer(5.).timeout
	verify(
		not b.jam.playback and not b.jam.record and b.jam.where == "street", "record stays on roof"
	)
	await press(KEY_F4)
	await press(KEY_1)
	verify(not b.jam.net and demo.table.mode == 1, "back to solo")
