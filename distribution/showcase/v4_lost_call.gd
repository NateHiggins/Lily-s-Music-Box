extends "v4_city_pair.gd"
## First process retrieves the lost question. A second clean boot resumes offline.


func run():
	# The common city-pair helper allocates a second viewport. This run has one view.
	panel.free()
	panel = null
	create_timer(195.).timeout.connect(func():
		verify(false, "recovery walkthrough timeout")
		finish())
	var returning = FileAccess.file_exists(folder + "/offline")
	if not returning:
		var seed = ConfigFile.new()
		seed.set_value("calls", "completed", 5)
		verify(not FileAccess.file_exists("user://v4_calls.cfg"), "fresh QA history")
		if failures:
			finish()
			return
		verify(seed.save("user://v4_calls.cfg") == OK, "five completed cases")
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await boot(demo, "Recovered"):
		finish()
		return
	await press(KEY_1)
	demo._finish_roof(false)
	verify(await until(func(): return demo.street_scene and demo.street_scene.phase == demo.street_scene.Phase.WALK, 21.),
		"street and apartment systems ready")
	if failures:
		finish()
		return
	demo.street_scene.house.next_practice = 99999.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	verify(demo.personal == 5 and demo.pending_reply == (5 if returning else -1),
		"personal checkpoint after startup")
	if not returning:
		var band = demo.stand
		verify(band.begin(demo, false, "127.0.0.1", "", 29442, "*", true, {}, true) == OK,
			"return to Open House")
		band.jam.key_file = folder + "/lost.key"
		verify(await until(func(): return band.jam.call_board and band.jam.coins == 7, 8.),
			"returning profile paid once after server restart")
	else:
		verify(not demo.stand.jam.net and demo.table.mode == 1, "solo and offline")
	if failures:
		finish()
		return
	var h = demo.street_scene.house
	h.enter(true)
	await create_timer(.65).timeout
	var at = Vector3(h.FLATS[5][1], h.H * h.FLATS[5][0] + .09, -3.37)
	locate(demo, h, at)
	verify(await until(func(): return h.address == 5 and h.open_case == 5, 5.), "arrive at 6C")
	await create_timer(.45).timeout
	await press(KEY_E if returning else KEY_F7)
	var reel = h.reel
	verify(await until(func(): return reel.visible and reel.stage == "reply" and demo.pending_reply == 5, 5.),
		"Mae's private question without replaying the dream")
	await shot("offline" if returning else "recovered")
	if failures:
		finish()
		return
	if returning:
		if reel.choice != reel.YES[5]:
			await press(KEY_RIGHT)
		await press(KEY_SPACE)
		verify(await until(func(): return demo.personal == 6 and demo.pending_reply == -1, 6.),
			"offline answer completes sixth case")
	else:
		await press(KEY_ESCAPE)
		verify(not reel.visible and demo.pending_reply == 5, "set question aside")
		verify(await until(func(): return not demo.stand.jam.dreams._delivery, 5.),
			"server receipt settled")
		verify(demo.stand.jam.coins == 7, "no duplicate reward")
		if not FileAccess.file_exists(folder + "/quit_connected"):
			await press(KEY_F4)
			verify(demo.bill.menu, "open club menu")
			await press(KEY_0)
			verify(not demo.stand.dedicated and not demo.stand.jam.net, "leave Open House")
			await process_frame
	var save = ConfigFile.new()
	verify(save.load(demo.calls_path) == OK and save.get_value("calls", "completed") == (6 if returning else 5)
		and save.get_value("calls", "pending", -1) == (-1 if returning else 5)
		and not save.has_section_key("calls", "choice"), "private save without answer text")
	# Finish one offstage shift indoors, then leave during a second one.
	var shifts = demo.errands.shifts
	verify(await until(func(): return shifts._loading.is_empty(), 8.), "offstage clothes collected")
	for id in ["malcolm_reed", "noel_price", "peter_wren"]:
		if not shifts.waiting.has(id):
			verify(shifts._request_outfit(id) and shifts._loading.size() > 1,
				"exit during pedestrian shift")
			break
	_save_checks()
	# Exercise the game's normal exit path, including the world shutdown barrier.
	await demo.close_preview(failures)


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"suite": "v4_lost_call", "checks": checks,
		"status": "FAIL" if failures else "PASS", "offline": FileAccess.file_exists(folder + "/offline"),
		"probe": FileAccess.get_sha256(get_script().resource_path)}, "  "))
	file.close()
