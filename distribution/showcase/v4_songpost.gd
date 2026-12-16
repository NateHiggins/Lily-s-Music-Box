extends "v4_walk.gd"
## One process, one private test profile, one fresh loopback club per leg.
## Pass the stopped club's records on to the next leg. Only reuse the
## maker profile on return and the buyer profile on replay.
var role = ""
var desk
var block
var jam
var score = 0


func run():
	role = FileAccess.get_file_as_string(folder + "/role").strip_edges()
	print("SONGPOST ", role, " PID ", OS.get_process_id())
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 630.):
		quit(3)
		return
	await press(KEY_1)
	demo._finish_roof(false)
	var ok = await until(
		func():
			return (
				demo.street_scene
				and demo.street_scene.phase == demo.street_scene.Phase.WALK
				and demo.street_scene.songpost
			),
		25.
	)
	verify(ok, "street ready")
	if ok:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		demo.street_scene.house.next_practice = 99999.
		desk = demo.street_scene.songpost
		block = demo.street_scene.house.exterior
		verify(desk.booths.size() == 2, "two grounded street cabinets")
		if desk.booths.size() == 2:
			print("SORTING ", desk.market.fittings.size(), " ROUTES ", desk.market.workers)
			verify(desk.market.fittings.size() == 10, "two furnished sorting stations")
			verify(desk.market.workers.size() == 2, "two worker routes")
			verify(desk.stage.shell.installed, "North Court deck installed")
			score = desk.START + 65
			if role == "maker":
				await solo()
			if await sign_in():
				match role:
					"maker":
						await file_song()
					"buyer":
						await collect()
					"return":
						await paid()
					"replay":
						await play_again()
					_:
						verify(false, "recognised role")
				demo.stand.clear()
	await process_frame
	_save_checks()
	quit(1 if failures else 0)


func sign_in():
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	var band = demo.stand
	verify(band.begin(demo, false, "127.0.0.1", code, 29442, "*", true) == OK, "join club")
	jam = band.jam
	var ok = await until(func(): return jam.seat > 0 and desk.link == jam.post, 10.)
	verify(ok, "independent club session")
	return ok


func approach(n, label):
	var booth = desk.booths[n - 1]
	var target = booth.to_global(Vector3(0, 1.42, .58))
	var start = block.to_local(booth.to_global(Vector3(0, .09, 3.94)))
	var mark = block.to_local(booth.to_global(Vector3(0, 0, 2.18)))
	await place(block, start, block.to_local(target))
	if label:
		await shot(label + "Street")
	await walk_to(block, Vector2(mark.x, mark.z))
	aim(block, block.to_local(target))
	await create_timer(.34).timeout
	var ok = await until(func(): return desk.active == n and desk.available(), 5.)
	verify(ok, "reachable working counter " + str(n))
	if not ok:
		print(
			"COUNTER ",
			desk.active,
			" FEET ",
			block.to_local(demo.player.global_position),
			" AIM ",
			desk.key,
			" CAPTION ",
			desk.hint
		)
		if jam:
			print(
				"CLUB ",
				jam.seat,
				" POST ",
				jam.post.booth,
				" READY ",
				jam.post.ready,
				" MSG ",
				jam.message
			)
	if label:
		await shot(label)
	return ok


# Input goes through Street._input and observes the real last-used device.
# Do not call the desk controller directly or move its cursor in the fixture.
func pad(button):
	for held in [true, false]:
		var event = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = held
		Input.parse_input_event(event)
		await process_frame
	await create_timer(.09).timeout


func face_panel():
	var booth = desk.booths[desk.active - 1]
	aim(booth, Vector3(0, 1.73, .58))
	verify(
		await until(func(): return desk.aimed() == 13 and desk.key == 13, 1.5),
		"aimed at case above keys"
	)


func pad_select(button, index):
	await pad(button)
	var booth = desk.booths[desk.active - 1]
	verify(
		(
			desk.aimed() == 13
			and desk.key == index
			and desk.pad_key == index
			and booth._selection == index
			and "D-pad" in desk.hint
		),
		"physical key highlighted without precision aim " + str(index)
	)


