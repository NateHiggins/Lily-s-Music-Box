extends "v4_city_pair.gd"
## Start outside hardware. Walk from the passage to the dies, then stage each visit to 4B.
var a
var b


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await boot(demo, "Moon"):
		finish()
		return
	await press(KEY_1)
	panel.size = Vector2i(1280, 720)
	panel.own_world_3d = true
	panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	panel.handle_input_locally = true
	root.add_child(panel)
	# Loading after startup is essential for GameBoot and the campaign autoloads.
	var second = load(folder + "/v4_second_city.gd")
	if not second or not second.can_instantiate():
		verify(false, "second player script")
		finish()
		return
	sun = second.new()
	sun.host_city = demo
	sun.book.file = "user://sun_closet.cfg"
	sun.table.save_path = guest_file
	sun.calls_path = "user://sun_calls.cfg"
	sun.neighbourhood_path = "user://sun_neighbourhood.json"
	panel.add_child(sun)
	if not await boot(sun, "Sun"):
		finish()
		return
	await process_frame
	sun.bill.menu = false
	verify(demo.world.get_world_3d() != sun.world.get_world_3d(), "distinct physics worlds")
	verify(root.get_camera_3d() == demo.player.camera and panel.get_camera_3d() == sun.player.camera, "separate cameras")
	sun.enamel_path = "user://sun_enamel.cfg"
	for city in [demo, sun]:
		city._finish_roof(false)
		verify(await until(func(): return city.street_scene and city.street_scene.phase == city.street_scene.Phase.WALK, 21.), "roof landing")
		city.street_scene.house.next_practice = 99999.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await printing()
	demo.stand.clear()
	sun.stand.clear()
	panel.queue_free()
	await process_frame
	await process_frame
	finish()


func sign_in(city):
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	var band = city.stand
	verify(band.begin(city, false, "127.0.0.1", code, 29442, "*", true) == OK, "join club")
	if city == sun:
		band.jam.key_file = "user://sun_club_house.key"
	var live = await until(func(): return band.jam.seat > 0, 8.)
	verify(live, "club seat")
	return live


func reach(city, hall, point):
	var p = city.player
	var at = hall.to_local(p.global_position)
	for i in 240:
		at = hall.to_local(p.global_position)
		var v = Vector3(point.x - at.x, 0, point.y - at.z)
		if v.length() < .12:
			break
		p.autopilot = hall.global_basis * v.normalized()
		await physics_frame
	p.autopilot = Vector3.ZERO
	await create_timer(.28).timeout
	at = hall.to_local(p.global_position)
	print("WALK TO ", point, " ENDED AT ", at)
	verify(Vector2(at.x, at.z).distance_to(point) < .43, "walked to " + str(point))


func approach(city):
	var hall = city.parked_bar.post.resident_hall
	var row = hall.shops
	var frame = hall.global_transform.affine_inverse() * row.doors[9].global_transform
	var centre = frame * Vector3.RIGHT
	locate(city, hall, centre + frame.basis.z * 1.18 + Vector3.UP * .06)
	await create_timer(.56).timeout
	look_from(city, hall.to_global(centre - frame.basis.z * 2. + Vector3.UP * 1.55))
	var ok = await until(func(): return city.district() == "arcade" and row.press, 5.)
	verify(ok, "arcade recognises press")
	if not ok:
		return null
	print("ENTRY ", centre, " PRESS ", row.press.global_position)
	await reach(city, hall, Vector2(centre.x, 62.13))
	await reach(city, hall, Vector2(centre.x, 63.03))
	verify(row.last_room == 9, "walked through shop door")
	look_from(city, row.press.to_global(Vector3(0, 1.43, .2)))
	if city == demo:
		await create_timer(.45).timeout
		await shot("approach")
	var mark = Vector2(12.27, 63.01 if city == demo else 62.43)
	await reach(city, hall, mark)
	if hall.to_local(city.player.global_position).x > 12.74:
		verify(false, "glass rack does not block the workbench")
		await create_timer(.43).timeout
	look_from(city, row.press.to_global(Vector3(0, 1.47, .18)))
	verify(row.press.near, "press in reach")
	return row.press


func point(city, machine, k):
	look_from(city, machine.to_global(machine.targets[k]))
	var ok = await until(func(): return machine.feeling == k and not machine.moving(), 2.)
	verify(ok, "aim control " + str(k))
	if not ok:
		print("AIM ", k, " actual ", machine.feeling, " position ", machine.to_local(city.player.camera.global_position), " district ", city.district(), " hint ", machine.hint)
	return ok


