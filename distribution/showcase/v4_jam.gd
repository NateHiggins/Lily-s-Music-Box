extends "v4_walk.gd"
const Jam = preload("res://showcase/v4/plaza.gd")
var band = []
var points = []


func _process(delta):
	for j in band.size():
		band[j].step(delta, points[j], [27 + j, 4, 2, j % 6, 0], 0.)
	return false


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	await shot("menu")
	await press(KEY_4)
	var b = demo.stand
	var h = b.jam
	verify(h.net and h.hosting and not demo.table.mode, "jam host via menu")
	if not h.net:
		quit(4)
		return
	var base = demo.player.global_transform
	for j in 15:
		var peer = Jam.new()
		var spot = base * Vector3((j % 5 - 2) * 1.28, 0, -3.8 - floorf(j / 5.) * 1.7)
		points.append(["roof", spot, base.basis.get_euler().y + PI, j % 2 == 1])
		peer.start(false, "127.0.0.1", h.code)
		peer.pattern = 1 << (j % 8)
		peer.instrument = j % 4
		peer.dancing = true
		band.append(peer)
	verify(await until(func(): return b.actors.size() == 15, 8.), "render 15 neighbours")
	# Build a playable eight-step arrangement using all four voices.
	var parts = [
		[1, 1],
		[1, 16],
		[1, 128],
		[2, 8],
		[2, 32],
		[2, 64],
		[0, 128],
		[3, 17],
		[3, 68],
		[3, 170],
		[0, 2],
		[0, 8],
		[0, 32],
		[3, 64],
		[3, 128]
	]
	verify(
		await until(func(): return band.all(func(peer): return peer.seat >= 2), 5.),
		"all guests received seats"
	)
	for peer in band:
		if peer.seat >= 2:
			var part = parts[peer.seat - 2]
			peer.instrument = part[0]
			peer.pattern = part[1]
	verify(await until(func(): return score_matches(h, parts), 5.), "host has every arranged part")
	await shot("roofjam")
	await record_band(b)
	verify(b.played >= 3, "music pulses")
	await press(KEY_9)
	await press(KEY_1)
	await press(KEY_8)
	await press(KEY_F7)
	verify(
		(
			h.instrument == 1
			and h.pattern == 129
			and h.dancing
			and band[2].roster.get(1, []) == h.here
		),
		"score and dance replicated"
	)
	await first_person()
	await press(KEY_BRACKETLEFT)
	await press(KEY_BRACKETRIGHT)
	verify(b.selected > 1 and b.actors.size() == 14, "local hide")
	await press(KEY_BRACKETRIGHT)
	verify(b.actors.size() == 15, "local unhide")
	await press(KEY_F5)
	await create_timer(.7).timeout
	verify(paused and band[2].roster[1][7], "away status")
	await press(KEY_ESCAPE)
	await press(KEY_0)
	verify(
		h.pattern == 0 and not demo.gloves.jam_part.visible and not paused,
		"clear pattern and resume"
	)
	await closeups(b, base)
	demo._finish_roof(false)
	await create_timer(5.).timeout
	verify(b.actors.is_empty(), "remove rooftop actors on street")
	base = demo.player.global_transform
	for j in 7:
		points[j] = [
			"street", base * Vector3((j - 3) * 1.1, 0, -5), base.basis.get_euler().y + PI, true
		]
	await create_timer(1.3).timeout
	verify(b.actors.size() == 7, "seven reappear on street")
	await shot("streetjam")
	await excursion(b, h)
	await press(KEY_F4)
	await press(KEY_1)
	verify(not h.net and b.actors.is_empty() and demo.table.mode == 1, "return solo")
	for peer in band:
		peer.stop()
	band.clear()
	var host = Jam.new()
	verify(host.start(true, "", "", Jam.PORT, "127.0.0.1") == OK, "visitor fixture")
	band.append(host)
	# The return platform is outside the original street spawn radius.
	base = demo.player.global_transform
	points[0] = ["street", base * Vector3(0, 0, -2.6), base.basis.get_euler().y + PI, true]
	host.pattern = 85
	await press(KEY_F4)
	await press(KEY_5)
	await type_digits("127.0.0.1")
	await press(KEY_ENTER)
	verify(demo.bill.entering_code, "address accepted")
	await type_digits(host.code)
	await press(KEY_ENTER)
	h = b.jam
	verify(
		await until(func(): return h.seat == 2 and b.actors.has(1), 5.), "join jam from playbill"
	)
	await press(KEY_2)
	verify(
		host.roster.get(2, []).size() == 9 and host.roster[2][5] == 2, "guest writes second beat"
	)
	await shot("joined")
	host.stop()
	band.clear()
	verify(
		await until(func(): return not h.seat and b.actors.is_empty(), 5.), "host exit clears stage"
	)
	await press(KEY_F4)
	await press(KEY_0)
	verify(not h.net and not demo.table.mode, "close disconnected jam")
	_save_checks()
	quit(failures)


func type_digits(value):
	for c in value:
		var e = InputEventKey.new()
		e.pressed = true
		e.keycode = c.unicode_at(0)
		e.physical_keycode = e.keycode
		e.unicode = e.keycode
		Input.parse_input_event(e)
		await process_frame
		e = e.duplicate()
		e.pressed = false
		Input.parse_input_event(e)
		await process_frame