func pad_purchase_key():
	# From the case, or from the first key, wrap backwards past LAST.
	await pad_select(JOY_BUTTON_DPAD_LEFT, 11)
	await pad_select(JOY_BUTTON_DPAD_LEFT, 10)


func pad_back():
	await pad(JOY_BUTTON_B)
	verify(
		(
			desk.pad_key == -1
			and desk.key == 13
			and not desk.armed
			and desk.booths[desk.active - 1]._selection == -1
			and not paused
		),
		"back clears selection and confirmation without pausing"
	)


func pad_yard():
	await face_panel()
	await pad(JOY_BUTTON_A)
	verify(
		desk.pad_key == 0 and desk.draft == desk.START and "Beat 1" in desk.hint,
		"use on the case selects without punching"
	)
	await pad_select(JOY_BUTTON_DPAD_RIGHT, 1)
	await shot("padBeat")
	await pad(JOY_BUTTON_X)
	verify(
		(
			desk.draft == desk.START + 8
			and desk.pressed == 1
			and desk.contact.is_equal_approx(desk.button(1))
		),
		"X alias punches selected beat at the glove"
	)
	await pad_back()
	await pad_purchase_key()
	await pad(JOY_BUTTON_A)
	verify(
		desk.armed > 0. and "Cancel" in desk.hint and not desk.private_sample,
		"controller filing needs explicit confirmation"
	)
	await pad_back()
	verify(not desk.private_sample, "back rejected the filing")
	await pad_select(JOY_BUTTON_DPAD_RIGHT, 0)
	aim(desk.booths[0], Vector3(4., 1.65, .58))
	verify(
		await until(func(): return desk.key < 0 and desk.pad_key < 0, 1.2),
		"turning away releases controller focus"
	)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	verify(
		desk.pad_key == -1 and desk.draft == desk.START + 8,
		"sideways view ignores booth navigation"
	)


func pad_market():
	await face_panel()
	await pad_purchase_key()
	await pad(JOY_BUTTON_A)
	verify(
		not desk.armed and not desk.private_album and "Play" in desk.hint,
		"cannot take a card before hearing it"
	)
	await pad_back()
	await pad_select(JOY_BUTTON_DPAD_RIGHT, 0)
	await pad_select(JOY_BUTTON_DPAD_RIGHT, 4)
	await pad(JOY_BUTTON_A)
	verify(desk.selected == 1 and desk.playing == desk.PRESET, "second bank previews side B")
	await pad_select(JOY_BUTTON_DPAD_LEFT, 0)
	await pad(JOY_BUTTON_A)
	verify(
		desk.selected == 0 and desk.preview_tune == desk.private_sample,
		"first bank previews side A"
	)
	await pad_purchase_key()
	await pad(JOY_BUTTON_A)
	verify(desk.armed > 0. and "Free" in desk.hint, "armed a free pickup")
	var booth = desk.booths[1]
	var outside = block.to_local(booth.to_global(Vector3(0, 0, 3.94)))
	await walk_to(block, Vector2(outside.x, outside.z))
	verify(
		(
			not desk.active
			and desk.pad_key == -1
			and booth._selection == -1
			and not desk.armed
			and desk.order.is_empty()
			and not desk.playing
			and not desk.private_album
		),
		"walking away clears the pending pickup, sound and selector"
	)


func jam_playback():
	# A private street jam still uses the personal postcard, not club money.
	var band = demo.stand
	var started = band.begin(demo, true, "", "", 32564, "127.0.0.1") == OK
	verify(started, "loopback street jam")
	if started:
		await process_frame
		await face_panel()
		await pad_select(JOY_BUTTON_DPAD_LEFT, 11)
		await pad(JOY_BUTTON_A)
		verify(
			(
				not band.dedicated
				and band.jam.hosting
				and not desk.link
				and desk.playing == desk.private_album
				and desk.fitted() == desk.START + 8
			),
			"street jam plays local card with controller"
		)
		await pad_back()
	band.clear()


func look(i):
	aim(block, block.to_local(desk.button(i)))
	await create_timer(.17).timeout
	verify(desk.key == i and desk.hint != "", "aim " + str(i))


func tap(i):
	await look(i)
	await press(KEY_E)
	verify(desk.pressed == i and desk.age < .88, "glove stroke " + str(i))


