extends "v4_club.gd"


func duet():
	var b = demo.stand
	var jam = b.jam
	await press(KEY_B)
	verify(jam.tuned and jam.source == 255 and jam.audience == 1, "listen on opening night")
	if failures:
		return
	await shot("station")
	await shifted(KEY_B)
	verify(jam.choice == -1 and "No local record" in jam.notice, "empty venue cannot vote")
	var bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, "StationQA")
	AudioServer.set_bus_send(bus, "Music")
	var tap = AudioEffectRecord.new()
	tap.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus, tap)
	for voice in b.receiver:
		voice.bus = "StationQA"
	tap.set_recording_active(true)
	var next = jam.slot + 1
	var heard = {}
	var end = Time.get_ticks_msec() + 66000
	while jam.slot <= next and Time.get_ticks_msec() < end:
		await process_frame
		if jam.slot == next:
			for i in b.receiver.size():
				if b.receiver[i].playing:
					heard[i >> 3] = true
	tap.set_recording_active(false)
	var wav = tap.get_recording()
	verify(
		(
			heard.size() == 4
			and wav
			and wav.get_length() > 31.
			and wav.save_to_wav(folder + "/station.wav") == OK
		),
		"all four voices captured"
	)
	for voice in b.receiver:
		voice.bus = "Music"
	AudioServer.remove_bus(bus)
	await press(KEY_9)
	verify(not jam.tuned and jam.instrument == 1, "live bass replaces receiver")
	for k in [KEY_2, KEY_4, KEY_6, KEY_8]:
		await press(k)
	var at = demo.player.global_position
	mark("spot", JSON.stringify([at.x, at.y, at.z]))
	await press(KEY_F9)
	verify(
		await until(func(): return jam.record == 1 and jam.count == 1, 9.),
		"cut record and lose performer"
	)
	if failures:
		return
	await press(KEY_B)
	verify(
		jam.source == 255 and jam.here[5] == 0 and jam.pattern == 170,
		"current song held and live part parked"
	)
	await shifted(KEY_B)
	verify(jam.votes == 1 and jam.favourite == 0, "request the rooftop")
	await shot("request")
	await shifted(KEY_B)
	verify(jam.votes == 0, "withdraw")
	await shifted(KEY_B)
	verify(await until(func(): return jam.source == 0 and jam.serial == 1, 34.), "go on air")
	verify(
		jam.broadcast == jam.tracks and jam.choice != jam.slot and jam.votes == 0,
		"broadcast and reset requests"
	)
	await create_timer(3.).timeout
	mark("late")
	verify(
		await until(
			func(): return jam.audience == 2 and FileAccess.file_exists(folder + "/listening"), 4.
		),
		"cross-venue listener"
	)
	if failures:
		return
	var arrival = JSON.parse_string(FileAccess.get_file_as_string(folder + "/listening"))
	verify(
		(
			int(arrival[0]) == jam.slot
			and absf(arrival[1] - jam.clock) < .65
			and jam.roster.size() == 1
		),
		"same clock separate venues"
	)
	await shot("onair")
	var channels = {}
	for i in 30:
		await create_timer(.07).timeout
		for j in b.receiver.size():
			if b.receiver[j].playing:
				channels[j] = true
	verify(
		channels.size() == 2 and channels.has(8) and channels.has(17), "only recorded parts sound"
	)
	verify(await until(func(): return jam.audience == 1, 5.), "audience drops on departure")
	await press(KEY_B)
	verify(
		not jam.tuned and jam.here[5] == 170 and demo.gloves.jam_part.visible,
		"resume original live part"
	)
	await press(KEY_F10)
	verify(jam.playback and not jam.tuned, "local disc still works")


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_radio",
				"scope": "Club radio, local partner and late listener on loopback",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()
