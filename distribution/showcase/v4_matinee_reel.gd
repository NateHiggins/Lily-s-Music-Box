extends "v4_walk.gd"
## One local floor. Step into all scores at nonzero offsets, then leave and
## reuse the same room. This isolates the transport from network admission.
var samples = []


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.ready_for_input, 220.):
		quit(3)
		return
	await press(KEY_1)
	demo._finish_roof(false)
	await create_timer(8.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var road = demo.street_scene
	await place(road.bar, Vector3(4.875, .11, 27.), Vector3(4.875, 1.55, 29.))
	if not demo.bar_scene:
		road._enter()
	verify(
		await until(
			func(): return demo.district() == "bar" and demo.bar_scene.post.can_start_song(), 9.
		),
		"open bar"
	)
	if not failures:
		await season(demo.bar_scene)
		if not failures:
			await interrupted(demo.bar_scene)
	_save_checks()
	quit(failures)


func season(room):
	var bill = load("res://showcase/v4/matinee.gd").new()
	for slot in 24:
		var within = slot % 12
		var start = floori(slot / 12.) * 1230 + (0 if not within else 240 + 90 * (within - 1)) + 45
		var song = (slot + 11) % 12
		var label = room.Calendar.ORDER[song]
		bill.follow(start - 45.)
		verify(
			bill.song == song and bill.start == start and bill.open and not bill.live,
			"opens " + label
		)
		bill.follow(start + 1.)
		verify(bill.live and bill.open, "on stage " + label)
		bill.follow(bill.end - 8.)
		verify(not bill.open and bill.live, "last seats " + label)
		bill.follow(bill.end)
		verify(not bill.open and not bill.live, "curtain " + label)
		if slot >= 12:
			continue
		demo.select_performance(label)
		var cue = [2.1, 4.2, 13.4, 10., 9.9, 4., 12., 8., 16., 11., 7.7, 111.][song]
		room.shared_curtain = func(): return true
		room.shared_time = func(): return cue
		verify(room.join_live_set(cue), "late seating " + label)
		if room.act != room.Act.APPROACH:
			return
		verify(await until(func(): return room.act == room.Act.LIVE, 5.), "live " + label)
		if room.act != room.Act.LIVE:
			return
		var transport = room.session._transport
		var start_sample = transport._seconds
		var score = room.director.score_time
		print("REEL ", label, " ", cue, " ", start_sample, " ", score, " ", room.director.duration)
		verify(
			absf(room.director.duration - bill.DURATION[song]) < .025 and room.show_id == label,
			"duration and selection " + label
		)
		verify(
			start_sample >= cue - .01 and absf(score - cue) < .30 and room._partial_set,
			"transport and shot open at cue " + label
		)
		verify(transport._running and transport._player.playing, "music plays " + label)
		await create_timer(.7).timeout
		verify(
			transport._seconds > start_sample + .4 and room.director.score_time > score + .4,
			"audio and picture advance " + label
		)
		var mark = room.director.mark
		verify(
			mark >= 0 and room.director.cuts[mark][0] <= room.director.score_time + .1,
			"camera cut " + label
		)
		var view = room.director.cuts[mark][1]
		samples.append(
			{
				"song": label,
				"time": cue,
				"audio": start_sample,
				"score": score,
				"seconds": room.director.duration,
				"shot": view,
				"name": bill.title
			}
		)
		await shot(label)
		var cues = demo.bill.cues
		print("STAGE CAPTION ", label, " ", cues.visible, " ", cues.text)
		verify(
			(
				not cues.visible
				or ("lantern steps" not in cues.text and "Half Baked" not in cues.text)
			),
			"clear street directions " + label
		)
		room._back_to_bar()
		await create_timer(.45).timeout
		verify(
			(
				room.post.can_start_song()
				and not room.whole_song_heard
				and not room.shared_time.is_valid()
			),
			"room reset " + label
		)
		if not room.post.can_start_song():
			return
	verify(samples.size() == 12, "all twelve late starts")


# Jump a private test clock as a listener would experience on resume.
func interrupted(room):
	for transfer in [false, true]:
		var clock = [-.58 if transfer else -20.]
		demo.select_performance("waiting_for_the_cloudburst")
		room.shared_curtain = func(): return true
		room.shared_time = func(): return clock[0]
		if transfer:
			verify(room.join_live_set(clock[0]), "stage before transfer pause")
			verify(
				await until(func(): return room.act == room.Act.DOWNBEAT, 1.), "pause in transfer"
			)
		else:
			room._cue_band()
			await create_timer(.95).timeout
			verify(
				room.act == room.Act.HOUSE and not room.house_walks.is_empty(),
				"pause while cast walking"
			)
		var first = []
		room.session._transport.played_at.connect(func(t): first.append(t), CONNECT_ONE_SHOT)
		paused = true
		await create_timer(.2, true).timeout
		clock[0] = 17.
		paused = false
		verify(
			await until(func(): return room.act == room.Act.LIVE, 1.),
			"catch up without restarting walk-on"
		)
		verify(
			first.size() == 1 and absf(first[0] - 17.) < .05 and room._partial_set,
			"first resumed audio cue at 17s"
		)
		verify(room.house_walks.is_empty() and room.walking == null, "all walkers released")
		room._back_to_bar()
		await create_timer(.5).timeout
		verify(room.post.can_start_song() and not room.whole_song_heard, "no missed-show credit")


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_matinee_reel",
				"scope": "Twelve late starts on one rendered floor with staged times",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"clock_samples": samples,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	file.close()
