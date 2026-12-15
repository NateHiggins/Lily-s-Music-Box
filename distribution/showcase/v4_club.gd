extends "v4_walk.gd"


func mark(key, value = "1"):
	var file = FileAccess.open(folder + "/" + key, FileAccess.WRITE)
	file.store_string(value)
	file.close()


func enter(key):
	await press(KEY_6)
	demo.bill.address = "127.0.0.1"
	await press(KEY_ENTER)
	demo.bill.code = FileAccess.get_file_as_string(folder + "/" + key)
	await press(KEY_ENTER)
	return await until(func(): return demo.stand.jam.seat == 1, 5.)


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	verify(await enter("invite"), "first club seat")
	if not failures:
		await duet()
	mark("end")
	_save_checks()
	quit(failures)


func trace(jam):
	print(
		"INVENTORY ",
		[
			jam.seat,
			jam.coins,
			jam.owned,
			jam.placed,
			jam.item,
			jam.shelf,
			jam.home,
			jam.revision,
			jam.notice,
			jam.direction,
			demo.stand.selected,
			demo.district()
		]
	)


func shifted(k):
	var e = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.shift_pressed = true
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await create_timer(.32).timeout


func duet():
	var b = demo.stand
	var jam = b.jam
	var base = demo.player.global_transform
	var at = base * Vector3(1.25, 0, -2.5)
	mark("spot", JSON.stringify([at.x, at.y, at.z, base.basis.get_euler().y + PI]))
	verify(await until(func(): return b.actors.has(2), 6.), "independent guest on roof")
	if failures:
		return
	verify(jam.roster[2][4][0] == 41 and jam.roster[2][5] == 85, "projector and alternating notes")
	verify(jam.coins == 4 and jam.owned == 0, "new household")
	verify(
		jam.roster[2][8] == 2 and "Clarinet" in b.actors[2].get_node("PlayerTag").text,
		"clarinet reaches rooftop"
	)
	await press(KEY_9)
	verify(jam.instrument == 1 and jam.roster[1][8] == 1, "select bass")
	await shot("part")
	await press(KEY_BRACKETLEFT)
	await shifted(KEY_BRACKETRIGHT)
	verify(
		await until(
			func(): return jam.ticket and not b.actors.has(2) and not jam.roster.has(2), 3.
		),
		"block removes guest from live roster"
	)
	verify(
		await until(func(): return FileAccess.file_exists(folder + "/apart"), 3.),
		"guest no longer receives my pose"
	)
	await shot("apart")
	await shifted(KEY_BRACKETLEFT)
	verify(jam.ticket and not b.actors.has(2), "undo requires confirmation")
	await shifted(KEY_BRACKETLEFT)
	verify(
		await until(func(): return not jam.ticket and b.actors.has(2), 3.),
		"restore guest without reconnecting"
	)
	await press(KEY_F8)
	await press(KEY_ENTER)
	await until(func(): return not jam.processing_order and jam.command.is_empty(), 3.)
	trace(jam)
	await until(func(): return jam.owned == 1, 1.8)
	verify(jam.coins == 2 and jam.owned == 1, "purchase skyline")
	await press(KEY_BRACKETLEFT)
	trace(jam)
	await press(KEY_F3)
	trace(jam)
	verify(
		await until(
			func(): return FileAccess.file_exists(folder + "/received") and jam.owned == 0, 3.
		),
		"gift reaches guest"
	)
	await press(KEY_PERIOD)
	await press(KEY_ENTER)
	await until(func(): return not jam.processing_order and jam.command.is_empty(), 3.)
	trace(jam)
	await until(func(): return jam.owned == 2, 1.8)
	verify(jam.owned == 2 and jam.coins == 0, "clock in inventory")
	await press(KEY_PERIOD)
	await press(KEY_ENTER)
	await until(func(): return not jam.processing_order and jam.command.is_empty(), 3.)
	trace(jam)
	await until(func(): return jam.owned == 2, 1.8)
	verify(jam.owned == 2 and jam.coins == 0, "cannot overspend")
	await press(KEY_F8)
	for k in [KEY_2, KEY_4, KEY_6, KEY_8]:
		await press(k)
	verify(FileAccess.file_exists(folder + "/heard"), "guest heard my part")
	await press(KEY_F9)
	await create_timer(2.4).timeout
	verify(jam.offer and not jam.record, "no recording without guest consent")
	await shot("offer")
	await press(KEY_F9)
	mark("agree")
	await create_timer(2.5).timeout
	verify(not jam.offer and not jam.record, "cancel before other player accepts")
	await press(KEY_F9)
	verify(
		await until(func(): return jam.record == 1 and jam.count == 1, 7.),
		"disc survives guest exit"
	)
	verify(
		(
			FileAccess.file_exists(folder + "/recorded")
			and jam.tracks.size() == 32
			and jam.tracks[8] == 170
			and jam.tracks[17] == 85
			and jam.tracks.count(0) == 30
		),
		"both parts recorded"
	)
	await press(KEY_0)
	await press(KEY_F10)
	var before = b.played
	var heard = {}
	for i in 32:
		await create_timer(.071).timeout
		for channel in b.instruments.size():
			if b.instruments[channel].playing:
				heard[channel] = true
	verify(
		heard.size() == 2 and heard.has(8) and heard.has(17),
		"solo playback uses bass and clarinet voices"
	)
	verify(jam.playback and b.played >= before + 8, "listen to disc alone")
	await shot("solo")
	verify(jam.coins == 2 and jam.stamps == 1, "first royalty")
	await press(KEY_F8)
	await press(KEY_ENTER)
	await until(func(): return not jam.processing_order and jam.command.is_empty(), 3.)
	trace(jam)
	await until(func(): return jam.owned == 6, 1.8)
	verify(jam.coins == 0 and jam.owned == 6, "buy train")
	await press(KEY_F8)
	demo._finish_roof(false)
	await create_timer(10.).timeout
	verify(not jam.playback and not jam.record and jam.where == "street", "record stays on roof")
	var h = demo.street_scene.house
	h.next_practice = 99999.
	h.enter(true)
	await create_timer(1.).timeout
	await place(h, Vector3(1.96, 10.29, -3.15), Vector3(.18, 11.79, -3.15))
	await create_timer(.8).timeout
	trace(jam)
	print("ROOM POS ", h.to_local(demo.player.global_position))
	verify(jam.home and jam.where == "" and demo.keepsake.visible, "inside private 4B")
	await press(KEY_F8)
	await press(KEY_ENTER)
	await until(func(): return not jam.processing_order and jam.command.is_empty(), 3.)
	trace(jam)
	await press(KEY_COMMA)
	await press(KEY_ENTER)
	await until(func(): return not jam.processing_order and jam.command.is_empty(), 3.)
	trace(jam)
	verify(
		jam.placed == 6 and demo.keepsake.modules[2].visible and demo.keepsake.accents[1].visible,
		"two independent pieces"
	)
	await shot("model")
	await press(KEY_ENTER)
	await until(func(): return not jam.processing_order and jam.command.is_empty(), 3.)
	verify(
		(
			jam.placed == 4
			and not demo.keepsake.accents[1].visible
			and not demo.keepsake.modules[1].visible
		),
		"pack clock"
	)
	await press(KEY_ENTER)
	await press(KEY_F8)
	await place(h, Vector3(3., 10.29, -4.2), Vector3(1.94, 12.24, -7.3))
	var clock_at = h.to_local(demo.keepsake.accents[1].global_position)
	var train_at = h.to_local(demo.keepsake.accents[2].global_position)
	verify(clock_at.distance_to(Vector3(.75, 12.23, -7.33)) < .02, "clock over the bed")
	verify(train_at.distance_to(Vector3(3., 13.084, -7.11)) < .02, "toy railway over window")
	var start = demo.keepsake.engine.global_position
	verify(
		await until(
			func(): return start.distance_to(demo.keepsake.engine.global_position) > .05, 2.
		),
		"train motion"
	)
	await shot("furnished")
	await press(KEY_F4)
	await press(KEY_1)
	verify(not demo.keepsake.accents[1].visible, "solo has its own home")
	await press(KEY_F4)
	await press(KEY_0)
	mark("restart")
	verify(
		await until(func(): return FileAccess.file_exists(folder + "/reopened"), 6.),
		"server restarted"
	)
	await press(KEY_F4)
	verify(await enter("reopened"), "return to club")
	verify(
		b.jam.owned == 6 and b.jam.placed == 6 and b.jam.coins == 0 and b.jam.stamps == 1,
		"persistent wallet and home"
	)
	verify(demo.keepsake.accents[1].visible and demo.keepsake.accents[2].visible, "restored room")
	await shot("reloaded")
	if not failures:
		await visiting(h, b.jam)
	await press(KEY_F4)
	await press(KEY_1)
	verify(not b.jam.net and demo.table.mode == 1, "back to solo")


