extends "v4_club.gd"


## One renderer and seven other club connections, each with a separate
## household key. Only the choir of pipes and bells goes onto the recording.
class Seat:
	extends "res://showcase/v4/club.gd"
	var index = 0
	var position = Vector3.ZERO
	var notes = []

	func household_key_path():
		return "user://orchestra%d.key" % index

	func advance(delta):
		if net:
			step(
				delta,
				["street", position, -PI * .5, false],
				[index * 4 + 1, 3 + index % 3, index % 6, index % 5, index % 4],
				0.
			)
			for id in footfalls:
				notes.append([id, footfalls[id]])


var players = []
var levels = []


func _process(delta):
	for peer in players:
		peer.advance(delta)
	return false


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_court_band",
				"scope": "Eight club sockets on loopback, one rendered game, two recorded banks",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"recordings": levels,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	file.close()


func duet():
	demo._finish_roof(false)
	await create_timer(8.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var w = demo.street_scene.house.exterior
	var b = w.service.commons
	var band = demo.stand
	var h = band.jam
	demo.street_scene.house.next_practice = 99999.
	verify(b.installed and b.organ.installed, "court ready for eight")
	if failures:
		return
	await place(w, Vector3(93, .11, 41), Vector3(86, 1.46, 41))
	for i in 7:
		var peer = Seat.new()
		peer.index = i
		peer.position = (
			Vector3(87.26, 0, 35. + 3. * i) if i < 5 else Vector3(108., 0., 37. + (i - 5) * 9.)
		)
		players.append(peer)
		verify(
			peer.connect_club("127.0.0.1", FileAccess.get_file_as_string(folder + "/invite")) == OK,
			"client %d socket" % (i + 2)
		)
		await create_timer(.15).timeout
	verify(
		await until(
			func():
				return band.actors.size() == 7 and players.all(func(s): return s.roster.size() == 8),
			7.
		),
		"eight seats see each other"
	)
	if not failures:
		await perform(w, b, band, h)
	for guest_player in players:
		guest_player.stop()
	verify(
		await until(func(): return h.count == 1 and band.actors.is_empty(), 5.),
		"all seven departures clear"
	)


func perform(w, b, band, h):
	await shot("players")
	await record_set(b, true)
	var spectator = players[5]
	verify(
		spectator.notes.size() == 12 and players[6].notes == spectator.notes,
		"both gallery visitors received identical twelve strikes"
	)
	for i in 5:
		verify(
			players[i].notes.all(func(n): return n[0] != players[i].seat),
			"no echo to musician " + str(i)
		)
	await place(w, Vector3(107., .11, 42), Vector3(112., 2., 42))
	await record_set(b, false)
	var worker = players[2]
	var listener = players[6]
	var before = listener.notes.size()
	var key = worker.seat
	h.privacy(KEY_BRACKETRIGHT, key)
	verify(
		await until(func(): return not band.actors.has(key) and not worker.roster.has(h.seat), 4.),
		"block works in both directions"
	)
	verify(h.count == 8 and band.actors.size() == 6, "other players stay in the room")
	worker.position.x = 88.4
	await create_timer(.42).timeout
	verify(
		listener.notes.size() == before + 1 and listener.notes[-1] == [key, 2],
		"unblocked listener still hears musician"
	)
	verify(
		b.pulses.max() == 0. and not b.bells[2].playing, "blocked player cannot ring the local bell"
	)
	h.privacy(KEY_BRACKETLEFT, 0)
	h.privacy(KEY_BRACKETLEFT, 0)
	verify(await until(func(): return band.actors.has(key), 5.), "restore via confirmation")
	await create_timer(.3).timeout
	verify(b.pulses.max() == 0., "no stale music on restore")
	worker.position.x = 87.26
	await create_timer(.3).timeout
	worker.position.x = 88.4
	verify(await until(func(): return b.flashes[2].visible, 1.), "new step audible after restore")
	verify(
		w.galleries.piano.pending.is_empty() and w.galleries.piano.phrase.is_empty(),
		"no audience phrase awarded"
	)
	verify(
		players.all(func(s): return s.seat > 1 and s.message == ""), "all guests remain connected"
	)


func record_set(b, bass):
	var title = "pipes" if bass else "bells"
	var bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, "CourtProbe")
	AudioServer.set_bus_send(bus, "Music")
	var tap = AudioEffectRecord.new()
	tap.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus, tap)
	var voices = b.organ.reeds if bass else b.bells
	for node in voices:
		node.bus = "CourtProbe"
	tap.set_recording_active(true)
	var notes = [0, 1, 3, 2, 4, 3, 1, 2, 3, 1, 4, 0]
	var start = Time.get_ticks_msec()
	var stamps = []
	for k in notes:
		players[k].position.x = 88.4
		var heard = await until(func(): return b.pulses[k] > .55 and voices[k].playing, 1.)
		if heard:
			stamps.append(Time.get_ticks_msec() - start)
		await create_timer(.156).timeout
		players[k].position.x = 87.26
		await create_timer(.174).timeout
	await create_timer(.78).timeout
	verify(stamps.size() == notes.size(), title + " all twelve live attacks")
	tap.set_recording_active(false)
	var wav = tap.get_recording()
	for node in voices:
		node.bus = "Music"
	AudioServer.remove_bus(bus)
	verify(
		(
			wav != null
			and wav.get_length() > 4.
			and wav.save_to_wav(folder + "/" + title + ".wav") == OK
		),
		"save the " + title + " bus"
	)
	if wav == null:
		return
	var data = wav.data
	var peak = 0
	var occupied = 0
	for frame in range(0, data.size() - 1, 2):
		var level = absi(data.decode_s16(frame))
		peak = maxi(peak, level)
		if level > 16:
			occupied += 1
	print("MIX ", title, " peak ", peak, " samples ", occupied, " attacks ", stamps)
	verify(
		peak > 128 and peak < 32767 and occupied > 8000, title + " clear signal without clipping"
	)
	levels.append(
		{"part": title, "peak": peak, "samples": occupied, "timing_ms": stamps, "order": notes}
	)
