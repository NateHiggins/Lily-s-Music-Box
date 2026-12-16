extends "v4_club.gd"


func duet():
	var s = demo.skywatch
	var j = demo.stand.jam
	var clock = demo.preview_clock
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await create_timer(.6).timeout
	verify(s.shows.size() == 8, "eight dated observations")
	verify(absf(demo._published_position - j.minute) < .5, "roof publishes club time")
	if failures:
		return
	for i in 8:
		verify(
			is_equal_approx(s.sample(i, 2., 32), float(s.shows[i].minute)), str(s.shows[i].title)
		)
	mark("cue")
	verify(await until(func(): return j.slot == 8, 4.), "server cue")
	var bearing = float(s.shows[0].bearing)
	demo.player.global_rotation.y = -bearing
	demo.player.camera.rotation.x = .46
	await process_frame
	var facing = demo.player.camera.global_basis
	for held in [true, false]:
		var pad = InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_DPAD_UP
		pad.pressed = held
		Input.parse_input_event(pad)
		await process_frame
	await create_timer(.28).timeout
	verify(s.watching and "D-pad Up" in s.hint(demo), "club D-pad Up and matching control hint")
	verify(
		await until(
			func():
				return s.watching and s.active == 0 and demo.manager.forced_phenomena.has("aurora"),
			2.
		),
		"live aurora"
	)
	await shot("aurora")
	mark("listen")
	verify(await until(func(): return s.active == 1, 11.), "next programme on air")
	await create_timer(2.7).timeout
	if FileAccess.file_exists(folder + "/heard"):
		var heard = JSON.parse_string(FileAccess.get_file_as_string(folder + "/heard"))
		verify(heard[0] == j.slot and j.clock - heard[1] < 5., "late peer received same slot")
	else:
		verify(false, "late peer received same slot")
	verify(demo.manager.forced_phenomena.is_empty(), "snow clears aurora")
	verify(
		absf(demo._published_position - s.sample(1, j.clock - 9 * 32, 32)) < .25,
		"snow at server phase"
	)
	verify(facing.is_equal_approx(demo.player.camera.global_basis), "free camera across transition")
	await shot("snow")
	verify(not demo.bill.reading(), "tour has no lingering playbill")
	for i in range(2, 8):
		var before = demo.player.camera.global_basis
		mark("skip" + str(8 + i))
		verify(await until(func(): return s.active == i, 4.), "join in progress " + s.PROGRAMME[i])
		await create_timer(.6).timeout
		verify(
			before.is_equal_approx(demo.player.camera.global_basis),
			"preserve look " + s.PROGRAMME[i]
		)
		verify(
			absf(demo._published_position - s.sample(i, j.clock - j.slot * 32, 32)) < .3,
			"date " + s.PROGRAMME[i]
		)
		var aim = s.sightline(demo)
		if aim != Vector3.ZERO:
			demo.player.global_rotation.y = atan2(-aim.x, -aim.z)
			demo.player.camera.rotation.x = asin(clampf(aim.y, -1., 1.))
		await create_timer(.9).timeout
		await shot(s.PROGRAMME[i])
	await press(KEY_L)
	verify(
		not s.watching and absf(demo._published_position - j.minute) < .5, "shared time restored"
	)
	demo._roof_menu(true)
	demo._view_weather(demo._stops.find(s.shows[0]))
	verify(
		await until(func(): return demo._sky_index >= 0 and demo._travel_age < 0., 9.),
		"Vantry completes trip"
	)
	await create_timer(.8).timeout
	verify(
		s.personal and absf(clock.position_minutes - s.shows[0].minute) < .2,
		"Vantry keeps chosen date"
	)
	await shot("private")
	await press(KEY_L)
	verify(
		(
			not s.personal
			and demo.manager.forced_phenomena.is_empty()
			and absf(j.minute - demo._published_position) < .5
		),
		"return from Vantry"
	)
	await press(KEY_L)
	demo._finish_roof(false)
	await create_timer(7.).timeout
	verify(s.watching and demo.district() == "street", "watch survives fall")
	await shot("street")
	await press(KEY_L)
	var tick = demo._published_position
	await create_timer(1.).timeout
	verify(
		demo._published_position > tick and absf(j.minute - demo._published_position) < .5,
		"street updates rendered calendar"
	)
	demo.select_performance("glass_orchard")
	await create_timer(2.4).timeout
	verify(
		s.personal and absf(demo._published_position - demo.concert_minute("glass_orchard")) < .1,
		"poster keeps its date"
	)
	await shot("poster")
	await press(KEY_L)
	verify(
		not s.personal and absf(j.minute - demo._published_position) < .6,
		"back to club after poster"
	)
	await press(KEY_L)
	await press(KEY_F4)
	await press(KEY_0)
	verify(
		(
			not s.session
			and not s.watching
			and absf(demo._published_position - demo.concert_minute("glass_orchard")) < .1
		),
		"solo keeps previous local sky"
	)


func _save_checks():
	var report = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_sky",
		"scope": "Club Skywatch, one city and a second listener on the packaged server",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"status": "FAIL" if failures else "PASS"
	}
	report.store_string(JSON.stringify(result, "  "))
	report.close()