func visiting(h, jam):
	await press(KEY_F8)
	await press(KEY_PERIOD)
	await press(KEY_PERIOD)
	await press(KEY_ENTER)
	verify(await until(func(): return jam.placed == 2, 3.), "train packed for exchange")
	await press(KEY_F8)
	h.exit_house()
	await create_timer(.8).timeout
	var base = demo.player.global_transform
	var stair = base * Vector3(1., 0, -2.)
	var flat = h.to_global(Vector3(3.1, 10.21, -4.9))
	mark(
		"door",
		JSON.stringify(
			[
				[stair.x, stair.y, stair.z, base.basis.get_euler().y + PI],
				[flat.x, flat.y, flat.z, h.global_rotation.y]
			]
		)
	)
	verify(await until(func(): return demo.stand.actors.has(2), 6.), "guest returns to street")
	if failures:
		return
	await press(KEY_BRACKETLEFT)
	await press(KEY_F8)
	await press(KEY_F2)
	verify(jam.request == 0 and jam.item == 2, "train for skyline terms")
	var rev = jam.revision
	await press(KEY_F3)
	verify(
		await until(func(): return jam.revision > rev and not jam.direction, 4.) and jam.owned == 6,
		"declined swap moves nothing"
	)
	await press(KEY_F2)
	await press(KEY_F3)
	verify(await until(func(): return jam.kind == 7, 3.), "exact counterpiece displayed")
	mark("confirm")
	await shot("trade")
	verify(
		await until(func(): return jam.owned == 3 and not jam.direction, 4.) and jam.placed == 2,
		"accepted swap"
	)
	await press(KEY_F8)
	mark("knock")
	verify(await until(func(): return jam.kind == 13, 4.), "4B invitation")
	await shot("invite")
	await press(KEY_Y)
	verify(await until(func(): return jam.kind == 14, 3.), "consent to visit")
	if failures:
		return
	h.enter(true)
	await create_timer(1.).timeout
	await place(h, Vector3(2., 10.29, -2.8), Vector3(2.3, 11.78, -5.7))
	verify(
		await until(
			func():
				return (
					jam.shared
					and demo.stand.actors.has(2)
					and FileAccess.file_exists(folder + "/together")
				),
			4.
		),
		"both see one another in host flat"
	)
	verify(demo.keepsake.displayed == 4 and jam.placed == 2, "host train replaces personal clock")
	await shot("visit")
	await press(KEY_N)
	verify(
		await until(
			func():
				return (
					not jam.kind and demo.keepsake.displayed == 2 and demo.stand.actors.is_empty()
				),
			3.
		),
		"leave and restore private room"
	)
	verify(
		await until(func(): return FileAccess.file_exists(folder + "/departed"), 3.),
		"host sees end of visit"
	)

	if not failures:
		await car_record(h, jam)


