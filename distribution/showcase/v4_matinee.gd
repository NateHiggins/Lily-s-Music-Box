extends "v4_enamel.gd"
## Real time after the first seat arrives. Place at each board and the bar approach.
var samples = []


func printing():
	verify(not demo.matinee_board and not sun.matinee_board, "no timetable in solo")
	if not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	var street = demo.street_scene.bar
	var platform = sun.street_scene.house.exterior.railway
	locate(demo, street, Vector3(-2.2, .14, 23.95))
	locate(sun, platform, Vector3(76, 16.80, 4.20))
	await create_timer(.7).timeout
	look_from(demo, street.to_global(Vector3(-2.2, 2.98, 28.32)))
	look_from(sun, platform.to_global(Vector3(76, 18.21, 7.49)))
	await together("bills")
	for city in [demo, sun]:
		var machine = city.matinee_board
		var bill = city.stand.jam.concert.public_bill
		verify(
			machine and machine.visible and machine.cases.size() == 2,
			"both street and railway installed"
		)
		verify(
			bill.song == 3 and bill.start == 555. and bill.open and not bill.live, "April bookings"
		)
		if machine and machine.cases.size() == 2:
			var board = machine.cases[0 if city == demo else 1]
			print(
				"BOARD ",
				board.unit.visible,
				" ",
				board.current.label.text,
				" ",
				board.upcoming.label.text,
				" ",
				board.notice.label.text,
				" ",
				board.clock.label.text
			)
			verify(
				(
					board.unit.is_visible_in_tree()
					and board.current.label.text == bill.title.to_upper()
					and board.upcoming.label.text == bill.following.to_upper()
					and ":" in board.clock.label.text
				),
				"read both titles and countdown"
			)
	for city in [demo, sun]:
		var road = city.street_scene
		locate(city, road.bar, Vector3(4.875, .11, 27.))
		look_from(city, road.bar.to_global(Vector3(4.875, 1.55, 29.)))
		if not city.bar_scene:
			road._enter()
	for city in [demo, sun]:
		verify(
			await until(
				func():
					return (
						city.district() == "bar"
						and city.stand.jam.where == "bar"
						and city.stand.jam.concert.open_floor(city)
					),
				10.
			),
			"entered Harukiya"
		)
		if not city.bar_scene:
			return
	print("AT FLOOR ", a.clock, " ", b.clock)
	await together("aisle")
	var house = demo.bar_scene
	var guest = sun.bar_scene
	var first = a.concert
	var second = b.concert
	var pick = house.show_id
	await tap(root, KEY_M)
	verify(
		await until(func(): return first.participant and first.count == 1, 2.), "keyboard admission"
	)
	verify(
		not second.participant and second.count == 0 and guest.post.can_start_song(),
		"second listener stays on open floor"
	)
	await tap(root, KEY_M)
	verify(
		not first.reserved() and house.show_id == pick and house.post.can_start_song(),
		"release before staging preserves selection"
	)
	await tap(root, KEY_M)
	verify(await until(func(): return first.participant, 2.), "book again")
	if not first.participant:
		return
	await together("booking")
	print("ADMITTED ", a.clock, " ", demo.bill.cues.text)
	verify(
		await until(func(): return first.screening() and house.director.current, 28.),
		"on-time listener sees walk-on"
	)
	await together("walk_on")
	verify(
		await until(
			func(): return house.act == house.Act.LIVE and house.director.score_time > 4., 34.
		),
		"April begins on club clock"
	)
	if house.act != house.Act.LIVE:
		return
	verify(not second.reserved() and guest.post.can_start_song(), "no automatic attendance")
	await shoulder(panel)
	verify(
		await until(
			func(): return guest.act == guest.Act.LIVE and second.count == 2 and first.count == 2,
			5.
		),
		"late gamepad admission alongside original listener"
	)
	print(
		"ADMISSION ",
		b.clock,
		" ",
		house.show_id,
		" ",
		guest.show_id,
		" ",
		first.start,
		" ",
		second.start,
		" ",
		house._partial_set,
		" ",
		guest._partial_set
	)
	if guest.act != guest.Act.LIVE:
		return
	verify(
		(
			guest.show_id == house.show_id
			and first.start == second.start
			and guest._partial_set
			and not house._partial_set
		),
		"same score, only the late listener partial"
	)
	verify(
		guest.director.score_time > 3. and guest.session._transport._seconds > 3.,
		"entered after opening verse"
	)
	for cue in [6, 14, 21, 28]:
		verify(
			await until(func(): return house.director.score_time >= cue, 12.),
			"reach cue " + str(cue)
		)
		if house.act != house.Act.LIVE or guest.act != guest.Act.LIVE:
			break
		var lead = house.director.score_time
		var late = guest.director.score_time
		var heard = guest.session._transport._seconds
		var delta = absf(lead - late)
		var error = absf(b.clock - second.start - heard)
		print("MATINEE ", cue, " ", lead, " ", late, " ", heard, " ", delta, " ", error)
		samples.append(
			{
				"cue": cue,
				"score": lead,
				"guest": late,
				"guest_audio": heard,
				"gap": delta,
				"error": error
			}
		)
		verify(
			delta < .30 and error < .30, "scores and guest transport within 300 ms at " + str(cue)
		)
		await together("cue" + str(cue))
	verify(
		await until(
			func(): return house.act == house.Act.CREDITS and guest.act == guest.Act.BEFORE_SHOW, 6.
		),
		"full credits and late exit"
	)
	print(
		"AFTER BOW ",
		a.clock,
		" ",
		house.act,
		" ",
		guest.act,
		" ",
		house.whole_song_heard,
		" ",
		guest.whole_song_heard
	)
	verify(
		house.whole_song_heard and not guest.whole_song_heard and guest.post.can_start_song(),
		"only full show earns completion"
	)
	# The audio callback runs before the next club update. Require a
	# round trip from both seats, well inside the four-second fallback.
	var ended = Time.get_ticks_msec()
	var cleared = await until(
		func():
			return (
				not first.reserved()
				and not second.reserved()
				and first.phase == first.EMPTY
				and second.phase == second.EMPTY
				and not first.count
				and not second.count
			),
		1.25
	)
	print("RESERVATIONS CLEARED ms ", Time.get_ticks_msec() - ended)
	verify(cleared, "both releases acknowledged before server expiry")
	await together("curtain")
	if house.act != house.Act.CREDITS:
		return
	await tap(root, KEY_ENTER)
	verify(house.act == house.Act.EXPLORE, "explore after credits")
	await tap(root, KEY_M)
	verify(not first.reserved(), "no booking during turnover")
	verify(
		await until(
			func(): return first.public_bill.song == 4 and second.public_bill.song == 4, 21.
		),
		"both bills roll to May"
	)
	await tap(root, KEY_M)
	verify(
		await until(func(): return first.participant and first.song == 4, 3.),
		"book from explore without re-entering"
	)
	await together("may")
	await tap(root, KEY_M)
	verify(
		not first.reserved() and house.act == house.Act.EXPLORE and house.whole_song_heard,
		"release keeps completed show"
	)


func shoulder(view):
	for held in [true, false]:
		var event = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_RIGHT_SHOULDER
		event.pressed = held
		view.push_input(event, true)
		await process_frame


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	(
		receipt
		. store_string(
			(
				JSON
				. stringify(
					{
						"schema_version": 2,
						"kind": "runtime_contract",
						"selector": "v4",
						"production_runtime": false,
						"suite": "v4_matinee",
						"scope":
						"Two rendered V4 cities and two TCP seats in one QA process, separate loopback club",
						"source":
						{
							"probe": FileAccess.get_sha256(get_script().resource_path),
							"pair": FileAccess.get_sha256(folder + "/v4_city_pair.gd"),
							"second": FileAccess.get_sha256(folder + "/v4_second_city.gd")
						},
						"checks": checks,
						"clock_samples": samples,
						"status": "PASS" if not failures else "FAIL"
					},
					"  "
				)
			)
		)
	)
	receipt.close()