func twice():
	await tap(10)
	verify(desk.armed > 0., "confirm required")
	await press(KEY_E)


func solo():
	var purse = demo.errands.pennies
	await stage_play(desk.PRESET)
	if not await approach(1, "yard"):
		return
	await pad_yard()
	var solo_code = desk.draft
	verify(solo_code != desk.START, "solo changes one beat")
	await tap(10)
	await look(8)
	verify(not desk.private_sample and desk.armed == 0, "looking away cancels")
	await twice()
	verify(desk.private_sample == solo_code, "solo filing")
	if not await approach(2, "market"):
		return
	await pad_market()
	if not await approach(2, ""):
		return
	await tap(0)
	verify("E / click" in desk.hint and desk.pad_key < 0, "direct keyboard aim restored")
	await twice()
	verify(
		desk.private_album == solo_code and demo.errands.pennies == purse, "personal roll is free"
	)
	await jam_playback()


func roll(i, label):
	await tap(i)
	verify(desk.playing == score, "playing exact eight-beat score")
	await shot(label)
	await until(func(): return not desk.playing, 3.5)
	print("PUNCHES ", desk.roll_attacks)
	verify(desk.roll_attacks == 7 and desk.playing == 0, "seven bell attacks with one beat of rest")


func file_song():
	if not await approach(1, "clubYard"):
		return
	verify(
		not jam.post.own_id and jam.coins == 4 and not jam.post.last,
		"fresh household ignores personal demo"
	)
	await face_panel()
	await pad_select(JOY_BUTTON_DPAD_RIGHT, 0)
	await pad(JOY_BUTTON_A)
	await pad_select(JOY_BUTTON_DPAD_RIGHT, 1)
	await pad_select(JOY_BUTTON_DPAD_RIGHT, 2)
	await pad(JOY_BUTTON_A)
	verify(desk.draft == score, "made a new roll on two keys")
	await pad_back()
	await roll(8, "compose")
	await twice()
	verify(
		await until(func(): return jam.post.own_tune == score and jam.post.own_id > 0, 4.),
		"listed for later sale"
	)
	var first_id = jam.post.own_id
	await tap(0)
	verify(desk.draft == score, "cannot change listed score")
	await face_panel()
	await pad_purchase_key()
	await pad(JOY_BUTTON_A)
	verify(
		desk.armed > 0. and jam.post.own_id == first_id and not jam.post.pending,
		"first press cannot withdraw the listing"
	)
	await pad(JOY_BUTTON_A)
	verify(await until(func(): return not jam.post.own_id, 4.), "withdrew offer")
	await pad_back()
	await twice()
	verify(
		await until(func(): return jam.post.own_id > first_id and jam.post.own_tune == score, 4.),
		"relisted under fresh number"
	)
	await shot("filed")
	if await approach(2, ""):
		verify(not desk.sample_id() and jam.coins == 4, "no self-purchase and no listing fees")


func collect():
	if not await approach(2, "clubMarket"):
		return
	verify(jam.coins == 4 and not jam.post.last and not jam.post.own_id, "independent buyer wallet")
	verify(desk.sample() == score and desk.sample_id() != 0, "offer survived restart without maker")
	await tap(10)
	verify(not desk.armed and jam.coins == 4, "must preview before sale")
	await tap(6)
	verify(not desk.sample_id() and desk.playing != 0, "empty side plays free demo")
	await roll(0, "preview")
	await tap(10)
	verify(desk.armed > 0. and jam.coins == 4, "no charge on first tap")
	await shot("confirm")
	await look(9)
	verify(not desk.armed and jam.coins == 4, "look away cancels sale")
	await face_panel()
	await pad_select(JOY_BUTTON_DPAD_RIGHT, 0)
	await pad(JOY_BUTTON_X)
	verify(
		desk.preview_id == desk.sample_id() and desk.preview_tune == score,
		"controller previews the listed card"
	)
	await pad_purchase_key()
	await pad(JOY_BUTTON_A)
	verify(
		desk.armed > 0. and "Cancel" in desk.hint and "1¢" in desk.hint,
		"price and back control shown before payment"
	)
	await shot("padConfirm")
	await pad_back()
	verify(
		not jam.post.pending and not jam.post.last and jam.coins == 4, "cancel sends no purchase"
	)
	await pad_purchase_key()
	await pad(JOY_BUTTON_A)
	verify(desk.armed > 0. and not jam.post.pending, "fresh confirmation after back")
	await pad(JOY_BUTTON_A)
	var ok = await until(
		func(): return jam.post.last == score and jam.coins == 3 and not desk.sample_id(), 4.
	)
	verify(ok, "one club penny for the card, no stale offer")
	if not ok:
		print("BUY ", desk.hint, " ", jam.post.result, " coins ", jam.coins)
		return
	await shot("sold")
	await pad_back()
	await roll(11, "last")
	await stage_play(score)
	await home()


