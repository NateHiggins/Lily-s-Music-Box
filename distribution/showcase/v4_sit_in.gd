extends "v4_enamel.gd"
## Two independent open-house profiles sharing one QA process. Stage the
## arcade approach, then play via keyboard and pad events in separate views.
const AISLE = 3 * 24
var metrics = {}


func printing():
	for city in [demo, sun]:
		var band = city.stand
		var ok = band.begin(city, false, "127.0.0.1", "", 29442, "*", true, {}, true)
		verify(ok == OK, "connect to the public club")
		if failures:
			return
		if city == sun:
			band.jam.key_file = "user://sun_open_house.key"
		verify(await until(func(): return band.jam.seat > 0, 8.), "Open House seat")
		if failures:
			return
		var hall = city.parked_bar.post.resident_hall
		locate(city, hall, Vector3(14., .06, 44. if city == demo else 47.4))
		verify(await until(func(): return city.district() == "arcade", 6.), "arcade arrival")
	a = demo.stand.jam
	b = sun.stand.jam
	await face_each_other()
	verify(a.seat != b.seat and a.confirmed_id != b.confirmed_id, "independent players")
	verify(await until(ready_to_play, 5.), "both players can see each other and open the bill")
	if not failures:
		await invite_band()
	if not failures:
		await play_set()
	if not failures:
		await leave_band()
	if failures:
		for city in [demo, sun]:
			var jam = city.stand.jam
			var bill = city.bill.marquee
			print("SIT IN ", jam.seat, " ", jam.here, " ", jam.message, " ", jam.sets.mine,
				" ", jam.sets.data.slice(AISLE, AISLE+24), " ", bill.showing, " ", bill.gigs.page,
				" ", city.gloves.gesture, " ", city.gloves.jam_part.visible)
		await together("issue")


func ready_to_play():
	for city in [demo, sun]:
		if not city.bill.marquee.ready(city.bill):
			return false
		var peer = b if city == demo else a
		var puppet = city.stand.actors.get(peer.seat)
		var jam = city.stand.jam
		if not is_instance_valid(puppet) or not puppet.is_visible_in_tree():
			return false
		if not city.player.camera.is_position_in_frustum(puppet.actor.head.global_position):
			return false
		if jam.sets.local_index(jam) != AISLE or jam.sets.available(jam) != jam.sets.START:
			return false
	return true


func pad_press(button):
	for state in [true, false]:
		var event = InputEventJoypadButton.new()
		event.button_index = button
		event.device = 0
		event.pressed = state
		panel.push_input(event, true)
		await process_frame


func card(jam, phase, seats, part):
	var d = jam.sets.data
	return (d.size() == 144 and d[AISLE] == phase and d[AISLE+1] == seats
		and d[AISLE+3] == part and d.decode_u32(AISLE+4) == a.seat)


func both(phase, part):
	return (a.sets.mine == AISLE and b.sets.mine == AISLE
		and card(a, phase, 2, part) and card(b, phase, 2, part))


func on_page(city, sheet):
	var bill = city.bill.marquee
	return (bill.showing and bill.gigs.page == sheet and not paused
		and not city.errands.bag.visible and city.district() == "arcade")


func invite_band():
	# Improvise first, to prove each player gets their own music back later.
	await tap(root, KEY_7)
	verify(a.pattern == 64 and b.pattern == 0, "host alone plays a bell")
	await tap(root, KEY_HOME)
	verify(on_page(demo, false), "Home opens the host bill")
	await tap(root, KEY_TAB)
	verify(on_page(demo, true), "Tab turns to Sit In with the bag put away")
	if failures:
		return
	await pad_press(JOY_BUTTON_LEFT_STICK)
	verify(on_page(sun, false), "L3 opens the guest bill")
	await pad_press(JOY_BUTTON_RIGHT_SHOULDER)
	verify(on_page(sun, true), "RB turns to Sit In on the guest bill")
	if failures:
		return
	await tap(root, KEY_ENTER)
	verify(await until(func(): return card(b, 1, 1, 0) and a.sets.mine == AISLE, 4.),
		"host issues invitation on both bills")
	verify(b.sets.mine < 0 and b.sets.available(b) == b.sets.JOIN, "guest chooses whether to join")
	verify(a.pattern == 0 and b.pattern == 0, "own bell part set aside")
	if failures:
		return
	await together("call")
	await pad_press(JOY_BUTTON_A)
	verify(on_page(sun, true) and not b.at_cabinet(), "A stays on the guest bill")
	verify(await until(func(): return both(1, 0), 3.), "guest accepts by controller")
	if not failures:
		await together("count")