func excursion(b, h):
	var rail = demo.street_scene.house.exterior.railway
	var express = b.express
	verify(rail.link == express and express.available, "music timetable installed")
	h.clock = ceilf(h.clock / 72.) * 72. + 1.
	await place(rail, Vector3(79, 16.8, 5.87), Vector3(79, 18, 9.2))
	Input.action_press("move_forward")
	var queued = await until(func(): return express.ticket == 0, 2.)
	Input.action_release("move_forward")
	verify(queued, "queue at Eastern Plaza")
	Input.action_press("move_back")
	var cancelled = await until(func(): return express.ticket == -1, 1.5)
	Input.action_release("move_back")
	verify(cancelled and not rail.riding, "step back to cancel")
	await place(rail, Vector3(79, 16.8, 5.87), Vector3(79, 18, 9.2))
	Input.action_press("move_forward")
	var boarded = await until(func(): return rail.riding, 10.)
	Input.action_release("move_forward")
	verify(boarded, "join scheduled departure")
	if not boarded:
		print(
			"MISSED ",
			express.service,
			express.ticket,
			express.queued,
			rail.hint,
			rail.player.global_position
		)
		return
	for j in band.size():
		points[j] = ["car", express.spot(band[j].seat), PI * .5, true]
	var before = b.played
	await create_timer(5.).timeout
	verify(b.actors.size() == band.size() and b.played > before, "music and company aboard")
	verify(demo.book.owns(8) and demo.book.owns(18), "train costumes earned")
	aim(rail.cab, Vector3(3, 1.34, 0))
	await shot("riders")
	await create_timer(8.).timeout
	var fitted = true
	for peer in band:
		var actor = b.actors.get(peer.seat)
		if (
			not actor
			or rail.cab.to_local(actor.global_position).distance_to(express.spot(peer.seat)) > .18
		):
			fitted = false
	verify(fitted, "riders stay in place through curve")
	await shot("curve")
	verify(await until(func(): return not rail.riding and rail.at_far, 22.), "arrive together")
	for j in band.size():
		points[j] = ["overlook", rail.deck.to_global(Vector3(j - 3, 0, -5)), 0., false]
	await create_timer(.7).timeout
	verify(b.actors.size() == band.size() and h.here[0] == "overlook", "platform reunion")
	aim(rail.deck, Vector3(0, 1.42, 0))
	Input.action_press("move_forward")
	boarded = await until(func(): return rail.riding, 13.)
	Input.action_release("move_forward")
	verify(boarded, "scheduled return")
	if boarded:
		await create_timer(1.).timeout
		verify(b.actors.is_empty(), "leave non-riders behind")
		verify(
			await until(func(): return not rail.riding and not rail.at_far, 39.), "back at plaza"
		)


func record_band(b):
	# Tap only the jam voices before they pass through the normal music bus.
	var bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, "JamProbe")
	AudioServer.set_bus_send(bus, "Music")
	var tap = AudioEffectRecord.new()
	tap.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus, tap)
	for node in b.instruments:
		node.bus = "JamProbe"
	var banks = {}
	tap.set_recording_active(true)
	for i in 100:
		await create_timer(.065).timeout
		for j in b.instruments.size():
			if b.instruments[j].playing:
				banks[j >> 3] = true
	tap.set_recording_active(false)
	var wav = tap.get_recording()
	verify(banks.size() == 4, "all four instrument banks active")
	verify(
		wav != null and wav.get_length() > 6. and wav.save_to_wav(folder + "/rooftop.wav") == OK,
		"capture rooftop mix"
	)
	for node in b.instruments:
		node.bus = "Music"
	AudioServer.remove_bus(bus)


func score_matches(h, parts):
	for i in parts.size():
		var row = h.roster.get(i + 2, [])
		if not row or row[8] != parts[i][0] or row[5] != parts[i][1]:
			return false
	return true


func closeups(stage, base):
	var old_camera = demo.player.camera.rotation
	for j in band.size():
		points[j][0] = "street" if j > 0 else "roof"
	var soloist = band[0]
	soloist.dancing = false
	soloist.pattern = 85
	points[0][3] = false
	points[0][1] = base * Vector3(0, 0, -1.68)
	await create_timer(.9).timeout
	var actor = stage.actors.get(soloist.seat)
	if not actor:
		verify(false, "soloist visible")
		return
	aim(actor, Vector3(0, .89, 0))
	for bank in 4:
		soloist.instrument = bank
		verify(
			await until(
				func(): return actor.playing and actor.voice == bank and actor.rig.visible, 2.
			),
			"visible instrument " + str(bank)
		)
		await create_timer(.4).timeout
		await shot("instrument" + str(bank))
	points[0][3] = true
	verify(await until(func(): return not actor.rig.visible, 2.), "hands free to wave")
	points[0][3] = false
	soloist.pattern = 0
	await create_timer(.3).timeout
	verify(not actor.rig.visible, "rest hides instrument")
	demo.player.camera.rotation = old_camera
	demo.player.global_rotation.y = base.basis.get_euler().y
	for point in points:
		point[0] = "roof"
	await create_timer(.8).timeout


func first_person():
	var part = demo.gloves.jam_part
	for voice in [1, 2, 3, 0]:
		if voice != 1:
			await press(KEY_9)
		verify(
			await until(
				func(): return part.visible and part.voice == voice and part.entry == 1., 3.
			),
			"local instrument " + str(voice)
		)
		await shot("player" + str(voice))
	var base = demo.player.global_transform
	var eye = demo.player.camera.transform
	demo._set_scope(true)
	verify(
		await until(func(): return demo.gloves.gesture == "lens" and not part.visible, 2.),
		"telescope takes hands"
	)
	await shot("telescope")
	demo._set_scope(false)
	demo.player.global_transform = base
	demo.player.camera.transform = eye
	await press(KEY_9)
	verify(await until(func(): return part.visible and part.voice == 1, 3.), "resume bass")
