extends "v4_walk.gd"
## Exercise actual buttons, stand, wallet, firework, neighbour and room. Skill
## results are injected via the same signal used by v4_ticket_games.gd.
const Book = preload("res://showcase/v4/ticket_book.gd")
var bank
var prizes
var hall
var road
var before
var restart = false


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810.):
		verify(false,"world ready")
		_finish()
		return
	await press(KEY_1)
	prizes = demo.midway_prizes
	bank = prizes.bank
	restart = bank.stock.size() > 0
	if restart:
		await _resume()
		_finish()
		return
	verify(bank.balance == 0 and not bank.stock and not paused,"empty local ticket book")
	verify(not bank.buy("duck") and not bank.buy("bogus") and not bank.use("star"),
		"no spending tickets you lack or using an empty pocket")
	demo._finish_roof(false)
	verify(await until(func(): return (demo.street_scene
		and demo.street_scene.phase == demo.street_scene.Phase.WALK), 30.), "street")
	if failures:
		_finish()
		return
	road = demo.street_scene
	road.house.next_practice = 99999.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await place(road.bar, road.gateway + Vector3.UP*.08, road.gateway + Vector3(0,1.4,3))
	if not demo.bar_scene:
		road._enter(false,true)
	verify(await until(func(): return (demo.district() == "arcade"
		and demo.player.is_physics_processing()), 6.), "arcade")
	if not failures:
		await _counter()
	if not failures:
		await _gift()
	if not failures:
		await _flat()
	_finish()


func _counter():
	hall = demo.bar_scene.post.encore
	before = demo.errands.pennies
	verify(prizes.booth == hall.prize_booth and not bank.stock, "one booth")
	for i in 16:
		hall.counter.tickets_won.emit("Test win", 5)
	verify(bank.balance == 80, "80 test tickets from 16 end signals")
	await place(hall,Vector3(12.22,.08,35.97),Vector3(11.78,1.4,38.23))
	await create_timer(.45).timeout
	prizes.notice.hide()
	await shot("prize-counter")
	verify(prizes.booth.focused(demo.player) and demo.player.is_on_floor(), "counter in reach")
	await press(KEY_E)
	verify(paused and prizes.visible and prizes.buying, "E at counter")
	if failures:
		return
	await shot("prize-menu")
	await press(KEY_ENTER)
	await press(KEY_ENTER)
	verify(bank.stock.get("duck") == 1 and bank.balance == 79, "duck charged only once")
	var price = 1
	for group in Book.STALLS.size():
		if group:
			await tap(KEY_RIGHT)
		for i in Book.STALLS[group].size():
			if i:
				await tap(KEY_DOWN)
			if not group and not i:
				continue
			var id = Book.STALLS[group][i]
			price += Book.LIST[id][1]
			await tap(KEY_ENTER)
			verify(bank.stock.get(id) == 1 and bank.balance == 80-price, "buy "+id)
		await shot("prize-group"+str(group))
	await tap(KEY_ESCAPE)
	verify(not paused and not prizes.visible and demo.errands.pennies == before,
		"ticket costs never change pennies")
	verify(not bank.buy("rocket") and not bank.use("rose",""), "no double buy or lost gift")
	var saved = Book.new()
	saved.restore(bank.path)
	verify(saved.balance == bank.balance and saved.stock == bank.stock
		and saved.room().size() == 12, "fresh read of 12 toys and 7 single use prizes")
	await press(KEY_INSERT)
	verify(paused and prizes.visible and not prizes.buying, "Insert away from sale")
	if paused:
		await tap(KEY_ENTER)
		verify(bank.stock.get("comet") == 1, "no indoor fireworks")
		await tap(KEY_ESCAPE)
	hall.leave(true)
	verify(await until(func(): return road.phase == road.Phase.WALK, 5.), "return to street")
	await create_timer(.5).timeout


func _gift():
	var actor = demo.errands.passers[0]
	var where = road.bar.to_local(actor.global_position)
	await place(road.bar, where + Vector3(0,.13,1.65), where + Vector3.UP*1.35)
	demo.errands.find_target()
	verify(demo.errands.nearby != "", "find a resident on foot")
	await press(KEY_INSERT)
	verify(paused and prizes.visible and prizes.aimed == actor and prizes.recipient != "",
		"pick a gift for a name")
	if not failures:
		await tap(KEY_LEFT)
		await shot("prize-give")
		await tap(KEY_ENTER)
		verify(not paused and bank.given.size() == 1 and not bank.stock.has("sweet"),
			"give one gift to one neighbour")
		await create_timer(.25).timeout
		await shot("prize-thanks")
	if paused:
		await tap(KEY_ESCAPE)