func play_set():
	var before = [demo.stand.played, sun.stand.played]
	for n in range(1, 4):
		verify(await until(func(): return both(2, n), 9.), "same groove %d" % n)
		if failures:
			return
		verify(a.sets.data[AISLE+20] == 1 and b.sets.data[AISLE+20] == 3,
			"bass and brushes assigned")
		await keyboard_part()
		await pad_part()
		verify(await until(func(): return in_tune(n), 2.8), "both scores held for groove %d" % n)
		verify(await until(func(): return fitted(demo, b) and fitted(sun, a), 2.),
			"both pairs of gloves and remote instruments for groove %d" % n)
		if failures:
			return
		await together("groove%d" % n)
		metrics["part_%d" % n] = [a.pattern, b.pattern]
	verify(await until(func(): return both(3, 3), 7.), "both reach the final bow")
	if failures:
		return
	metrics.notes = [demo.stand.played - before[0], sun.stand.played - before[1]]
	verify(metrics.notes[0] > 0 and metrics.notes[1] > 0, "both cities triggered notes")
	verify(a.sets.data[AISLE+23] == 16 and b.sets.data[AISLE+23] == 16,
		"both sustained the final two bars")
	await together("curtain")


func keyboard_part():
	for i in posmod(a.sets.data[AISLE+20] - a.instrument, 4):
		await tap(root, KEY_9)
	var changes = a.sets.data[AISLE+21] ^ a.pattern
	for i in 8:
		if changes & (1 << i):
			await tap(root, KEY_1 + i)


func pad_part():
	for i in posmod(b.sets.data[AISLE+20] - b.instrument, 4):
		await pad_press(JOY_BUTTON_X)
	var changes = b.sets.data[AISLE+21] ^ b.pattern
	for i in 8:
		if changes & (1 << i):
			var steps = posmod(i - sun.bill.marquee.gigs.cursor, 8)
			for j in mini(steps, 8 - steps):
				await pad_press(JOY_BUTTON_DPAD_RIGHT if steps <= 4 else JOY_BUTTON_DPAD_LEFT)
			await pad_press(JOY_BUTTON_A)


func in_tune(n):
	if not both(2, n):
		return false
	for jam in [a, b]:
		var data = jam.sets.data
		if data[AISLE+22] != 2 or data[AISLE+23] < 1 or data[AISLE+21] != jam.pattern:
			return false
	return true


func fitted(city, other):
	var grip = city.gloves.jam_part
	var jam = city.stand.jam
	var actor = city.stand.actors.get(other.seat)
	return (grip.visible and grip.uses(0) and grip.uses(1) and grip.entry == 1.
		and grip.mask == jam.pattern and grip.voice == jam.instrument
		and is_instance_valid(actor) and actor.is_visible_in_tree() and actor.playing
		and actor.voice == other.instrument and actor.mask == other.pattern)


func stages_empty():
	return (a.sets.mine < 0 and b.sets.mine < 0 and a.sets.data.size() == 144
		and b.sets.data.size() == 144 and not a.sets.data[AISLE] and not b.sets.data[AISLE])


func leave_band():
	await pad_press(JOY_BUTTON_Y)
	verify(await until(func(): return b.sets.mine < 0 and card(a, 3, 1, 3), 3.),
		"guest leaves, host keeps the curtain")
	verify(sun.district() == "arcade", "Y leaves the band without leaving the arcade")
	await tap(root, KEY_BACKSPACE)
	verify(await until(func(): return stages_empty(), 3.),
		"last musician closes the stage")
	verify(a.instrument == 0 and a.pattern == 64 and b.instrument == 0 and b.pattern == 0,
		"each improvisation restored")
	await tap(root, KEY_HOME)
	await pad_press(JOY_BUTTON_B)
	verify(not demo.bill.marquee.showing and not sun.bill.marquee.showing, "both bills put away")
	verify(not paused and not demo.errands.bag.visible and not sun.errands.bag.visible,
		"both players still on the floor")
	await together("return")


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var sources = {"probe": FileAccess.get_sha256(get_script().resource_path)}
	for helper in ["v4_enamel.gd", "v4_city_pair.gd", "v4_walk.gd", "v4_second_city.gd"]:
		sources[helper] = FileAccess.get_sha256(folder + "/" + helper)
	file.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_sit_in",
		"scope": "Two rendered cities in one process with staged poses and synthetic input.",
		"source": sources, "metrics": metrics, "checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	file.close()
