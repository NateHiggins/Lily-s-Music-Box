extends "v4_city_pair.gd"
## File through the public cabinet, then cross to Radio Service.
## Record ONLY the independent rooftop receiver, never the room mix.
var dealer
var buyer
var pressbox
var song = 0
var air_step = []
var first = -1.
var finish_at = -1.
var banks = {}
var packet_slot = -1


func route_pair():
	demo.table.stop()
	sun.table.stop()
	sun.enamel_path = "user://sun_enamel.cfg"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	demo._finish_roof(false)
	verify(
		await until(
			func():
				return (
					demo.street_scene
					and demo.street_scene.songpost
					and demo.street_scene.phase == demo.street_scene.Phase.WALK
				),
			24.
		),
		"street access"
	)
	if failures:
		return
	demo.street_scene.house.next_practice = 99999.
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	for city in [demo, sun]:
		var band = city.stand
		verify(
			band.begin(city, false, "127.0.0.1", code, 29442, "*", true) == OK, "join local club"
		)
		if city == sun:
			band.jam.key_file = "user://sun_club.key"
		verify(await until(func(): return band.jam.seat > 0, 8.), "private seat registered")
	dealer = demo.stand.jam
	buyer = sun.stand.jam
	verify(dealer.seat == 1 and buyer.seat == 2, "two independent client credentials")
	if not failures:
		await tap(panel, KEY_B)
		verify(
			buyer.tuned and not dealer.tuned and buyer.source == 255, "only Sun listens on the roof"
		)
		await compose()
	if not failures:
		await studio()
	if not failures:
		await listen()
	demo.stand.clear()
	sun.stand.clear()
	verify(FileAccess.get_sha256(guest_file) == guest_digest, "listener campaign untouched")


func compose():
	var w = demo.street_scene.house.exterior
	var postal = demo.street_scene.songpost
	var cabinet = postal.booths[0]
	var goal = cabinet.to_global(Vector3(0, 1.42, .58))
	var start = w.to_local(cabinet.to_global(Vector3(0, .09, 3.94)))
	var stop = w.to_local(cabinet.to_global(Vector3(0, 0, 2.18)))
	await place(w, start, w.to_local(goal))
	await walk_to(w, Vector2(stop.x, stop.z))
	verify(
		await until(func(): return postal.active == 1 and postal.available(), 4.),
		"reached Loading Yard keys"
	)
	if failures:
		return
	var before = postal.draft
	for k in [0, 2, 10, 10]:
		look_from(demo, postal.button(k))
		verify(
			await until(func(): return postal.key == k and not postal.moving(), 1.5),
			"selected key " + str(k)
		)
		await tap(root, KEY_E)
		if k == 10 and postal.armed > 0.:
			verify(not dealer.post.own_id, "unsigned roll is still private")
	song = postal.draft
	verify(song != before and dealer.post.valid(song), "new eight-step melody")
	verify(
		await until(func(): return dealer.post.own_id and dealer.post.own_tune == song, 3.),
		"song listed by the maker"
	)
	await together("composer")


func studio():
	var hall = demo.parked_bar.post.resident_hall
	var shops = hall.shops
	var frame = hall.global_transform.affine_inverse() * shops.doors[6].global_transform
	var centre = frame * Vector3.RIGHT
	locate(demo, hall, centre + frame.basis.z * 1.16 + Vector3.UP * .06)
	look_from(demo, hall.to_global(centre - frame.basis.z * 2. + Vector3.UP * 1.5))
	verify(
		await until(func(): return demo.district() == "arcade" and shops.studio != null, 6.),
		"arrival outside Radio Service"
	)
	if failures:
		return
	await create_timer(.55).timeout
	await walk_to(hall, Vector2(18.97, 52.58))
	pressbox = shops.studio
	var desk = pressbox.console
	look_from(demo, desk.to_global(desk.targets[1]))
	verify(
		await until(
			func():
				return dealer.studio.ready and dealer.studio.tune == song and pressbox.feeling == 1,
			5.
		),
		"same card present in studio"
	)
	if failures:
		print("STUDIO at ", dealer.here[1], " ", dealer.studio.tune, " vs ", song)
		return
	verify(dealer.coins == 4 and buyer.coins == 4, "filing costs neither visitor a penny")
	await until(func(): return fposmod(dealer.clock, 32.) < 24., 10.)
	await tap(root, KEY_E)
	verify(pressbox.armed > 0., "personal approval before sharing")
	await create_timer(.22).timeout
	await tap(root, KEY_E)
	verify(
		await until(func(): return dealer.studio.state == dealer.studio.State.QUEUED, 2.),
		"club accepted the spot"
	)
	look_from(demo, desk.to_global(Vector3(0., 1.51, .31)))
	packet_slot = dealer.slot + 1
	await together("standby")


