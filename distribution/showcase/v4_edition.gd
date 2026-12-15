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
		await report()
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
	verify(jam.paper_until > jam.age, "reopen")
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