func paid():
	if await approach(1, "pay"):
		verify(jam.coins == 5 and not jam.post.own_id, "offline seller credited exactly once")
		verify(not jam.post.last and not desk.fitted(), "buyer card private")
		verify(
			desk.private_album == desk.START + 8 and desk.private_sample == desk.private_album,
			"solo save independent of club sale"
		)


func play_again():
	verify(not desk.private_album, "no buyer solo album")
	await home()
	verify(jam.coins == 3 and jam.post.last == score, "buyer keeps postcard through restart")


func home():
	var h = demo.street_scene.house
	h.enter(true)
	await create_timer(.54).timeout
	await place(h, Vector3(2.52, 10.29, -4.4), Vector3(.213, 11.22, -4.97))
	var ok = await until(
		func(): return desk.active == 3 and jam.post.read_home and desk.fitted() == score, 5.
	)
	verify(ok, "4B private card loaded")
	await shot("room")
	if ok:
		await roll(12, "home")
		verify(jam.coins == 3 and not jam.post.own_id, "playback free")
	else:
		print(
			"4B ",
			demo.district(),
			" ",
			jam.home,
			" POST ",
			jam.post.read_home,
			" ",
			desk.active,
			" ",
			jam.message
		)


func stage_play(expected):
	var theatre = desk.stage
	var target = Vector3(48.5, 2.3, -139.)
	await place(block, Vector3(58., .06, -139.), target)
	await create_timer(.85).timeout
	await shot("shell")
	if not theatre.shell.installed:
		return
	await walk_to(block, Vector2(49.35, -139.))
	var feet = block.to_local(demo.player.global_position)
	print("DECK ", feet, " expected y ", theatre.shell.deck_y, " ", theatre.hint)
	verify(absf(feet.y - theatre.shell.deck_y) < .08, "stepped onto the stage")
	verify(theatre.stage and not theatre.tune, "no public play without input")
	if not theatre.stage:
		return
	aim(block, Vector3(60., 1.8, -139.))
	await shot("deck")
	var notes = theatre.attacks
	await press(KEY_E)
	var ok = await until(func(): return theatre.step >= 0 and theatre.tune == expected, 2.)
	verify(ok, "stage plays house or latest card")
	if jam:
		verify(
			jam.post.artist == jam.seat and theatre.current == jam.post.downbeat,
			"club owns the downbeat"
		)
	if not ok:
		print("STAGE ", theatre.tune, " ", theatre.hint, " expected ", expected)
		return
	await walk_to(block, Vector2(55., -139.))
	aim(block, Vector3(48.5, 2.66, -139.))
	await until(func(): return theatre.step >= 8, 2.6)
	await shot("lights")
	verify(theatre.step >= 8 and theatre.shell._hit == theatre.step % 8, "clarinet and lamps agree")
	verify(await until(func(): return not theatre.tune, 4.), "performance ends")
	var n = 0
	for k in 8:
		if expected >> (k * 3) & 7:
			n += 1
	print("ATTACKS ", theatre.attacks - notes, " expected ", 2 * n)
	verify(
		theatre.attacks == notes + n * 2 and theatre.shell._hit == -1,
		"two complete phrases, lights at rest"
	)


func _save_checks():
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	f.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_songpost",
				"scope": "V4 Songpost individual client and local club",
				"role": role,
				"pid": OS.get_process_id(),
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	f.close()
