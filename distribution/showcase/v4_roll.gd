extends "v4_club.gd"


func duet():
	var band = demo.stand
	var j = band.jam
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await press(KEY_F8)
	await press(KEY_COMMA)
	await press(KEY_ENTER)
	await press(KEY_F8)
	verify(await until(func(): return j.owned == 32 and j.coins == 2, 3.), "purchase mechanism")
	var at = demo.player.global_position
	mark("spot", JSON.stringify([at.x, at.y, at.z]))
	verify(await until(func(): return j.roster.has(2), 6.), "guest reaches roof")
	await press(KEY_BRACKETLEFT)
	await press(KEY_V)
	verify(await until(func(): return j.kind == j.VISIT, 4.), "guest accepts visit")
	if failures:
		return
	demo._finish_roof(false)
	await create_timer(9.).timeout
	var h = demo.street_scene.house
	h.next_practice = 99999.
	h.enter(true)
	await create_timer(1.).timeout
	await place(h, Vector3(1.96, 10.29, -3.15), Vector3(.18, 11.51, -3.15))
	verify(await until(func(): return j.home and j.shared and j.voices == 4, 4.), "visitor in 4B")
	await press(KEY_F8)
	await press(KEY_ENTER)
	verify(await until(func(): return j.placed == 32 and j.decor == 32, 3.), "mount instrument")
	await press(KEY_H)
	verify(j.editing, "open punch editor")
	if failures:
		trace(j)
		return
	for key in [
		KEY_1,
		KEY_3,
		KEY_PERIOD,
		KEY_2,
		KEY_PERIOD,
		KEY_4,
		KEY_PERIOD,
		KEY_6,
		KEY_PERIOD,
		KEY_0,
		KEY_COMMA,
		KEY_5
	]:
		await press(key)
		await until(func(): return not j.processing_order and j.command.is_empty(), 3.)
	verify(j.roll.slice(0, 5) == PackedByteArray([5, 2, 8, 48, 0]), "two chords and a rest")
	await shot("punch")
	await press(KEY_H)
	await press(KEY_U)
	verify(
		await until(func(): return j.voices == 7 and FileAccess.file_exists(folder + "/duet"), 4.),
		"both consent and receive both rolls"
	)
	var model = demo.keepsake
	verify(
		model.player_box.visible and model.pegs[0].visible and model.pegs[3].visible,
		"both pin colours"
	)
	await shot("counterpoint")
	var bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, "RollQA")
	AudioServer.set_bus_send(bus, "Music")
	var capture = AudioEffectRecord.new()
	capture.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus, capture)
	for row in model.bells:
		for bell in row:
			bell.bus = "RollQA"
	capture.set_recording_active(true)
	var heard = model.played.duplicate()
	await create_timer(4.6).timeout
	verify(model.played[0] > heard[0] and model.played[1] > heard[1], "both octaves trigger")
	capture.set_recording_active(false)
	var wav = capture.get_recording()
	verify(
		wav and wav.get_length() > 4. and wav.save_to_wav(folder + "/duet.wav") == OK,
		"capture both parts"
	)
	for row in model.bells:
		for bell in row:
			bell.bus = "Music"
	AudioServer.remove_bus(bus)
	await press(KEY_P)
	heard = model.played.duplicate()
	await create_timer(1.3).timeout
	verify(not j.listening and model.played == heard, "local quiet")
	await press(KEY_P)
	await press(KEY_U)
	verify(
		await until(
			func():
				return (
					FileAccess.file_exists(folder + "/withdrawn") and j.voices == 4 and not j.shared
				),
			5.
		),
		"withdrawal and guest disconnect"
	)
	verify(j.roll[0] == 5 and j.roll[16] == 0, "personal score intact")
	await shot("alone")
