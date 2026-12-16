extends "v4_city_pair.gd"
## Two full cities, two local TCP clients and a separate packaged club.
## The walk is staged. All recordings, visits and playback use real input.
var moon
var listener
var masters = []
var drift = []
var amount = 0


func route_pair():
	panel.audio_listener_enable_3d = true
	demo.table.stop()
	sun.table.stop()
	sun.enamel_path = "user://sun_enamel.cfg"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	for city in [demo, sun]:
		var band = city.stand
		verify(
			band.begin(city, false, "127.0.0.1", code, 29442, "*", true) == OK, "club connection"
		)
		if city == sun:
			band.jam.key_file = "user://sun_club.key"
		verify(await until(func(): return band.jam.seat > 0, 8.), "own household")
	moon = demo.stand.jam
	listener = sun.stand.jam
	verify(moon.seat == 1 and listener.seat == 2, "separate club seats")
	if not failures:
		sun.player.global_position = demo.player.global_position + Vector3.RIGHT * 1.35
		await face_each_other()
		await cut(0)
	if not failures:
		for city in [demo, sun]:
			city._finish_roof(false)
			verify(
				await until(
					func():
						return (
							city.street_scene
							and city.street_scene.phase == city.street_scene.Phase.WALK
						),
					25.
				),
				"arrival on the street"
			)
			if failures:
				break
			city.street_scene.house.next_practice = 99999.
	if not failures:
		sun.player.global_position = demo.player.global_position + Vector3.RIGHT * 1.4
		sun.player.reset_physics_interpolation()
		await face_each_other()
		await cut(1)
	if not failures:
		await invitation()
	if not failures:
		await handle_record()
	if not failures:
		await listen()
	if not failures:
		await lift()
	if not failures:
		await change_side()
	demo.stand.clear()
	sun.stand.clear()
	await create_timer(.32).timeout
	for city in [demo, sun]:
		var station = city.turntable
		if is_instance_valid(station.deck):
			verify(
				not station.deck.visible and station.beat == -1,
				"disconnect retires cabinet and audio"
			)
	verify(FileAccess.get_sha256(guest_file) == guest_digest, "separate private evening untouched")


func cut(venue):
	verify(
		moon.where == moon.PLACES[venue] and moon.where == listener.where,
		"together at " + str(venue)
	)
	if failures:
		return
	await tap(root, KEY_1 + venue)
	await tap(root, KEY_5 + venue)
	await tap(panel, KEY_9)
	await tap(panel, KEY_3 + venue)
	await tap(panel, KEY_7 + venue)
	var a = 17 << venue
	var b = 68 << venue
	verify(moon.pattern == a and listener.pattern == b, "separate parts")
	await tap(root, KEY_F9)
	verify(moon.offer and not listener.offer and not moon.record, "no cut without both offers")
	await tap(panel, KEY_F9)
	verify(
		await until(
			func():
				return (
					moon.record == 1
					and listener.record == 1
					and not moon.offer
					and not listener.offer
				),
			5.
		),
		"both musicians cut a record"
	)
	if failures:
		return
	var master = PackedByteArray()
	master.resize(32)
	master[0] = a
	master[9 + venue * 8] = b
	verify(moon.tracks == master and listener.tracks == master, "exact public arrangement")
	masters.append(master)
	verify(moon.coins == 6 + 2 * venue and listener.coins == moon.coins, "one royalty per venue")
	await together("rooftop" if venue == 0 else "street")
	await tap(root, KEY_0)
	await tap(panel, KEY_0)


func invitation():
	await tap(root, KEY_BRACKETLEFT)
	verify(demo.stand.selected == listener.seat, "choose Sun")
	await tap(root, KEY_V)
	verify(await until(func(): return listener.kind == listener.INVITE, 3.), "invited")
	await tap(panel, KEY_Y)
	verify(
		await until(func(): return moon.kind == moon.VISIT and listener.kind == listener.VISIT, 3.),
		"accepted"
	)
	if failures:
		return
	for city in [demo, sun]:
		var h = city.street_scene.house
		h.enter(true)
		locate(city, h, Vector3(3.59, 10.29, -5.58 if city == demo else -4.49))
		look_from(city, h.to_global(Vector3(5.43, 11.3, -5.58)))
		await create_timer(.72).timeout
		if city == demo:
			verify(
				moon.home and not moon.shared and not listener.pressings.mask,
				"visitor outside hears nothing"
			)
	verify(
		await until(
			func():
				return (
					moon.shared
					and listener.shared
					and listener.pressings.mask == 3
					and moon.pressings.mask == 3
				),
			4.
		),
		"two sleeves reached both cabinets"
	)
	verify(moon.voices == 4 and listener.voices == 4, "pianola clock kept while reading sleeves")
	await together("cabinet")


