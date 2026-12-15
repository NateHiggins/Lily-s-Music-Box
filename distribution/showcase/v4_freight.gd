extends "v4_city_pair.gd"
## Stage the first doorway and bench approaches. The porter walks the route.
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
	for city in [demo, sun]:
		city._finish_roof(false)
		var walking = await until(func(): return city.street_scene and city.street_scene.phase == city.street_scene.Phase.WALK, 20.)
		verify(walking, "rebound finished before staging")
		await create_timer(.43).timeout
		city.street_scene.house.next_practice = 99999.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	for city in [demo, sun]:
		verify(city.stand.begin(city, false, "127.0.0.1", code, 29442, "*", true) == OK, "dial dedicated club")
		if city == sun:
			sun.stand.jam.key_file = "user://sun_club_house.key"
	a = demo.stand.jam
	b = sun.stand.jam
	var live = await until(func(): return a.seat > 0 and b.seat > 0 and a.seat != b.seat, 8.)
	verify(live, "two different club seats")
	if live:
		await night()
	demo.stand.clear()
	sun.stand.clear()
	panel.queue_free()
	await process_frame
	await process_frame
	finish()


func stop(city, hall):
	for site in city.street_scene.house.exterior.calls.sites:
		if site.get("hall") == hall:
			return site


func enter_hall(city, hall, stage):
	var w = city.street_scene.house.exterior
	var c = w.calls
	var site = stop(city, hall)
	if stage:
		locate(city, w, site.base * Vector3(0, .08, 1.55))
		await create_timer(.38).timeout
	look_from(city, w.to_global(site.base * Vector3(0, 1.5, 0)))
	var ready = await until(func(): return c.nearby == site and c.lock <= 0., 3.)
	if not ready:
		print("DOOR ", city.district(), " ", city.street_scene.phase, " ", w.to_local(city.player.global_position), " ", site.base, " ", c.trail, " ", c.lock)
		await together("door")
	verify(ready, "at " + hall)
	await tap(city.get_viewport(), KEY_E)
	var ok = await until(func(): return c.room and city.stand.jam.where == hall, 3.)
	verify(ok, "inside " + hall)
	return ok


func leave_hall(city):
	var c = city.street_scene.house.exterior.calls
	locate(city, c.room, Vector3(0, .06, 3.21))
	await create_timer(.29).timeout
	look_from(city, c.room.to_global(Vector3(0, 1.6, 5.)))
	verify(await until(func(): return c.focus == 4 and c.lock <= 0., 2.), "at exit")
	if city.stand.jam.kind == a.DISPATCH:
		await tap(city.get_viewport(), KEY_F4)
		await tap(city.get_viewport(), KEY_E)
		verify(city.bill.menu and c.room != null, "private table menu protects door")
		await tap(city.get_viewport(), KEY_F4)
	await tap(city.get_viewport(), KEY_E)
	var ok = await until(func(): return not c.room and city.stand.jam.where == "street", 3.)
	verify(ok, "returned to street")
	return ok