func car_record(h, jam):
	h.exit_house()
	await create_timer(.8).timeout
	var rail = h.exterior.railway
	await place(rail, Vector3(79, 16.8, 5.87), Vector3(79, 18, 9.2))
	# Avoid a deliberate photo finish at the doors.
	if fmod(jam.clock, 72.) > 6. and fmod(jam.clock, 72.) < 10.:
		await create_timer(4.2).timeout
	mark("platform")
	Input.action_press("move_forward")
	var queued = await until(func(): return demo.stand.express.ticket == 0, 2.)
	Input.action_release("move_forward")
	verify(queued, "wait at club platform")
	var boarded = await until(func(): return rail.riding, 80.)
	verify(boarded, "board on server time")
	if not boarded:
		return
	await create_timer(3.).timeout
	verify(jam.where == "car" and demo.stand.actors.has(2), "same car as independent musician")
	aim(rail.cab, Vector3(.59, 1.38, .64))
	verify(
		jam.record == 7 and jam.tracks[0] == 255 and jam.tracks.count(0) == 31, "legacy bell record"
	)
	await press(KEY_F10)
	verify(
		await until(func(): return jam.playback and demo.stand.instruments[0].playing, 1.),
		"legacy bells sound aboard"
	)
	await press(KEY_F10)
	await shifted(KEY_9)
	verify(jam.instrument == 3, "reverse cycle to brushes")
	await press(KEY_2)
	await press(KEY_F9)
	await shot("car")
	verify(
		await until(
			func():
				return (
					jam.record == 8 and jam.tracks[24] == 2 and jam.stamps == 65 and jam.coins == 2
				),
			6.
		),
		"observation car royalty"
	)
	verify(
		await until(func(): return FileAccess.file_exists(folder + "/train_record"), 3.),
		"second musician sees record"
	)
	verify(await until(func(): return rail.at_far and not rail.riding, 36.), "club arrival")
	await create_timer(.5).timeout
	verify(jam.where == "overlook" and not jam.record and not jam.offer, "leave record on train")
