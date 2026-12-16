extends "v4_walk.gd"
## Two separate anonymous Open House clients. One full walk and one
## club connection at the arcade. The competition runs in real time.
var neighbour
var host
var machine
var bay
var hall
var position
var peer_cash


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.ready_for_input, 240.):
		quit(3)
		return
	await create_timer(.7).timeout
	await shot("front")
	await press(KEY_8)
	verify(demo.bill.open_form, "open house on the public bill")
	await shot("invitation")
	await press(KEY_ENTER)
	host = demo.stand.jam
	verify(demo.stand.dedicated and host.open_house and not demo.bill.menu, "no code needed")
	if not failures:
		verify(await until(func(): return host.seat and host.social.size() == 32, 8.),
			"live open house")
	if not failures:
		await visitors()
	if not failures:
		await chorus()
	if not failures:
		await meet()
	if neighbour:
		process_frame.disconnect(pump)
		neighbour.stop()
	demo.stand.clear()
	_save_checks()
	quit(failures)


func pump():
	if not neighbour.net:
		return
	neighbour.relevo.at_glass = true
	neighbour.step(demo.get_process_delta_time(),
		["arcade", position, PI * .5, false], [1, 1, 1, 1, 1], 0.)


func visitors():
	verify(FileAccess.file_exists("user://v4_open.key")
		and not FileAccess.file_exists("user://v4_house.key"), "distinct public key")
	verify(not host.phone.nearby(host, 2), "no public microphone")
	demo._finish_roof(false)
	await create_timer(8.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	demo.street_scene.house.next_practice = 99999.
	hall = demo.parked_bar.post.resident_hall
	bay = hall.MARKS[hall.counter.relevo_mode]
	position = hall.to_global(Vector3(14., .06, bay.z - .22))
	neighbour = load("res://showcase/v4/club.gd").new()
	neighbour.key_file = "user://other_open.key"
	neighbour.open_house = true
	verify(neighbour.connect_club("127.0.0.1", "") == OK, "second player arrives")
	process_frame.connect(pump)
	verify(await until(func(): return neighbour.seat and neighbour.relevo._can_play, 6.),
		"cabinet available")
	await create_timer(.4).timeout
	neighbour.relevo.join(false)
	verify(await until(func(): return host.social.size() and host.social[3] == 33, 4.),
		"visible open seat on west bank across the city")
	print("OPEN seats ", host.seat, " ", neighbour.seat, " location ", position,
		" host ", host.social, " other ", neighbour.social, " waiting ", neighbour.relevo.phase,
		" notices ", host.message, " ", neighbour.message, " ", neighbour.relevo.note)
	if failures:
		return
	verify(host.social[4] == 2 and host.seat != neighbour.seat, "both visible")
	verify(neighbour.relevo.seconds > 70, "walkable matchmaking window")
	await press(KEY_HOME)
	verify(demo.bill.marquee.showing, "public board")
	await shot("board")


func chorus():
	await press(KEY_ENTER)
	neighbour.social_key = 1
	verify(await until(func(): return host.social.size() and host.social[8] == 2, 3.),
		"strangers opt in")
	if failures:
		return
	await shot("lobby")
	verify(await until(func(): return host.social.size() and host.social[5] == 2, 17.),
		"server starts the round")
	if failures:
		return
	await until(func(): return neighbour.social.size() and neighbour.social[5] == 2, 2.)
	var notes = host.social.slice(16)
	verify(notes == neighbour.social.slice(16), "identical music")
	for i in 12:
		var k = notes[i]
		if i < 9:
			neighbour.social_key = k + 2
		await press(KEY_LEFT if k == 1 else KEY_RIGHT)
		if i == 5:
			await shot("melody")
	if host.social.is_empty():
		verify(false, "sustained line")
		return
	verify(host.social[9] == 12 and neighbour.social[9] == 9, "different scores")
	verify(await until(func(): return host.social.size() and host.social[5] == 3, 17.),
		"final count")
	if failures:
		return
	verify(host.social[11] and neighbour.social[11], "shared victory")
	verify(host.social.decode_u32(12) == host.seat
		and neighbour.social.decode_u32(12) == host.seat, "one individual winner")
	await shot("results")
	await press(KEY_HOME)


func meet():
	await place(hall, Vector3(14., .06, bay.z + .25), bay + Vector3.UP * 1.3)
	verify(await until(func(): return hall.target == hall.counter.relevo_mode, 5.),
		"find advertised cabinet")
	await press(KEY_E)
	await press(KEY_F9)
	verify(await until(func(): return host.relevo.phase == 3, 7.), "strangers play together")
	if failures:
		return
	neighbour.relevo.buttons(18)
	await press(KEY_D)
	await shot("partners")
	verify(host.relevo.team == 2 and host.social[3] == 0, "filled machine leaves the bill")
	await press(KEY_ESCAPE)
	await press(KEY_F4)
	await press(KEY_0)
	verify(not demo.stand.dedicated and not demo.stand.jam.net, "walk away")


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_open_house",
		"scope": "One rendered client, independent second club seat, staged approaches.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks, "status": "PASS" if not failures else "FAIL"
	}, "  "))
	file.close()
