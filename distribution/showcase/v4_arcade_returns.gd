extends "v4_kerb.gd"
## Survey the solid returns that face the avenue and the eastern arcade approach.


func run():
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
	var w = demo.street_scene.house.exterior
	var hall = demo.world.passage_region
	print(
		"FRONT offset ",
		w.to_local(hall.global_position),
		" basis ",
		w.global_basis.inverse() * hall.global_basis
	)
	for x in [1.5, 5., 9., 16.9, 17.45, 18., 20., 22., 24., 26., 26.7, 27.]:
		var p = Vector3(x, 1.4, 23.)
		var hit = w.trace(p, p + Vector3.BACK * 10.)
		if hit:
			print(
				"RETURN ",
				x,
				" ",
				hall.to_local(w.to_global(hit.position)),
				" ",
				hit.normal,
				" ",
				hit.collider.get_parent().name
			)
	for y in [.25, 2., 3.1, 3.8, 4.1, 4.55, 5., 5.75]:
		var p = Vector3(22., y, 23.)
		var hit = w.trace(p, p + Vector3.BACK * 9.)
		if hit:
			print(
				"HEIGHT ",
				y,
				" ",
				hall.to_local(w.to_global(hit.position)),
				" ",
				hit.collider.get_parent().name
			)
	for title in ["PHOTO SUPPLIES", "GLASS PLATES"]:
		var found = false
		for item in w.get_children():
			if item is Label3D and item.text == title and absf(item.position.z - 28.70) < .02:
				found = true
		verify(found, "street plate " + title)
	for poi in [
		["camera", 23.765, 24., 23.765, 28.805],
		["negative", 19.105, 25., 19.105, 28.805],
		["arcade", 22., 16., 22., 28.],
		["lane", 22., 21., 22., 28.],
		["glass", 22., 22., 17., 22.],
		["corner", 29., 23., 25., 27.],
		["behind", 29., 32., 26., 33.],
		["west", 7., 22., 7., 29.]
	]:
		var ground = w.blocks.ground(Vector3(poi[1], 0., poi[2]))
		if not ground:
			continue
		await place(w, ground.position + Vector3.UP * .02, Vector3(poi[3], 1.71, poi[4]))
		print("PHOTO ", poi[0], " ", w.to_local(demo.player.global_position), " ", demo.district())
		await shot(poi[0])
	await start_at(w, Vector2(22., 16.), Vector2(22., 25.), "entry")
	await leg(w, Vector2(22., 26.))
	await shot("close")
	await leg(w, Vector2(28., 26.))
	await shot("turn")
	await leg(w, Vector2(28., 32.))
	await shot("returnWall")
	_save_checks()
	quit(failures)


func _save_checks():
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var report = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_arcade_returns",
		"scope": "Solo Photo Supplies forecourt and walk around the eastern corner",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"samples": samples,
		"status": "PASS" if not failures else "FAIL"
	}
	f.store_string(JSON.stringify(report, "  "))
	f.close()