func focus_slot(city, index):
	var station = city.turntable
	look_from(city, station.deck.target(index))
	await create_timer(.28).timeout
	var hit = station.deck.aim(city.player.camera)
	print(
		"AIM ",
		city.player.global_position,
		" hit ",
		hit,
		" preferred ",
		station.preferred,
		" prompt ",
		station.hint
	)
	verify(hit == index, "aim control " + str(index))


func click():
	for down in [true, false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await create_timer(.13).timeout


func move_by(distance):
	var event = InputEventMouseMotion.new()
	event.relative = distance
	event.screen_relative = distance
	root.push_input(event, true)
	await create_timer(.18).timeout


func pad(view, button):
	for down in [true, false]:
		var event = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		view.push_input(event, true)
		await process_frame
	await create_timer(.16).timeout


func handle_record():
	var station = demo.turntable
	var original = moon.revision
	for i in 7:
		await focus_slot(demo, i)
	await tap(root, KEY_E)
	verify(
		not demo.street_scene.house.reel.visible and moon.revision == original and station.held < 0,
		"empty slot cannot trigger practice"
	)
	await focus_slot(demo, 0)
	if failures:
		return
	await click()
	verify(station.held == 0, "picked up sleeve")
	await move_by(Vector2.UP * 49.)
	verify(station.held == 0 and station.progress > .35 and station.progress < .7, "part-way lift")
	await shot("lift")
	verify(demo.gloves.gesture == "shop_tap", "fitted glove pose")
	await click()
	verify(station.held < 0 and moon.revision == original, "short lift cancels without purchase")
	await click()
	await move_by(Vector2.UP * 112.)
	verify(station.held == 0 and station.progress == 1., "lifted over spindle")
	await click()
	verify(
		await until(
			func(): return moon.pressings.active == 0 and listener.pressings.active == 0, 3.
		),
		"record starts for both"
	)
	if failures:
		return
	verify(
		moon.revision == original + 1 and moon.coins == 8 and listener.coins == 8,
		"one selection, no charge"
	)
	verify(
		moon.pressings.score == masters[0] and listener.pressings.score == masters[0],
		"exact roof copy"
	)
	await focus_slot(sun, 1)
	await tap(panel, KEY_E)
	verify(
		(
			sun.turntable.held == -1
			and listener.pressings.active == 0
			and not sun.street_scene.house.reel.visible
		),
		"guest cannot replace host record"
	)
	await focus_slot(demo, 7)
	await together("spin")


func listen():
	var station = sun.turntable
	if station.voices.size() != 32:
		verify(false, "visitor audio bank")
		return
	var bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, "SunCabinet")
	AudioServer.set_bus_send(bus, "Music")
	var recorder = AudioEffectRecord.new()
	recorder.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus, recorder)
	for voice in station.voices:
		voice.bus = "SunCabinet"
	var before = station.played
	recorder.set_recording_active(true)
	for i in 23:
		await create_timer(.2).timeout
		drift.append(absf(moon.clock - listener.clock))
	recorder.set_recording_active(false)
	var wav = recorder.get_recording()
	verify(
		wav and wav.get_length() > 4. and wav.save_to_wav(folder + "/visitor.wav") == OK,
		"isolated Sun gramophone"
	)
	if wav:
		var pcm = wav.data
		var peak = 0
		for i in range(0, pcm.size() - 1, 2):
			peak = maxi(peak, absi(pcm.decode_s16(i)))
		print("SUN WAX PEAK ", peak)
		verify(peak > 100 and peak < 32767, "audible visitor signal without clipping")
	for voice in station.voices:
		voice.bus = "Music"
	AudioServer.remove_bus(bus)
	amount = station.played - before
	verify(amount >= 8 and drift.max() < .35, "visitor playback on club beat")
	await tap(panel, KEY_P)
	before = station.played
	var start = demo.turntable.played
	await create_timer(1.24).timeout
	verify(
		(
			not listener.listening
			and moon.listening
			and station.played == before
			and demo.turntable.played > start
		),
		"mute private to Sun"
	)
	await tap(panel, KEY_P)
	verify(
		await until(func(): return station.played > before, 2.), "resume without restarting side"
	)