func _flat():
	var h = road.house
	await create_timer(3.9).timeout
	h.enter(true)
	await place(h,Vector3(4.84,10.28,-3.42),Vector3(4.84,11.96,-1.85))
	await create_timer(.54).timeout
	await shot("prize-room")
	verify(prizes.shelf.is_visible_in_tree() and prizes.shelf.owned.size() == 12,
		"all 12 pieces displayed")
	var toy = prizes.shelf.prize_at("crown")
	await place(h,Vector3(4.84,10.28,-3.42), h.to_local(toy))
	await create_timer(.24).timeout
	verify(prizes.shelf.focus(demo.player) == "crown", "look at crown")
	if failures:
		return
	await press(KEY_E)
	verify(paused and prizes.visible and not prizes.buying and prizes.item() == "crown"
		and not h.reel.visible, "shelf opens that toy instead of a practice call")
	if failures:
		return
	await tap(KEY_ESCAPE)
	demo.show_pause_menu()
	prizes.button.pressed.emit()
	await process_frame
	await tap(KEY_LEFT)
	await tap(KEY_ENTER)
	verify(bank.hidden.has("duck"),"pack one")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	await create_timer(.3).timeout
	verify(not paused and prizes.shelf.owned.size() == 11, "room updates when you pack a toy")
	await shot("prize-packed")
	var wallet = bank.balance
	for trip in 2:
		h.exit_house()
		verify(await until(func(): return demo.district() == "street", 3.),
			"step outside after packing a prize")
		await create_timer(1.3).timeout
		verify(not prizes.shelf.is_visible_in_tree() and not prizes.visible and not paused,
			"no prize controls or shelf left on the street")
		h.enter(true)
		await create_timer(1.3).timeout
		verify(prizes.shelf.is_visible_in_tree() and prizes.shelf.owned.size() == 11
			and bank.hidden.has("duck") and bank.balance == wallet,
			"return to 4B with the same shelf and ticket book")
	h.exit_house()
	await create_timer(1.3).timeout


func _resume():
	verify(bank.stock.size() == 18 and bank.hidden.has("duck") and bank.given.size() == 1
		and bank.room().size() == 11, "new process restores gift, packed toy and shelf")
	await press(KEY_INSERT)
	verify(paused and prizes.visible, "Insert outdoors")
	if not paused:
		return
	await tap(KEY_ENTER)
	verify(bank.room().size() == 12, "show duck again after restart")
	await tap(KEY_LEFT)
	await tap(KEY_ESCAPE)
	demo.player.camera.rotation.x = .28
	for i in 3:
		var sky = Book.STALLS[3][i]
		await press(KEY_INSERT)
		if i:
			await tap(KEY_DOWN)
		await tap(KEY_ENTER)
		verify(not paused and not bank.stock.has(sky), "use once outdoors " + sky)
		await create_timer(2.35 if i == 1 else 1.56).timeout
		var sky_show = demo.get_node_or_null("MidwaySky_"+sky)
		verify(is_instance_valid(sky_show), "sky active " + sky)
		await shot("prize-"+sky)
		await create_timer(3.).timeout
		verify(not is_instance_valid(sky_show), "sky cleaned up " + sky)


func tap(code):
	for down in [true,false]:
		var event = InputEventKey.new()
		event.pressed = down
		event.keycode = code
		event.physical_keycode = code
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame


func _finish():
	var receipt = FileAccess.open(folder+"/runtime_contract.json",FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version":2, "kind":"runtime_contract", "selector":"v4",
		"suite":"v4_prizes", "production_runtime":false, "restart":restart,
		"scope":"Staged locations and test ticket signals. Real controls and profile.",
		"checks":checks, "status":"PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
	# Let the world release the borrowed venue and all of its pending frame
	# callbacks before the external test runner shuts down the engine.
	_retire.call_deferred()


func _retire():
	paused = false
	unload_current_scene()
	await process_frame
	await process_frame
	quit(failures)
