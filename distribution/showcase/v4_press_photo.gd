extends "v4_walk.gd"
## A second eye on the solo player's World3D. Each print and master share
## one readback. --posed also photographs the actual actor on two portrait
## marks. Restore the live position and label those frames in the receipt.
var eye: SubViewport
var lens: Camera3D
var castings
var plates := []


func run():
	create_timer(600.).timeout.connect(_timeout)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.get("ready_for_input") == true, 480.), "playbill")
	if not failures:
		await press(KEY_1)
		verify(demo.table.mode == Table.SOLO and not demo.bill.menu, "solo")
		demo._finish_roof(false)
		await create_timer(8.).timeout
		var road = demo.street_scene
		road.house.next_practice = 99999.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_time(21, 0)
		await place(road.bar, Vector3(4.875,.11,27.), Vector3(4.875,1.55,29.))
		if not demo.bar_scene:
			road._enter()
		verify(await until(_bar_open, 12.), "Harukiya open")
	if not failures:
		castings = demo.orchestra.neighbours
		_install()
		_time(21, 0)
		await _scout(13, "Rafe Splice", [
			["rafe-1-low", Vector3(1.54,.41,-.57), .87, 66.],
			["rafe-2-counter", Vector3(1.96,1.28,1.03), 1.04, 51.],
			["rafe-3-portrait", Vector3(1.43,1.17,.31), 1.23, 43.],
			["rafe-4-room", Vector3(2.86,1.39,-1.48), .98, 47.],
			["rafe-5-shim", Vector3(.81,1.35,1.21), 1.25, 46.],
			["rafe-6-stairs", Vector3(1.45,1.9,2.07), 1.15, 46.],
			["rafe-7-landing", Vector3(1.03,1.58,-2.01), 1.12, 53.],
			["rafe-8-wing", Vector3(.35,1.07,2.65), .98, 50.],
			["rafe-9-high", Vector3(2.05,2.4,1.05), 1.19, 43.],
			["rafe-10-near", Vector3(1.02,1.66,.69), 1.34, 40.],
			["rafe-11-across", Vector3(1.6,1.78,2.84), 1.04, 41.],
			["rafe-12-eye", Vector3(1.26,1.54,1.61), 1.35, 32.]
		])
		if not failures and "--posed" in OS.get_cmdline_user_args():
			await _portrait()
		if not failures and "--orlo" in OS.get_cmdline_user_args():
			_time(6, 30)
			demo.bar_scene.post.visit_arcade(true)
			verify(await until(func(): return demo.district() == "arcade", 12.), "Arcade open")
			if not failures:
				var hall = demo.bar_scene.post.encore
				await place(hall, Vector3(14.5,.06,55.2), Vector3(7.,1.25,55.9))
				_time(6, 30)
				lens.environment = demo.player.camera.environment
				await _scout(16, "Orlo Ream", [
					["orlo-1-stand", Vector3(2.67,1.29,-.82), 1.04, 48.],
					["orlo-3-scraps", Vector3(2.87,1.34,.11), 1., 46.],
					["orlo-2-paper", Vector3(1.82,.96,.53), 1.13, 57.]
				])
		eye.queue_free()
	_receipt()
	quit(1 if failures else 0)


func _portrait():
	# A studio sitting on this test's private stage. No save or gameplay changes.
	var actor = castings.actors[13].node
	var home = actor.get_parent()
	var natural = actor.transform
	actor.position = Vector3(-3.74, -2.8, 31.66)
	await place(home, Vector3(-1.89, -2.7, 32.57), actor.position + Vector3.UP)
	await _scout(13, "Rafe Splice", [
		["posed-1-counter", Vector3(1.96, 1.32, .58), .96, 52.],
		["posed-2-eyeline", Vector3(2.41, 1.16, 1.38), .93, 45.],
		["posed-3-stool", Vector3(1.16, .79, 1.72), .92, 56.],
		["posed-4-high", Vector3(2.2, 1.85, .65), 1., 50.],
		["posed-5-detail", Vector3(1.35, 1.22, .6), 1.25, 43.]
	])
	actor.position = Vector3(.73, -2.8, 31.56)
	await place(home, Vector3(-1.5, -2.7, 32.25), actor.position + Vector3.UP)
	await _scout(13, "Rafe Splice", [
		["posed-6-last", Vector3(-2.04, 1.3, .67), .99, 53.],
		["posed-7-seat", Vector3(-2.60, 1.1, 1.61), .91, 42.],
		["posed-8-lamp", Vector3(-1.55, 1.51, 1.52), .96, 57.],
		["posed-9-profile", Vector3(-1.61, 1.48, .29), 1.21, 51.]
	])
	actor.transform = natural
	verify(actor.transform == natural, "portrait sitting ended at original mark")


