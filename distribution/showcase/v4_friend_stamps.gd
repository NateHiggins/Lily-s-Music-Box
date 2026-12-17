extends "v4_prizes.gd"
## Old profiles, distinct recipients, free keepsakes and a real street handoff.
func seed_book(path, count):
	var old = ConfigFile.new()
	old.set_value("strip", "version", 1)
	old.set_value("strip", "balance", 11)
	old.set_value("toys", "sweet", 10)
	for i in count:
		old.set_value("friends", ("Local%d" % i).sha256_text(), 4)
	verify(old.save(path) == OK, "write old ticket book")


func run():
	var saved = Book.new()
	var file = "user://old.cfg"
	seed_book(file, 9)
	saved.restore(file)
	verify(saved.room().size() == 3 and saved.balance == 11, "old history gives all three")
	var after = saved.stock.duplicate()
	saved.restore(file)
	verify(saved.stock == after and saved.thanked == 3, "reload cannot give another set")
	seed_book(file, 2)
	saved.restore(file)
	verify(saved.room().is_empty() and saved.friend_count() == 2, "profile reset")
	verify(saved.use("sweet", "Local1") and saved.room().is_empty(), "same friend no new stamp")
	verify(saved.buy("pinwheel") and saved.use("pinwheel"), "pack a purchased prize")
	var good = saved.path
	saved.path = "user://missing/fail.cfg"
	verify(not saved.use("sweet", "Third") and saved.friend_count() == 2 and saved.stock.sweet == 9
		and saved.thanked == 0, "failed save keeps gift and stamp together")
	saved.path = good
	verify(saved.use("sweet", "Third") and saved.room() == ["duck"], "substitute without unpacking")
	for i in range(3, 9):
		verify(saved.use("sweet", "Friend%d" % i), "gift to new friend")
	saved.restore(file)
	verify(saved.friend_count() == 9 and saved.thanked == 3 and saved.hidden == ["pinwheel"]
		and saved.stock.has("cat") and saved.stock.has("music_box"), "six and nine survive reload")
	if failures:
		_finish()
		return
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func():return demo.ready_for_input, 300.):
		verify(false, "startup")
		_finish()
		return
	await press(KEY_1)
	prizes = demo.midway_prizes
	bank = prizes.bank
	seed_book(bank.path, 2)
	bank.restore(bank.path)
	demo._finish_roof(false)
	if not await until(func():return demo.street_scene and demo.street_scene.phase == demo.street_scene.Phase.WALK, 30.):
		verify(false, "street")
		_finish()
		return
	road = demo.street_scene
	road.house.next_practice = 99999.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var actor = demo.errands.passers[0]
	var where = road.bar.to_local(actor.global_position)
	await place(road.bar, where + Vector3(0,.13,1.65), where + Vector3.UP*1.35)
	demo.errands.find_target()
	await press(KEY_INSERT)
	verify(paused and prizes.aimed == actor, "resident in reach")
	if not failures:
		for i in 4:
			if prizes.tab == 2:
				break
			await tap(KEY_RIGHT)
		verify(prizes.item() == "sweet", "select the taffy")
		await shot("friend-stamps")
		await tap(KEY_ENTER)
		await create_timer(.5).timeout
		verify(not paused and bank.friend_count() == 3 and bank.balance == 11
			and bank.room() == ["pinwheel"], "gift earns a free pinwheel")
		await shot("friend-thanks")
		await create_timer(3.8).timeout
		road.house.enter(true)
		await place(road.house,Vector3(4.84,10.28,-3.42),Vector3(4.84,11.96,-1.85))
		await create_timer(.6).timeout
		verify(prizes.shelf.is_visible_in_tree() and prizes.shelf.owned.size() == 1, "on shelf in 4B")
		await shot("friend-room")
	_finish()