func stroke(city, machine, k):
	if not await point(city, machine, k):
		return false
	await tap(city.get_viewport(), KEY_E)
	var ok = machine.last == k and machine.age < 1.35
	if k == 1 and city == demo:
		await shot("touch")
	verify(ok, "glove at " + str(k))
	await create_timer(.24).timeout
	return ok


func commission_at(city, machine):
	if not await stroke(city, machine, 3):
		return false
	verify(machine.armed > 0., "first stroke only arms press")
	return await stroke(city, machine, 3)


func enter_flat(city):
	var house = city.street_scene.house
	if city.district() == "arcade":
		await tap(city.get_viewport(), KEY_Q)
		verify(await until(func(): return city.district() == "street", 3.), "left for the street")
	house.enter(true)
	await create_timer(.54).timeout
	locate(city, house, Vector3(2.52 if city == demo else 2.06, 10.29, -4.4 if city == demo else -5.44))
	await create_timer(.36).timeout
	look_from(city, house.to_global(Vector3(.21, 11.77, -4.39)))


func showing(city, code):
	return is_instance_valid(city.house_sign) and city.house_sign._code == code and city.house_sign.is_visible_in_tree()


func printing():
	var press_a = await approach(demo)
	if not press_a:
		return
	await shot("workbench")
	look_from(demo, press_a.get_parent().to_global(Vector3(15.51, 1.56, 65.05)))
	await create_timer(.41).timeout
	await shot("stock")
	look_from(demo, press_a.get_parent().to_global(Vector3(17.9, 1.51, 62.76)))
	await create_timer(.41).timeout
	await shot("hardware")
	var money = demo.errands.pennies
	await stroke(demo, press_a, 0)
	await stroke(demo, press_a, 1)
	await stroke(demo, press_a, 2)
	verify(press_a.design == 74 and demo.errands.pennies == money, "three dies are independent and free")
	await stroke(demo, press_a, 3)
	await point(demo, press_a, 0)
	verify(press_a.armed == 0. and demo.errands.pennies == money, "look away cancels payment")
	if not await commission_at(demo, press_a):
		return
	verify(demo.errands.pennies == money - 1 and demo.private_plate() == 74, "charged once to personal purse")
	demo.personal_sign = -1
	verify(demo.private_plate() == 74 and not sun.private_plate(), "local profile reload and isolation")
	await stroke(demo, press_a, 3)
	verify(demo.errands.pennies == money - 1 and not press_a.armed, "no duplicate stamp")
	await enter_flat(demo)
	verify(showing(demo, 74), "personal plate in 4B")
	await shot("private")
	var home = demo.street_scene.house
	home.exit_house()
	await create_timer(.63).timeout
	if not await sign_in(demo) or not await sign_in(sun):
		return
	var a = demo.stand.jam
	var b = sun.stand.jam
	await north_court(a, b)
	press_a = await approach(demo)
	var press_b = await approach(sun)
	if not press_a or not press_b:
		return
	var ok = await until(func(): return a.plate_ready and b.plate_ready, 4.)
	verify(ok and not a.plate and not b.plate, "new owners start without local designs")
	print("READY ", a.message, " ", b.message, " ", a.here, " ", b.here)
	await together("shop")
	if not ok:
		return
	await stroke(demo, press_a, 7)
	await stroke(demo, press_a, 0)
	var mine = press_a.design
	if not await commission_at(demo, press_a):
		return
	ok = await until(func(): return a.plate == mine and a.coins == 3, 3.)
	verify(ok and b.coins == 4 and b.samples.is_empty(), "club receipt private by default")
	if not ok:
		print("RECEIPT ", a.plate, " ", a.coins, " ", a.press_status, " ", a.notice)
		return
	await stroke(demo, press_a, 4)
	ok = await until(func(): return a.pinned and b.samples.get(a.seat) == mine and press_b.makers.has(a.seat), 3.)
	verify(ok, "live rail shares exact sample")
	if not ok:
		return
	var slot = press_b.makers.find(a.seat) + 5
	await point(sun, press_b, slot)
	await together("rail")
	await stroke(sun, press_b, slot)
	verify(press_b.design == mine and not b.plate and b.coins == 4, "borrow a pattern for free")
	await stroke(sun, press_b, 2)
	var theirs = press_b.design
	await commission_at(sun, press_b)
	verify(await until(func(): return b.plate == theirs and b.coins == 3, 3.), "customised second plate")
	verify(theirs != mine and a.plate == mine and a.coins == 3, "separate collections")
	await together("proof")
	await stroke(demo, press_a, 4)
	verify(await until(func(): return not a.pinned and not b.samples.has(a.seat) and not press_b.makers.has(a.seat), 3.), "unpin restores house samples")
	await stroke(sun, press_b, 4)
	verify(await until(func(): return b.pinned and a.samples.get(b.seat) == theirs, 3.), "other worker shares")
	await enter_flat(sun)
	verify(await until(func(): return a.samples.is_empty() and showing(sun, theirs), 4.), "leaving clears rail and installs personal club plate")
	await enter_flat(demo)
	verify(await until(func(): return showing(demo, mine), 4.), "maker plate installed")
	await together("rooms")
	sun.stand.clear()
	await create_timer(.8).timeout
	if not await sign_in(sun):
		return
	b = sun.stand.jam
	verify(await until(func(): return b.coins == 3 and b.room_plate == theirs and showing(sun, theirs), 4.), "club key restores stamp after reconnect")
	verify(demo.private_plate() == 74 and demo.errands.pennies == money - 1 and not sun.private_plate(), "solo plate and purse unchanged")
	# A visitor sees the host's sign only after both have reached 4B.
	sun.street_scene.house.exit_house()
	demo.street_scene.house.exit_house()
	for city in [demo, sun]:
		var gate = city.street_scene.house.gate
		city.player.global_position = gate + Vector3(-.72 if city == demo else .72, .08, 2.14)
		city.player.velocity = Vector3.ZERO
		city.player.reset_physics_interpolation()
	await face_each_other()
	ok = await until(func(): return demo.stand.nearby.has(b.seat) and sun.stand.nearby.has(a.seat), 5.)
	print("MEETING ", a.where, " ", b.where, " ", a.here, " ", b.here)
	verify(ok, "meet in the street after reconnect")
	if not ok:
		return
	await tap(root, KEY_BRACKETLEFT)
	verify(demo.stand.selected == b.seat, "visitor selected")
	await tap(root, KEY_V)
	ok = await until(func(): return b.kind == b.INVITE and a.kind == a.INVITE, 4.)
	verify(ok, "offer 4B visit")
	if not ok:
		return
	await tap(panel, KEY_Y)
	ok = await until(func(): return b.kind == b.VISIT and a.kind == a.VISIT, 4.)
	verify(ok, "accept 4B visit")
	if not ok:
		return
	await enter_flat(sun)
	verify(await until(func(): return showing(sun, theirs), 3.) and not b.shared, "visitor sees own plate while alone")
	await enter_flat(demo)
	verify(await until(func(): return a.shared and b.shared and showing(sun, mine) and showing(demo, mine), 4.), "host plate visible during mutual visit")
	await together("visit")
	await tap(panel, KEY_N)
	verify(await until(func(): return not a.kind and not b.kind and showing(sun, theirs), 4.), "personal sign returns after visit")
	await tap(root, KEY_F4)
	await tap(root, KEY_1)
	verify(await until(func(): return not demo.stand.dedicated and showing(demo, 74), 4.), "return to solo restores personal sign")
	await together("return")


