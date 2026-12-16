extends "v4_prizes.gd"
## Copy an earned test book into a fresh profile. No fixture grants.
## The lift route spends just three tickets on a toy, a gift and a show.
var lift_shift = false
var firework = "bloom"
var decor = {"duck": 1, "lamp": 1, "globe": 1}


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.ready_for_input, 810.), "world ready")
	if not failures:
		await press(KEY_1)
		prizes = demo.midway_prizes
		bank = prizes.bank
		lift_shift = FileAccess.file_exists(folder + "/lift_shift")
		if lift_shift:
			firework = "star"
			decor = {"duck": 1}
			verify(
				bank.balance == 3 and not bank.stock and bank.best == {"Run the Car": 3},
				"3 tickets from the shared shift in the previous process"
			)
		else:
			verify(
				bank.balance == 12 and not bank.stock
				and bank.best == {"Moth Hunt": 3, "Needle Drop": 3},
				"12 tickets from the two games in the previous process"
			)
	if not failures:
		demo._finish_roof(false)
		verify(await until(func(): return (demo.street_scene
			and demo.street_scene.phase == demo.street_scene.Phase.WALK), 30.), "street")
	if not failures:
		road = demo.street_scene
		road.house.next_practice = 99999.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		await place(road.bar, road.gateway + Vector3.UP * .08, road.gateway + Vector3(0, 1.4, 3))
		if not demo.bar_scene:
			road._enter(false, true)
		verify(await until(func(): return (demo.district() == "arcade"
			and demo.player.is_physics_processing()), 6.), "arcade")
	if not failures:
		await _spend()
	if not failures:
		await _gift()
	if not failures:
		await _sky()
	if not failures:
		await _display()
	_finish()


func _spend():
	hall = demo.bar_scene.post.encore
	before = demo.errands.pennies
	await place(hall, Vector3(12.22, .08, 35.97), Vector3(11.78, 1.4, 38.23))
	await create_timer(.45).timeout
	await shot("earned-counter")
	await press(KEY_E)
	verify(paused and prizes.visible and prizes.buying, "E at counter")
	if failures:
		return
	await shot("earned-choices")
	var basket = [["duck", 11], ["lamp", 9], ["globe", 3], ["sweet", 2], ["bloom", 0]]
	if lift_shift:
		basket = [["duck", 2], ["sweet", 1], ["star", 0]]
	for item in basket:
		var id = item[0]
		for page in Book.STALLS.size():
			if id in Book.STALLS[prizes.tab]:
				break
			await tap(KEY_RIGHT)
		for i in Book.STALLS[prizes.tab].find(id):
			await tap(KEY_DOWN)
		verify(prizes.item() == id, "chose " + id)
		await tap(KEY_ENTER)
		verify(bank.balance == item[1] and bank.stock.get(id) == 1, "paid for " + id)
		if id == "duck":
			await tap(KEY_ENTER)
			verify(bank.balance == item[1] and bank.stock.duck == 1, "duplicate costs nothing")
		if id == "globe":
			await shot("earned-globe")
	await tap(KEY_ENTER)
	verify(bank.balance == 0 and bank.stock.get(firework) == 1, "no second sky without tickets")
	await tap(KEY_ESCAPE)
	verify(not paused and demo.errands.pennies == before, "no pennies spent at booth")
	hall.leave(true)
	verify(await until(func(): return road.phase == road.Phase.WALK, 5.), "return to street")
	await create_timer(.5).timeout


func _sky():
	demo.player.camera.rotation.x = .28
	await press(KEY_INSERT)
	await tap(KEY_RIGHT)
	if not lift_shift:
		await tap(KEY_DOWN)
	verify(prizes.item() == firework, "pick " + firework)
	if failures:
		return
	await tap(KEY_ENTER)
	verify(not paused and not bank.stock.has(firework), "use once outdoors")
	await create_timer(2.35).timeout
	var sky_show = demo.get_node_or_null("MidwaySky_" + firework)
	verify(is_instance_valid(sky_show), firework + " over the street")
	await shot("earned-sky")
	await create_timer(3.).timeout
	verify(not is_instance_valid(sky_show), "sky cleaned up")


func _display():
	var h = road.house
	h.enter(true)
	await place(h, Vector3(4.84, 10.28, -3.42), Vector3(4.84, 11.96, -1.85))
	await create_timer(.54).timeout
	verify(prizes.shelf.is_visible_in_tree() and prizes.shelf.owned.size() == decor.size(),
		"purchased toys displayed in 4B")
	await shot("earned-room")
	var saved = Book.new()
	saved.restore(bank.path)
	verify(saved.balance == 0 and saved.stock == decor
		and saved.given.size() == 1, "gift and purchases survive disk reload")
	h.exit_house()
	await create_timer(1.3).timeout


func _finish():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"suite": "v4_ticket_spend", "production_runtime": false,
		"scope": "Staged locations. Real controls. Book from " + (
			"v4_club_lift" if lift_shift else "v4_ticket_sides"
		),
		"source": {
			"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck"),
			"probe": FileAccess.get_sha256(get_script().resource_path),
			"v4_prizes": FileAccess.get_sha256(folder + "/v4_prizes.gd")
		},
		"checks": checks, "status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
	_retire.call_deferred()