func lift():
	var station = demo.turntable
	await focus_slot(demo, 7)
	await click()
	verify(station.held == 7, "pick up tonearm")
	for i in 4:
		await move_by(Vector2.RIGHT * 27.)
		verify(station.held == 7, "tracking tonearm step " + str(i))
	await shot("park")
	if failures:
		return
	await click()
	verify(
		await until(func(): return listener.pressings.active < 0 and moon.pressings.active < 0, 2.),
		"lift silences whole flat"
	)
	await create_timer(.3).timeout
	verify(station.beat < 0 and sun.turntable.beat < 0, "both speakers stopped")


func change_side():
	await focus_slot(demo, 0)
	await pad(root, JOY_BUTTON_DPAD_RIGHT)
	verify(demo.turntable.preferred == 1, "select next sleeve from controller")
	await pad(root, JOY_BUTTON_A)
	verify(
		await until(
			func(): return listener.pressings.active == 1 and moon.pressings.active == 1, 3.
		),
		"change from controller"
	)
	verify(
		moon.pressings.score == masters[1] and listener.pressings.score == masters[1],
		"street score reaches both"
	)
	if failures:
		return
	for city in [demo, sun]:
		look_from(city, city.turntable.deck.to_global(Vector3(0, 1.13, 0)))
	await together("street_side")
	await tap(panel, KEY_N)
	verify(
		await until(
			func():
				return (
					not listener.direction
					and not moon.direction
					and listener.pressings.mask == 3
					and listener.pressings.active == -1
				),
			3.
		),
		"visitor leaves with own two unplayed sides"
	)
	verify(moon.pressings.active == 1 and moon.coins == listener.coins, "host keeps spinning")
	await together("private")
	var player = sun.player
	var station = sun.turntable
	look_from(sun, station.deck.target(0))
	await create_timer(.32).timeout
	verify(
		station.hover == -1 and "Step closer" in station.hint,
		"distant sleeve in sight, out of reach"
	)
	await tap(panel, KEY_E)
	verify(
		not sun.street_scene.house.reel.visible and listener.pressings.active == -1,
		"distant sleeve cannot launch rehearsal"
	)
	if failures:
		return
	player.autopilot = Vector3.FORWARD
	var nearer = await until(func(): return player.global_position.z < -5.22, 2.)
	player.autopilot = Vector3.ZERO
	await create_timer(.34).timeout
	verify(nearer and player.is_on_floor(), "Sun walks closer on the apartment floor")
	await focus_slot(sun, 0)
	await tap(panel, KEY_E)
	verify(
		await until(func(): return listener.pressings.active == 0, 3.),
		"former visitor chooses own record"
	)
	verify(
		moon.pressings.active == 1 and listener.pressings.score == masters[0], "independent flats"
	)
	await together("separate")
	sun.stand.clear()
	await create_timer(.6).timeout
	verify(sun.turntable.beat < 0 and not sun.turntable.deck.visible, "listener leaves")
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	verify(sun.stand.begin(sun, false, "127.0.0.1", code, 29442, "*", true) == OK, "new socket")
	listener = sun.stand.jam
	listener.key_file = "user://sun_club.key"
	verify(
		await until(
			func():
				return (
					listener.seat > 2 and listener.pressings.active == 0 and sun.turntable.beat >= 0
				),
			6.
		),
		"key restores selection on new seat"
	)
	verify(
		(
			listener.pressings.score == masters[0]
			and listener.coins == 8
			and moon.pressings.active == 1
		),
		"restart keeps selection and balance"
	)


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_pressings",
		"scope":
		"Two cities, one process, two TCP clients, staged entry, simulated controls, visitor bus.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"drift": drift,
		"notes": amount,
		"status": "PASS" if not failures else "FAIL"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