func north_court(maker, listener):
	var first = demo.street_scene.songpost.stage
	var second = sun.street_scene.songpost.stage
	for city in [demo, sun]:
		var w = city.street_scene.house.exterior
		var at = Vector3(49., .28, -139.) if city == demo else Vector3(57.1, .07, -139.)
		locate(city, w, at)
	await face_each_other()
	var live = await until(func(): return first.stage and listener.post.audience and sun.stand.nearby.has(maker.seat), 5.)
	verify(live and not first.tune and not second.tune, "North Court audience silent by default")
	if not live:
		return
	await tap(root, KEY_E)
	var start = await until(func(): return first.step >= 0 and second.step >= 0, 2.)
	verify(start and listener.post.artist == maker.seat, "both cities hear the same performer")
	if not start:
		return
	verify(first.current == second.current and first.tune == second.tune and absi(first.step - second.step) <= 1, "same arrangement and downbeat")
	await together("recital")
	sun.stand.selected = maker.seat
	sun.stand.toggle_mute()
	await create_timer(.22).timeout
	verify(not second.tune and second.shell._hit == -1 and first.tune, "personal mute stops sound and lights for the listener")
	sun.stand.toggle_mute()
	sun.stand.selected = 0
	var joined = await until(func(): return second.step >= 8 and first.step >= 8, 2.6)
	verify(joined and absi(first.step - second.step) <= 1, "listener rejoins the answer on time")
	await together("reply")
	verify(await until(func(): return not first.tune and not second.tune, 3.), "two players finish without looping")
	verify(maker.coins == 4 and listener.coins == 4, "no admission fee")


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_enamel",
				"scope": "Two rendered V4 cities and two TCP seats in one QA process, separate loopback club",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path), "pair": FileAccess.get_sha256(folder + "/v4_city_pair.gd"), "second": FileAccess.get_sha256(folder + "/v4_second_city.gd")},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()