func night():
	var c = demo.street_scene.house.exterior.calls
	var d = sun.street_scene.house.exterior.calls
	var coins = [demo.errands.pennies, sun.errands.pennies]
	verify(a.coins == 4 and b.coins == 4 and not a.stamps and not b.stamps, "fresh club accounts")
	if not await enter_hall(demo, "conservatory", true):
		return
	if not await enter_hall(sun, "conservatory", true):
		return
	# Begin an ordinary shift out of order before accepting freight.
	var stem = d.room.marks[2]
	locate(sun, d.room, Vector3(signf(stem.x) * 1.47, .06, stem.z))
	await create_timer(.4).timeout
	look_from(sun, d.room.to_global(stem))
	verify(await until(func(): return d.focus == 2 and d.lock <= 0., 2.), "moonflower in reach")
	await tap(panel, KEY_E)
	var personal_order = d.room.order.duplicate()
	verify(d.progress == 1 and personal_order[0] == 2, "personal garden started")
	locate(demo, c.room, Vector3(-.81, .06, 1.75))
	locate(sun, d.room, Vector3(.81, .06, 1.75))
	await face_each_other()
	verify(await until(func(): return demo.stand.nearby.has(b.seat) and sun.stand.nearby.has(a.seat), 5.), "same room")
	await tap(root, KEY_BRACKETLEFT)
	verify(demo.stand.selected == b.seat, "picked partner")
	await rebound(root, KEY_J)
	verify(not a.kind and not b.kind, "walking cannot offer work")
	await tap(root, KEY_J)
	var ok = await until(func(): return a.kind == a.FREIGHT and b.kind == b.FREIGHT, 3.)
	for seat in [a, b]:
		print("OFFER ", seat.seat, " ", seat.where, " ", seat.notice, " ", seat.message, " ", seat.kind, " ", seat.muted, " ", seat.here)
	if not ok:
		await together("denied")
	verify(ok and a.direction == 1 and b.direction == 2, "consent pending")
	if not ok:
		return
	await together("offer")
	await rebound(panel, KEY_Y)
	verify(b.kind == b.FREIGHT, "walking cannot accept work")
	await tap(panel, KEY_Y)
	ok = await until(func(): return a.kind == a.DISPATCH and b.kind == b.DISPATCH, 3.)
	verify(ok and not a.working_porter() and b.working_porter(), "two duties accepted")
	if not ok:
		return
	verify(not a.shared and not b.shared and not a.dispatch(a.decor), "no work before both arrive")
	verify(not d.room.freight.active, "porter never sees a false garden signal")
	await rebound(root, KEY_N)
	verify(a.kind == a.DISPATCH, "walking cannot cancel work")
	if not await leave_hall(sun):
		return
	if not await crossing():
		return
	if not await enter_hall(sun, "luggage", false):
		return
	ok = await until(func(): return a.shared and b.shared and a.freight_turn() and c.room.freight.mine, 4.)
	verify(ok, "halls paired")
	if not ok:
		return
	var visited = []
	for i in 3:
		var k = a.decor
		visited.append(k)
		verify(k == b.decor and a.gift_item == i * 2 and b.gift_item == i * 2, "same order")
		for city in [demo, sun]:
			var r = city.street_scene.house.exterior.calls.room
			var m = r.marks[k]
			locate(city, r, Vector3(signf(m.x) * 1.47, .06, m.z))
		await create_timer(.42).timeout
		look_from(demo, c.room.to_global(c.room.marks[k]))
		look_from(sun, d.room.to_global(d.room.marks[k]))
		verify(await until(func(): return c.focus == k and d.focus == k and c.lock <= 0. and d.lock <= 0., 2.), "both facing consignment " + str(k))
		verify(c.room.freight.target == k and d.room.freight.target == k and c.room.freight.mine and not d.room.freight.mine, "gardener signal")
		await together("pick" + str(i))
		if not i:
			await tap(panel, KEY_E)
			verify(not a.gift_item and not b.gift_item and d.progress == 0, "porter cannot pack early or work a private ticket")
		await tap(root, KEY_E)
		ok = await until(func(): return b.freight_turn() and d.room.freight.mine and not c.room.freight.mine, 4.)
		verify(ok and b.gift_item == i * 2 + 1 and b.decor == k, "porter signal")
		if not ok:
			print("PICK ", a.where, " ", a.notice, " ", b.notice, " ", c.focus, " ", c.room.to_local(demo.player.global_position))
			return
		await together("pack" + str(i))
		await tap(panel, KEY_E)
		if i != 2:
			ok = await until(func(): return a.freight_turn() and c.room.freight.mine and a.ticket == b.ticket, 4.)
			verify(ok and a.coins == 4 and b.coins == 4, "advance without early pay")
			if not ok:
				return
	visited.sort()
	verify(visited == [0, 1, 2], "all three benches used")
	ok = await until(func(): return a.coins == 6 and b.coins == 6 and not a.kind and not b.kind, 4.)
	verify(ok and a.stamps == 128 and b.stamps == 128, "both workers paid and stamped")
	await together("pay")
	verify(not c.room.freight.active and not d.room.freight.active, "both signals stowed")
	verify(coins == [demo.errands.pennies, sun.errands.pennies], "personal money preserved")
	verify(not c.progress and not d.progress and not c.letter_to and not d.letter_to, "personal post and tickets unchanged")
	for city in [demo, sun]:
		if not await leave_hall(city):
			return
		var h = city.street_scene.house
		verify(not h.exterior.calls.guide.freight_stop, "no work route after pay")
		if city == sun:
			if not await enter_hall(sun, "conservatory", true):
				return
			verify(d.progress == 1 and d.room.order == personal_order, "guest resumes interrupted private order")
			if not await leave_hall(sun):
				return
		h.enter(true)
		locate(city, h, Vector3(2.1, 3 * h.H + .06, -3.18))
		await create_timer(.65).timeout
		look_from(city, city.keepsake.global_position)
		verify(city.keepsake.freight_badge != null and city.keepsake.freight_badge.is_visible_in_tree(), "flower in 4B")
	await together("medal")


func rebound(view, key):
	var binding = InputEventKey.new()
	binding.physical_keycode = key
	InputMap.action_add_event("move_right", binding)
	await tap(view, key)
	InputMap.action_erase_event("move_right", binding)


func crossing():
	var w = sun.street_scene.house.exterior
	var g = w.calls.guide
	var ready = await until(func(): return g.freight_stop and g.freight_stop.hall == "luggage" and g.ready_path and g.visible, 6.)
	verify(ready, "guided to luggage")
	if not ready:
		return false
	var p = sun.player
	var last = w.to_local(p.global_position)
	var checkpoint = last
	var distance = 0.
	var next_photo = 5.
	var largest = 0.
	for tick in 4200:
		var at = w.to_local(p.global_position)
		largest = maxf(largest, at.distance_to(last))
		distance += at.distance_to(last)
		last = at
		if at.distance_to(g.destination) < .56 or not g.freight_stop:
			break
		if tick % 180 == 0:
			print("CROSS ", tick, " at ", at, " towards ", g.ahead, " so far ", distance)
			if tick and checkpoint.distance_to(at) < .65:
				break
			checkpoint = at
		if not g.ready_path:
			p.autopilot = Vector3.ZERO
		else:
			var look = g.ahead
			look.y = at.y + 1.28
			look_from(sun, w.to_global(look))
			if distance >= next_photo:
				p.autopilot = Vector3.ZERO
				await together("cross" + str(roundi(next_photo)))
				next_photo += 30.
			p.autopilot = w.global_basis * Vector3(look.x - at.x, 0., look.z - at.z).normalized()
		await physics_frame
	p.autopilot = Vector3.ZERO
	await create_timer(.25).timeout
	var end = w.to_local(p.global_position)
	print("DISTANCE ", distance, " END ", end, " largest step ", largest)
	verify(largest < .95 and distance > 55., "continuous crossing on foot")
	var reached = end.distance_to(g.destination) < .97
	verify(reached, "found other hall")
	return reached


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_freight",
				"scope": "Two rendered V4 cities and two TCP seats in one QA process, separate loopback club",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path), "pair": FileAccess.get_sha256(folder + "/v4_city_pair.gd"), "second": FileAccess.get_sha256(folder + "/v4_second_city.gd")},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()