func _bar_open():
	return demo.district() == "bar" and demo.bar_scene and demo.bar_scene.post.can_start_song()


func _time(hour, minute):
	demo.preview_clock.seek(4. * 1440. + hour * 60. + minute)
	demo.refresh_weather()


func _install():
	eye = SubViewport.new()
	eye.size = Vector2i(1920, 1440)
	eye.render_target_update_mode = SubViewport.UPDATE_DISABLED
	eye.world_3d = demo.player.get_world_3d()
	root.add_child(eye)
	lens = Camera3D.new()
	eye.add_child(lens)
	lens.near = .035
	lens.far = 100.
	lens.current = true
	lens.environment = demo.player.camera.environment
	lens.cull_mask = demo.bar_scene.director.cull_mask
	lens.set_cull_mask_value(19, false)


func _present(i):
	if not castings.actors.has(i):
		return false
	var a = castings.actors[i]
	return is_instance_valid(a.node) and not a.travelling and a.draw.is_visible_in_tree()


func _scout(i, who, views):
	await create_timer(.65).timeout
	verify(await until(func(): return _present(i), 6.), who + " on the floor")
	if not _present(i):
		return
	var actor = castings.actors[i].node
	verify(actor.get_meta("neighbour") == who, who + " real casting")
	var home = actor.get_parent()
	var start = actor.position
	for view in views:
		if view[0] == "orlo-3-scraps":
			castings.call_on(i)
			await create_timer(.64).timeout
		lens.global_position = home.to_global(start + view[1])
		lens.look_at(home.to_global(start + Vector3.UP * view[2]))
		lens.fov = view[3]
		lens.reset_physics_interpolation()
		eye.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for frame in 3:
			await RenderingServer.frame_post_draw
		eye.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var name = view[0]
		var date = demo.preview_clock.local_datetime()
		verify(_present(i) and actor.position.is_equal_approx(start), name + " still on mark")
		verify(date.year == 1928 and date.month == 11 and date.day == 14
			and date.hour == (21 if i == 13 else 6)
			and date.minute == (0 if i == 13 else 30), name + " date and time")
		var image = eye.get_texture().get_image()
		var path = folder + "/" + name
		verify(image.save_png(path + ".png") == OK, name + " source")
		image.convert(Image.FORMAT_RGB8)
		image.adjust_bcs(1., 1.08, 0.)
		verify(image.save_png(path + "-print.png") == OK, name + " print")
		image.resize(512, 384, Image.INTERPOLATE_LANCZOS)
		image.save_png(path + "-proof.png")
		plates.append({"name":name, "posed":name.begins_with("posed-"), "resident":who,
			"index":i, "date":date,
			"mark":str(start), "lens_local":str(start + view[1]), "aim_height":view[2],
			"vertical_fov":view[3], "source_sha256":FileAccess.get_sha256(path + ".png")})


func _timeout():
	verify(false, "photo scout timeout")
	_receipt()
	quit(3)


func _receipt():
	var report = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	report.store_string(JSON.stringify({"schema_version":2, "kind":"runtime_contract",
		"selector":"v4", "suite":"v4_press_photo", "production_runtime":false,
		"scope":"Solo editorial stills, visual review required", "checks":checks,
		"plates":plates, "status":"FAIL" if failures else "PASS"}, "  "))
	report.close()
