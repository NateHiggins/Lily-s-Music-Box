extends "v4_two_views.gd"
## One city and one independent club listener. Approach to the upper platform
## staged. Ordinary controls from the boarding stripe to the desk and back.
var desk
var rail
var deck
var point = Vector3(0., 1.54, -10.)
var listener
var peak_gap = 0.
var contacts = 0
var onset = 0.
var received_call = 0


func displayed():
	var code = 0
	for i in 4:
		var pitch = desk.panel.LETTERS.find(desk.panel.slugs[i].text)
		if pitch < 0 or pitch > 3:
			return -1
		code |= (pitch * 2 + 1) << (6 * i)
	return code


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	await press(KEY_0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	demo._finish_roof(false)
	await create_timer(9.).timeout
	rail = demo.street_scene.house.exterior.railway
	deck = rail.deck
	desk = demo.street_scene.songpost.tower
	verify(is_instance_valid(desk) and not desk.on_desk, "tower mounted before train")
	if not failures:
		await outbound()
	if not failures:
		await shifts()
	if not failures:
		await broadcast()
	if not failures:
		await inbound()
	mark("end")
	_save_checks()
	quit(failures)


func outbound():
	await place(rail, Vector3(79, 16.8, 5.87), Vector3(79, 18, 9.2))
	Input.action_press("move_forward")
	var boarded = await until(func(): return rail.riding, 4.)
	Input.action_release("move_forward")
	verify(boarded, "board free car at Eastern Plaza")
	if not boarded:
		return
	aim(rail.cab, Vector3(1., 2., -4.))
	await create_timer(19.).timeout
	aim(deck, Vector3(0., 7., -10.))
	await create_timer(.38).timeout
	await shot("approach")
	verify(
		await until(func(): return rail.at_far and not rail.riding, 12.), "car arrives at Overlook"
	)
	aim(deck, point)
	await create_timer(.45).timeout
	await shot("arrival")
	verify(
		deck.global_position.distance_to(Vector3(145.668, 16.68, 129.)) < .025,
		"host and late guest landing match"
	)
	var floor_space = AABB(Vector3(-10., .08, -6.1), Vector3(20., 2.4, 4.42))
	var studio = AABB(Vector3(-4.5, .08, -12.15), Vector3(9., 3., 5.96))
	var conflicts = []
	var horizon = demo.world.find_child("CityHorizon", true, false)
	for part in horizon.find_children("*", "MeshInstance3D", true, false):
		if not part.has_meta("v2_city_horizon_building"):
			continue
		var room = deck.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		if room.intersects(studio) or room.intersects(floor_space):
			conflicts.append(part.name)
	verify(conflicts.is_empty(), "no city shell inside platform or studio")
	if conflicts:
		print("TOWER conflicting building ", conflicts)
	await walk_to(deck, Vector2(-7., -3.7))
	aim(deck, Vector3(0., 3.65, -8.96))
	await create_timer(.4).timeout
	await shot("spire")
	await walk_to(deck, Vector2(0., -3.78))
	await walk_to(deck, Vector2(0, -5.6))
	aim(deck, point)
	await shot("door")
	await walk_to(deck, Vector2(0, -7.93))
	aim(deck, point)
	verify(await until(func(): return desk.notes.size() == 4, 3.), "walk through original guard")
	verify(demo.district() == "overlook" and desk.on_desk, "part of the Overlook")


func choose(i, photo = ""):
	var button = desk.panel.keys[i]
	aim(deck, button.position)
	await create_timer(.115).timeout
	verify(desk.panel.aim(demo.player.camera) == i, "aim " + desk.panel.LETTERS[i])
	var input = InputEventKey.new()
	input.keycode = KEY_E
	input.physical_keycode = KEY_E
	input.pressed = true
	Input.parse_input_event(input)
	await process_frame
	input = input.duplicate()
	input.pressed = false
	Input.parse_input_event(input)
	await create_timer(.207).timeout
	if desk.moving() and desk.down == i and demo.gloves.gesture == "shop_tap":
		contacts += 1
		peak_gap = maxf(peak_gap, desk.contact.distance_to(button.global_position))
	if photo:
		await shot(photo)
	await create_timer(.24).timeout


func pad_press(id):
	var e = InputEventJoypadButton.new()
	e.button_index = id
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await create_timer(.23).timeout


func shifts():
	var bag = demo.errands
	var coins = bag.pennies
	await walk_to(deck, Vector2(-2.89, -8.14))
	for i in 3:
		demo.preview_clock.seek([480., 1050., 1410.][i])
		aim(deck, Vector3(-3.15, 1.06, -10.6))
		await create_timer(.43).timeout
		verify(desk.shift == i and desk.announcer.visible, "on duty " + desk.ROSTER[i])
		await shot("operator" + str(i))
	await walk_to(deck, Vector2(0, -7.98))
	aim(deck, point)
	await create_timer(.43).timeout
	await shot("desk")
	var before = desk.attacks
	await choose(5)
	await create_timer(1.73).timeout
	verify(desk.attacks >= before + 4, "PLAY repeats all four pitches")
	await choose((desk.notes[0] + 1) % 4)
	verify(not desk.done and desk.mood == 3, "wrong note lets you retry")
	await choose(4)
	verify(not desk.tune and bag.pennies == coins, "AIR needs all four notes")
	var correct = desk.notes[0]
	aim(deck, desk.panel.keys[(correct + 1) % 6].position)
	await process_frame
	await pad_press(JOY_BUTTON_DPAD_LEFT)
	verify(desk.pad_key == correct, "pad selects previous key")
	await pad_press(JOY_BUTTON_A)
	verify(desk.done == 1, "pad echoes first note")
	await pad_press(JOY_BUTTON_B)
	verify(desk.pad_key == -1, "pad releases desk")
	if failures:
		return
	for i in range(1, 4):
		await choose(desk.notes[i], "hand" if i == 1 else "")
	verify(desk.done == 4 and bag.pennies == coins, "four correct waits for AIR")
	var personal = desk.packed_call()
	await choose(4)
	verify(bag.pennies == coins + 1 and desk.tune != 0, "one personal station fee")
	aim(deck, point)
	await create_timer(.83).timeout
	await shot("monitor")
	verify(desk.on_air, "local monitor sounds")
	verify(displayed() == personal, "windows hold the local broadcast")
	verify("+1¢" in desk.prompt(), "payment still visible on air")
	verify(await until(func(): return not desk.on_air, 5.), "monitor finishes")
	verify(displayed() == desk.packed_call() and displayed() != personal, "new call after reply")
	for i in 4:
		await choose(desk.notes[i])
	await choose(4)
	verify(bag.pennies == coins + 1, "same operator pays once")
	verify(contacts >= 10 and peak_gap < .04, "glove reaches moving controls")
	print("TOWER glove presses ", contacts, " greatest gap ", peak_gap)
	await walk_to(deck, Vector2(0, -4.4))
	verify(not desk.on_desk and not desk.playback, "leaving stops monitor")


# Simulate the exact frame when the local clock runs ahead of the station
# and the inverse when a fresh score arrives before the clock catches up.
func boundary_checks():
	var dial = preload("res://showcase/v4/club.gd").new()
	dial.radio_bar = 3
	dial.clock = 16.04
	verify(dial.radio_beat() == 63, "previous disc waits for the station packet")
	dial.radio_bar = 4
	dial.clock = 15.98
	verify(dial.radio_beat() == 64, "first beat belongs to the incoming call")
	dial.clock = 20.04
	verify(dial.radio_beat() == 79, "the call cannot steal the returning disc's beat")


# Compare the four possible fundamentals in each recorded half-second.
# Testing play events alone missed a first note stolen by the prior disc.
func audible_notes(wav):
	var samples = wav.data
	var rate = wav.mix_rate
	var stride = 4 if wav.stereo else 2
	var result = ""
	var size = int(rate * .18)
	for note in 8:
		var start = int((onset + note * .5) * rate)
		if start < 0 or (start + size) * stride > samples.size():
			return ""
		var best = 0.
		var letter = "?"
		for key in 4:
			var hz = desk.Pit.HZ[key * 2]
			var tone = Vector2.ZERO
			for j in range(0, size, 4):
				var value = samples.decode_s16((start + j) * stride)
				var window = .5 - .5 * cos(TAU * j / size)
				tone += Vector2.from_angle(TAU * hz * j / rate) * value * window
			if tone.length_squared() > best:
				best = tone.length_squared()
				letter = desk.panel.LETTERS[key]
		result += letter
	return result


func broadcast():
	boundary_checks()
	await press(KEY_F4)
	verify(await enter("invite"), "join dedicated club on the platform")
	if failures:
		return
	var j = demo.stand.jam
	var wallet = demo.errands.pennies
	var previous = j.coins
	sun_client = Guest.new()
	panel.size = Vector2i(640, 360)
	panel.own_world_3d = true
	panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(panel)
	panel.add_child(sun_client)
	verify(
		sun_client.start(demo.orchestra, FileAccess.get_file_as_string(folder + "/invite")),
		"start independent listener"
	)
	sun_client.zone = "roof"
	sun_client.h.hide()
	sun_client.player.global_position = Vector3(0, 30, 0)
	listener = sun_client.j
	for source in sun_client.stand.instruments:
		var speaker = AudioStreamPlayer.new()
		speaker.stream = source.stream
		speaker.bus = "Music"
		sun_client.stand.add_child(speaker)
		sun_client.stand.receiver.append(speaker)
	verify(await until(func(): return listener.seat == 2, 4.), "second household seated")
	if failures:
		return
	await key(KEY_B)
	verify(
		await until(func(): return listener.tuned and listener.audience == 1, 4.),
		"listener opts into WORN"
	)
	await walk_to(deck, Vector2(0, -7.9))
	aim(deck, point)
	verify(
		await until(func(): return j.relay.ticket and desk.notes.size() == 4, 4.),
		"club deals a station call"
	)
	if failures:
		return
	await shot("live_desk")
	await choose((desk.notes[0] + 2) % 4)
	verify(not desk.done and j.relay.reply == 2, "server refuses missed pitch")
	await choose(desk.notes[0])
	verify(desk.done == 1, "first pitch")
	await walk_to(deck, Vector2(0, -6.55))
	verify(not desk.on_desk and not j.relay.ticket, "step back withdraws answer")
	await walk_to(deck, Vector2(0, -7.9))
	verify(
		await until(func(): return j.relay.ticket and desk.notes.size() == 4, 4.),
		"desk ready again"
	)
	if failures:
		return
	await press(KEY_F8)
	await press(KEY_ENTER)
	await press(KEY_F8)
	verify(
		j.coins == previous - 2 and j.owned == 1,
		"ordinary purchase reaches household while at desk"
	)
	verify(
		await until(func(): return j.relay.ticket and desk.notes.size() == 4, 4.),
		"fresh deal after purchase"
	)
	if failures:
		return
	var code = desk.packed_call()
	for i in 4:
		await choose(desk.notes[i])
		verify(desk.done == i + 1, "server acknowledges step " + str(i + 1))
	verify(not j.relay.tune and j.coins == previous - 2, "no broadcast or credit without AIR")
	if failures:
		return
	# Isolate only the second player's receiver, including the surrounding programme.
	var bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, "TowerReceiver")
	AudioServer.set_bus_send(bus, "Music")
	var tap = AudioEffectRecord.new()
	tap.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus, tap)
	for speaker in sun_client.stand.receiver:
		speaker.bus = "TowerReceiver"
	tap.set_recording_active(true)
	var stamp = Time.get_ticks_msec()
	await choose(4, "broadcast")
	verify(
		await until(func(): return j.relay.tune == code and j.coins == previous - 1, 3.),
		"club pays the operator once"
	)
	verify(demo.errands.pennies == wallet, "club leaves carpetbag alone")
	aim(deck, point)
	var live = await until(
		func(): return listener.source == 254 and listener.serial == code and desk.on_air, 10.
	)
	verify(live, "remote listener hears matching station call")
	if live:
		var before = desk.attacks
		var heard = sun_client.stand.played
		var elapsed = listener.clock - j.relay.air
		onset = (Time.get_ticks_msec() - stamp) / 1000. - elapsed
		received_call = listener.serial
		verify(displayed() == received_call, "console matches live radio")
		verify(
			elapsed >= -.15 and elapsed < .5, "transmitter and receiver agree within half a second"
		)
		await shot("air")
		await create_timer(2.6).timeout
		verify(
			desk.attacks >= before + 8 and sun_client.stand.played >= heard + 8,
			"both clients play bells and reply"
		)
	verify(
		await until(func(): return listener.source != 254 and not desk.on_air, 5.),
		"scheduled music resumes"
	)
	tap.set_recording_active(false)
	var wav = tap.get_recording()
	verify(
		wav != null and wav.get_length() > 3.8 and wav.save_to_wav(folder + "/receiver.wav") == OK,
		"record isolated radio output"
	)
	for speaker in sun_client.stand.receiver:
		speaker.bus = "Music"
	AudioServer.remove_bus(bus)
	var expected = ""
	for i in 4:
		expected += desk.panel.LETTERS[(code >> (6 * i + 1)) & 3]
	var heard_notes = audible_notes(wav) if wav else ""
	print("WORN expected ", expected, " twice, recorded ", heard_notes)
	verify(heard_notes == expected + expected, "all eight recorded notes agree with the console")
	verify(j.relay.cooldown > 0 and j.coins == previous - 1, "one fee on the clock")
	verify("Next fee" in desk.prompt(), "fee countdown visible after break")
	await walk_to(deck, Vector2(0, -4.2))
	verify(not desk.on_desk and not j.relay.active, "leaving restores the ordinary jam")
	listener.stop()
	await press(KEY_F4)
	await press(KEY_0)
	verify(not demo.stand.dedicated and not demo.stand.jam.net, "exit to personal play")