func listen():
	var band = sun.stand
	var bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, "SunReceiver")
	AudioServer.set_bus_send(bus, "Music")
	var recorder = AudioEffectRecord.new()
	recorder.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus, recorder)
	for voice in band.receiver:
		voice.bus = "SunReceiver"
	var near = await until(func(): return buyer.clock >= packet_slot * 32. - 2.2, 36.)
	verify(near, "reach scheduled boundary on listener clock")
	if near:
		await tap(panel, KEY_F1)
		recorder.set_recording_active(true)
		var end = Time.get_ticks_msec() + 11000
		var captured = false
		var identical = true
		var clocks = true
		while buyer.clock < packet_slot * 32. + 5.8 and Time.get_ticks_msec() < end:
			await process_frame
			var phase = buyer.clock - packet_slot * 32.
			if buyer.source != 254:
				if first >= 0. and finish_at < 0.:
					finish_at = phase
				continue
			if first < 0.:
				first = phase
			identical = identical and buyer.serial == song and buyer.slot == packet_slot
			clocks = clocks and absf(dealer.clock - buyer.clock) < .35
			var step = int(band.last) % 128
			if not air_step.has(step):
				air_step.append(step)
			for i in band.receiver.size():
				if band.receiver[i].playing and phase > .55:
					banks[i >> 3] = true
			if not captured and phase >= 1.7:
				await shot("broadcast")
				var image = panel.get_texture().get_image()
				verify(
					image.save_jpg(folder + "/broadcast_guest.jpg", .94) == OK,
					"rooftop camera captured"
				)
				captured = true
		recorder.set_recording_active(false)
		var wav = recorder.get_recording()
		verify(
			wav and wav.get_length() > 6. and wav.save_to_wav(folder + "/roof.wav") == OK,
			"separate receiver audio recorded"
		)
		verify(
			captured and identical and clocks,
			"listener hears the posted arrangement on a shared clock"
		)
		verify(
			first >= -.15 and first < .42 and finish_at >= 3.8 and finish_at < 4.45,
			"two bars then normal WORN"
		)
		verify(
			air_step.size() >= 14 and banks.size() == 4,
			"bells, bass, clarinet and brushes reach Sun"
		)
		verify(
			buyer.source == 255 and buyer.tuned and buyer.roster.size() == 1,
			"WORN resumes without exposing the studio pose"
		)
		verify(
			(
				not buyer.post.own_id
				and not buyer.post.last
				and buyer.coins == 4
				and dealer.coins == 4
			),
			"hearing a tune never transfers it or money"
		)
		print(
			"WORN PROGRAMME ",
			song,
			" at ",
			packet_slot,
			" starts ",
			first,
			" ends ",
			finish_at,
			" beats ",
			air_step,
			" banks ",
			banks
		)
	for voice in band.receiver:
		voice.bus = "Music"
	AudioServer.remove_bus(bus)


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_worn_pair",
		"scope": "Two cities, one PC and process, staged entrances and separate sockets.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"card": song,
		"slot": packet_slot,
		"first": first,
		"resume": finish_at,
		"beat_indices": air_step,
		"banks": banks.keys(),
		"status": "PASS" if not failures else "FAIL"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
