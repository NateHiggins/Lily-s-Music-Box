extends "v4_walk.gd"
var film
var samples = []


func pad(j):
	var e = InputEventJoypadButton.new()
	e.button_index = j
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await create_timer(.20).timeout


func frame(which, sec):
	verify(film.beat == which, "arrived at " + which)
	if film.beat != which:
		return
	film.t = sec
	await process_frame
	await process_frame
	await shot(which)
	samples.append({"beat": film.beat, "time": film.t})
	if not which in ["portrait", "print"]:
		verify(
			is_instance_valid(film.sound.reel) and film.sound.reel.playing, which + " has a score"
		)


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 260):
		verify(false, "city ready")
		_save_checks()
		quit(2)
		return
	film = demo.negative
	await create_timer(.36).timeout
	await shot("menu")
	if not film.fresh:
		await press(KEY_1)
		verify(not film.visible and demo.table.mode == 1, "no repeated intro")
		verify(film.print_data.size() == 5, "returned to a saved photograph")
		await press(KEY_F4)
		await press(KEY_7)
		verify(film.visible and film.beat == "car", "replay from playbill")
		await press(KEY_ESCAPE)
		verify(not film.visible and demo.player.is_physics_processing(), "first frame skip")
		verify(film.print_data.size() == 5, "skipping replay preserves original")
		await shot("return")
		await supplies()
	else:
		await pad(JOY_BUTTON_A)
		verify(film.visible and film.beat == "car", "fresh controller start")
		if film.visible:
			await ride()
	_save_checks()
	quit(failures)


func supplies():
	var old = film.print_data.duplicate(true)
	demo._finish_roof(false)
	await create_timer(8.).timeout
	var passage = demo.world.passage_region
	await place(passage, Vector3(14, .065, 25.4), Vector3(14, 1.67, 55.))
	Input.action_press("move_forward")
	await until(func(): return demo.district() == "arcade", 8.)
	Input.action_release("move_forward")
	verify(demo.district() == "arcade", "walked across the arcade threshold")
	if demo.district() != "arcade":
		return
	await place(passage, Vector3(18.8, .065, 41.8), Vector3(21, 1.51, 41.8))
	await create_timer(.62).timeout
	verify(film.in_shop(), "Photo Supplies private viewer present")
	await shot("supplies")
	if not film.in_shop():
		return
	var foot = demo.player.global_position
	await press(KEY_F2)
	verify(film.visible and not film.live_roof and film.beat == "car", "unspool from the shop")
	await press(KEY_ESCAPE)
	verify(
		(
			not film.visible
			and demo.district() == "arcade"
			and foot.distance_to(demo.player.global_position) < .4
		),
		"skip leaves the player in the shop"
	)
	verify(film.print_data == old, "shop replay preserves the negative on skip")
	await shot("shop_return")


func ride():
	await frame("car", 2.)
	await shot("strap")
	await pad(JOY_BUTTON_START)
	var held = film.t
	await create_timer(.45).timeout
	verify(film.t == held and film.sound.reel.stream_paused, "pause freezes the local reel")
	await pad(JOY_BUTTON_START)
	verify(film.t > held and not film.sound.reel.stream_paused, "resume from same frame")
	await pad(JOY_BUTTON_A)
	verify(film.acted >= 0, "let go of strap")
	await frame("car", 16.)
	verify(film.sound.delivered.has("bird"), "bird’s request played")
	await frame("car", 23.)
	await shot("camera")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_DPAD_UP)
	verify(film.outfit[0] == 1 and film.outfit[3] == 1, "both brass wheels turn")
	verify(demo.book.outfit.is_empty(), "unconfirmed fitting stays private")
	await frame("mirror", 1.15)
	await frame("mirror", 5.)
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_A)
	verify(film.stamped and demo.book.outfit == film.outfit, "confirmed outfit only")
	await shot("stamp")
	await press(KEY_SPACE)
	for sec in [1.6, 6.2, 7., 12.3]:
		await frame("company", sec)
	verify(film.sound.delivered.has("host3"), "Company Man speaks")
	for name in ["work", "home", "improvement", "freedom"]:
		await press(KEY_SPACE)
		await press(KEY_E)
		verify(film.taps == 1, "interact " + name)
		film.acted = 1.3 if name in ["home", "work"] else .54
		if name == "improvement":
			await frame(name, 1.54)
		await frame(name, 4.5)
	await create_timer(.5).timeout
	verify(film.sound.strikes.get("tap", 0) == 2, "answer on the brass rail")
	await press(KEY_SPACE)
	verify(film.sound.reel.stream.loop, "portrait holds the chord")
	await frame("portrait", .81)
	await frame("portrait", 31.)
	verify(not film.exposed and film.beat == "portrait", "no shutter deadline")
	await press(KEY_LEFT)
	verify(film.viewfinder == -1, "finder pans to bird")
	await press(KEY_E)
	verify(film.exposed and film.composition == -1 and not film.early, "took the late picture")
	await create_timer(.48).timeout
	await shot("stagehands")
	await until(func(): return film.beat == "revisions", 5.)
	await press(KEY_E)
	film.acted = 2.
	for sec in [9.3, 11., 17.2]:
		await frame("revisions", sec)
	verify(film.waved, "wave back")
	await press(KEY_SPACE)
	await frame("collection", 1.7)
	await frame("collection", 5.)
	await press(KEY_E)
	await shot("print")
	await press(KEY_SPACE)
	await frame("phone", 2.)
	await press(KEY_E)
	verify(
		film.sound.strikes.has("lift") and not film.sound.sounds.ring.playing,
		"receiver silences bell"
	)
	await create_timer(.65).timeout
	await frame("phone", 10.)
	film.acted = 5.1
	await process_frame
	await process_frame
	print("VOICE CUES ", film.sound.delivered)
	verify(film.sound.delivered.size() == 13, "all thirteen authored voice cues")
	await shot("listening")
	await press(KEY_SPACE)
	await frame("roof", 4.)
	verify(not demo.gloves.visible, "only one pair of gloves at the reveal")
	verify(
		demo.table.state.cases == 0 and demo.personal == 0 and demo.table.state.purse == 0,
		"does not make a tenant call or earn money"
	)
	await press(KEY_E)
	verify(not film.visible and demo.player.is_physics_processing(), "returns walking control")
	verify(film.print_data.size() == 5 and FileAccess.file_exists(film.FILE), "personal print kept")
	await shot("city")
	await press(KEY_I)
	await create_timer(1.6).timeout
	verify(demo.errands.bag.visible, "open carpetbag")
	await shot("bag")
	await press(KEY_F2)
	verify(film.visible and film.showing_print, "retrieve souvenir")
	await shot("souvenir")
	await press(KEY_E)
	await press(KEY_I)
	await create_timer(1.8).timeout
	verify(not paused and not film.visible, "back from carpetbag")
	await press(KEY_F4)
	await press(KEY_7)
	await press(KEY_M)
	verify(film.still, "seated view")
	await press(KEY_W)
	verify(not film.visible and demo.player.is_physics_processing(), "walking dismisses ride")
	await shot("after")
	verify(not film.visible and demo.gloves.visible, "first person hands restored")


func _save_checks():
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	f.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_negative",
				"scope": "V4 intro, local portrait, skip and restore",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"samples": samples,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	f.close()