func inbound():
	await walk_to(deck, Vector2(1.15, -4.0))
	for i in 5:
		await walk_to(deck, Vector2(1.7 + i * 1.63, -4.))
	var piano = rail.ward.galleries.piano
	verify(piano.phrase == [4, 7, 12, 9, 2], "platform instrument intact")
	await walk_to(deck, Vector2(0, -3.83))
	aim(deck, Vector3(0, 1.5, 0))
	Input.action_press("move_forward")
	var aboard = await until(func(): return rail.riding, 4.)
	Input.action_release("move_forward")
	verify(aboard, "board return car")
	if not aboard:
		return
	await create_timer(.6).timeout
	verify(
		not desk.on_desk and not desk.playback and desk.announcer.visible,
		"operator remains visible as the train departs"
	)
	verify(await until(func(): return not desk.announcer.visible, 14.), "distant operator sleeps")
	verify(
		await until(func(): return not rail.riding and not rail.at_far, 35.),
		"back at Eastern Plaza"
	)
	await shot("home")


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_tower",
		"scope":
		"Upper platform staged, train both ways, scripted controller and second local WORN listener.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"status": "PASS" if not failures else "FAIL",
		"glove_contacts": contacts,
		"receiver_onset_seconds": onset,
		"receiver_call": received_call,
		"max_target_gap": peak_gap
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
