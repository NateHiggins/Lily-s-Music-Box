extends "v4_enamel.gd"
## Two rendered streets, two more independent club connections, one machine.
const BAY = Vector3(12.38, 0., 50.22)
var rigs = []
var guests = []
var metrics = {}


func printing():
	if not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	for city in [demo, sun]:
		await arrive(city)
		if failures:
			return
	await together("bill")
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	process_frame.connect(pump)
	for index in [3, 4]:
		var other = load("res://showcase/v4/club.gd").new()
		other.key_file = "user://ring%d.key" % index
		guests.append(other)
		verify(other.connect_club("127.0.0.1", code) == OK, "call club")
		verify(await until(func(): return other.seat == index and other.relevo._can_play, 7.),
			"distinct seat %d" % index)
	if not failures:
		await online()
	process_frame.disconnect(pump)
	for guest in guests:
		guest.stop()
	if not failures:
		await couch()


func arrive(city):
	var hall = city.parked_bar.post.resident_hall
	locate(city, hall, Vector3(14., .06, 48.6))
	await create_timer(.5).timeout
	verify(await until(func(): return city.district() == "arcade", 5.), "arcade entry")
	var counter = hall.counter
	var slot = counter.relevo_mode
	verify(slot >= counter.MOTH and hall.MARKS[slot] == BAY, "new cabinet mounted")
	if failures:
		return
	await reach(city, hall, Vector2(14., BAY.z + (.3 if city == demo else -.3)))
	look_from(city, hall.to_global(BAY + Vector3.UP * 1.31))
	verify(await until(func(): return hall.target == slot, 2.), "found cabinet")
	if city == demo:
		await shot("walk")
	await tap(city.get_viewport(), KEY_E)
	verify(counter.mode == slot and counter.controls.visible, "hardware in use")
	var m = counter.machines[slot - counter.MOTH]
	rigs.append(m)
	verify(m.phase == m.READY and m.panel.sticks.size() == 4, "four stick marquee")


func pump():
	for guest in guests:
		if guest.net:
			guest.relevo.at_glass = true
			guest.step(demo.get_process_delta_time(),
				["arcade", demo.player.global_position, PI * .5, false], [1, 1, 1, 1, 1], 0.)


func online():
	var balance = demo.errands.pennies
	await tap(root, KEY_TAB)
	verify(a.relevo.requested == 3, "trio")
	await tap(root, KEY_TAB)
	verify(a.relevo.requested == 4, "quartet")
	await tap(root, KEY_F9)
	verify(await until(func(): return a.relevo.phase == 1, 3.), "host waiting")
	await tap(panel, KEY_F9)
	verify(await until(func(): return b.relevo.role == 2, 3.), "second joins")
	for guest in guests:
		guest.relevo.join(false)
		verify(await until(func(): return guest.relevo.role > 0, 3.), "extra joins")
	if failures:
		return
	await together("count")
	verify(await until(func(): return b.relevo.phase == 3, 5.), "start")
	var links = [a.relevo, b.relevo, guests[0].relevo, guests[1].relevo]
	for i in 4:
		var link = links[i]
		verify(link.players == 15 and link.role == [1, 2, 4, 5][i], "role %d" % i)
	await send_key(root, KEY_D, true)
	await send_key(panel, KEY_D, true)
	for guest in guests:
		guest.relevo.buttons(18)
	await send_key(root, KEY_J, true)
	await send_key(panel, KEY_J, true)
	verify(await until(func(): return rigs[0].bout.s.score > 0, 6.), "first impact")
	await tap(root, KEY_Q)
	verify(rigs[0].zoom and not rigs[1].zoom, "independent magnifier")
	await together("impact")
	await tap(root, KEY_Q)
	for guest in guests:
		guest.relevo.buttons(0)
	await send_key(root, KEY_D, false)
	await send_key(panel, KEY_D, false)
	await create_timer(.6).timeout
	verify(rigs[0].bout.s.mask == 15 and rigs[1].bout.s.mask == 15, "two live bills")
	verify(rigs[0].hand_slot() == 0 and rigs[1].hand_slot() == 1, "gloves at own stick")
	var same = await until(func(): return rigs[0].bout.s.tick == rigs[1].bout.s.tick, 3.)
	verify(same and rigs[0].bout.s == rigs[1].bout.s, "identical combat on two screens")
	metrics.online_score = rigs[0].bout.s.score
	verify(balance == demo.errands.pennies and a.coins == 4, "no remote charge")
	await tap(panel, KEY_ESCAPE)
	verify(await until(func(): return a.relevo.phase == 6, 3.), "abandoned round")
	await tap(root, KEY_F9)
	verify(not a.relevo.active(), "released seats")


func stick(id, down):
	var e = InputEventJoypadButton.new()
	e.device = id
	e.button_index = JOY_BUTTON_X
	e.pressed = down
	root.push_input(e, true)
	await process_frame


func couch():
	var m = rigs[0]
	var balance = demo.errands.pennies
	await tap(root, KEY_J)
	verify(m.phase == m.PLAY and m.bout.s.mask == 1, "local solo")
	await tap(root, KEY_U)
	verify(m.bout.s.mask == 3, "keyboard duo")
	for i in 2:
		await stick(i, true)
		await create_timer(.2).timeout
		await stick(i, false)
		verify(m.bout.s.mask == [7, 15][i], "pad joins %d" % i)
	await shot("couch")
	verify(demo.errands.pennies == balance - 1, "one local credit")
	await tap(root, KEY_ESCAPE)
	verify(m.phase == m.CARD and m.counter.mode < 0, "attract restored")


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_relevo",
		"scope": "Two rendered cities and two TCP seats. Scripted controllers, staged approach.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"metrics": metrics, "checks": checks, "status": "PASS" if not failures else "FAIL"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
