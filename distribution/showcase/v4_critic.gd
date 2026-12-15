extends "v4_edition.gd"


func report():
	var b = demo.stand
	var jam = b.jam
	demo._finish_roof(false)
	await create_timer(6.).timeout
	var street = demo.street_scene
	street.house.next_practice = 99999.
	var spot = demo.player.global_transform
	var at = spot.origin
	mark("critic")
	mark("ready", JSON.stringify([at.x, at.y, at.z]))
	verify(
		await until(func(): return jam.kind == jam.PITCH and jam.direction == 2, 7.),
		"receive assignment"
	)
	await shot("offer")
	await press(KEY_Y)
	verify(
		await until(func(): return jam.kind == jam.PRESS and jam.gift_item == 1, 5.), "clocks filed"
	)
	if failures:
		return
	await place(street.bar, Vector3(4.875, .11, 27.), Vector3(4.875, 1.55, 29.))
	if not demo.bar_scene:
		street._enter()
	verify(await until(func(): return jam.where == "bar", 6.), "in Harukiya")
	await create_timer(1.).timeout
	await shot("review")
	await press(KEY_K)
	verify(await until(func(): return jam.gift_item == 9, 3.), "dancing tables filed")
	if failures:
		return
	demo.return_to_street(true)
	verify(await until(func(): return jam.where == "street", 6.), "return to street")
	await create_timer(1.).timeout
	demo.player.global_transform = spot
	verify(await until(func(): return b.actors.has(2), 5.), "meet editor")
	await create_timer(.45).timeout
	await press(KEY_J)
	verify(
		await until(func(): return jam.coins == 6 and jam.edition == 9 and not jam.direction, 3.),
		"critic prints"
	)
	verify(await until(func(): return FileAccess.file_exists(folder + "/paid"), 3.), "editor paid")
	await shot("paper")
