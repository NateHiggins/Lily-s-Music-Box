extends "v4_walk.gd"
## Render a private jam on loopback and carry a real first-shift letter.
## Only the first approach is staged. Every step between keepers uses input.
var b
var w
var c
var stands = {}
var porter_peer = preload("res://showcase/v4/plaza.gd").new()
var pose = ["luggage", Vector3(1.52, -127., -1.16), 0., false]


func _process(delta):
	if porter_peer.net:
		porter_peer.step(delta, pose, [4, 4, 3, 2, 3], 0.)
	return false


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 785.):
		quit(3)
		return
	await press(KEY_1)
	b = demo.stand
	verify(b.begin(demo, true, "", "", 32418, "127.0.0.1") == OK, "street jam on loopback")
	verify(porter_peer.start(false, "127.0.0.1", b.jam.code, 32418) == OK, "porter visitor connects")
	verify(await until(func(): return porter_peer.seat == 2, 5.), "porter visitor seated")
	demo._finish_roof(false)
	await create_timer(8.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var h = demo.street_scene.house
	h.next_practice = 99999.
	w = h.exterior
	c = w.calls
	for site in c.sites:
		if "hall" in site:
			stands[site.hall] = site
	verify(stands.size() == 2, "station workrooms available")
	if stands.size() == 2:
		await deliver()
	porter_peer.stop()
	b.clear()
	_save_checks()
	quit(failures)


func deliver():
	var start = demo.errands.pennies
	var a = stands.conservatory
	var goal = stands.luggage
	var step = a.base * Vector3(0, 0, 1.55)
	await place(w, a.base * Vector3(0, .1, 5.), a.base * Vector3(0, 1.61, 0))
	verify(a.title in c.trail, "flower trail through open approach")
	aim(w, a.base * Vector3(1.98, 1.94, 0))
	await shot("flowers")
	verify(c.next_address(goal) == a, "return direction offered when starting at luggage")
	await walk_to(w, Vector2(step.x, step.z))
	if not await enter(a):
		return
	verify(b.actors.is_empty(), "private jam separates halls")
	demo.bill.consult = 2.
	await create_timer(.25).timeout
	await shot("jam")
	for k in c.room.order.duplicate():
		await use(k)
	await use(3)
	verify(demo.errands.pennies == start + 2 and c.offered == goal, "paid shift offers a crossing")
	await use(3)
	verify(c.letter_to == goal, "letter accepted")
	if c.letter_to != goal:
		return
	await shot("dispatch")
	var r = c.room
	await walk_to(r, Vector2(0, 3.21))
	aim(r, Vector3(0, 1.64, 4.45))
	verify(await until(func(): return c.focus == 4 and c.lock <= 0., 1.4), "at garden exit")
	await press(KEY_E)
	verify(await until(func(): return not c.room, 1.6), "left for the post")
	if c.room:
		return
	var arrived = await cross_tracks()
	verify(arrived, "unbroken walk to Left Luggage")
	if not arrived:
		return
	if not await enter(goal):
		return
	verify(await until(func(): return b.actors.has(2), 3.), "private jam same-hall reunion")
	await use(3)
	verify(
		c.delivered == 1 and not c.letter_to and c.receipts.get(goal.key) == a.address,
		"one receipt from EL 1"
	)
	verify(
		demo.errands.pennies == start + 3 and c.progress == 0,
		"exact delivery pay separate from new shift"
	)
	await shot("received")
	await use(3)
	verify(c.delivered == 1 and demo.errands.pennies == start + 3, "no double payment")
	# Check the awning, all four window bays and clearance below the sign.
	r = c.room
	await walk_to(r, Vector2(0, 3.21))
	aim(r, Vector3(0, 1.64, 4.45))
	if not await until(func(): return c.focus == 4 and c.lock <= 0., 1.4):
		verify(false, "found luggage exit")
		return
	await press(KEY_E)
	verify(await until(func(): return not c.room, 2.), "exit luggage with receipt")
	if c.room:
		return
	for dx in [-3.85, 0., 3.85]:
		var approach = goal.base * Vector3(dx, 0., 2.7 if dx != 0. else 4.2)
		await walk_to(w, Vector2(approach.x, approach.z))
		aim(w, goal.base * Vector3(dx, 1.46 if dx != 0. else 1.89, 0.))
		await create_timer(.28).timeout
		await shot("luggage" if dx == 0. else ("west" if dx < 0. else "east"))


func enter(site):
	aim(w, site.base * Vector3(0, 1.5, 0))
	verify(await until(func(): return c.nearby == site, 1.4), "within reach of " + site.address)
	await press(KEY_E)
	var ok = await until(func(): return c.room and b.jam.here[0] == site.hall, 2.)
	verify(ok, "entered " + site.title)
	return ok


func use(k):
	var r = c.room
	var mark = r.marks[k]
	await walk_to(r, Vector2(0, -1.49) if k == 3 else Vector2(signf(mark.x) * 1.47, mark.z))
	aim(r, mark)
	verify(await until(func(): return c.focus == k and c.lock <= 0., 1.4), "at counter " + str(k))
	await press(KEY_E)


func cross_tracks():
	var g = c.guide
	verify(await until(func(): return g.ready_path and g.visible, 4.), "postal directions")
	var p = demo.player
	var last = w.to_local(p.global_position)
	var checkpoint = last
	var distance = 0.
	var next_photo = 0.
	var largest = 0.
	for tick in 4200:
		var at = w.to_local(p.global_position)
		largest = maxf(largest, at.distance_to(last))
		distance += at.distance_to(last)
		last = at
		if at.distance_to(g.destination) < .56:
			break
		if tick % 180 == 0:
			print(
				"POST ",
				tick,
				" at ",
				at,
				" target ",
				g.ahead,
				" distance ",
				distance,
				" via ",
				g.route
			)
			if tick and checkpoint.distance_to(at) < .65:
				break
			checkpoint = at
		if not g.ready_path:
			Input.action_release("move_forward")
		else:
			var look = g.ahead
			look.y = at.y + 1.28
			aim(w, look)
			if distance >= next_photo:
				await shot("cross" + str(roundi(next_photo)))
				next_photo += 12.
			Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	await create_timer(.25).timeout
	var end = w.to_local(p.global_position)
	print("DISTANCE ", distance, " END ", end, " largest step ", largest)
	verify(largest < .95 and distance > 55., "no teleport during crossing")
	await shot("landing")
	return end.distance_to(g.destination) < .97


func _save_checks():
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	(
		f
		. store_string(
			(
				JSON
				. stringify(
					{
						"schema_version": 2,
						"kind": "runtime_contract",
						"selector": "v4",
						"production_runtime": false,
						"suite": "v4_station_post",
						"scope":
						"Private loopback jam, separate guest and continuously walked post route between two public workrooms.",
						"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
						"checks": checks,
						"status": "PASS" if not failures else "FAIL"
					},
					"  "
				)
			)
		)
	)
	f.close()
