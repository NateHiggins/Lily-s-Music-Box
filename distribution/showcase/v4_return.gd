extends "v4_two_views.gd"
## One live city, one apartment client, and the packaged club on loopback.
## The fixture closes the first socket, then rotates the invitation on restart.


func pad_x():
	var button = InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_X
	button.pressed = true
	Input.parse_input_event(button)
	await process_frame
	button = button.duplicate()
	button.pressed = false
	Input.parse_input_event(button)
	await create_timer(.35).timeout


func quiet(b):
	var j = b.jam
	if j.net or j.seat or j.direction or j.shared or j.voices or j.kind or j.offer:
		return false
	if b.selected or not b.actors.is_empty() or b.express.available or not j.command.is_empty():
		return false
	for channel in b.instruments + b.receiver:
		if channel.playing:
			return false
	return not (j.dancing or j.shelf or j.pattern or j.owned or j.coins or j.home)


func invite(b, other):
	await press(KEY_BRACKETLEFT)
	verify(b.selected == other.seat, "select other musician")
	await press(KEY_F8)
	await press(KEY_F2)
	verify(b.jam.request == 1 and b.jam.item == 0, "skyline for station clock")
	await press(KEY_F3)
	verify(
		await until(func(): return other.direction == 2 and other.kind == 8, 4.),
		"both see exact swap"
	)


func duet():
	var b = demo.stand
	var first = b.jam
	var original = demo.player.global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	verify(demo.bill.code.is_empty() and not demo.bill.input_ip, "clear submitted digits")
	panel.size = Vector2i(1280, 720)
	panel.own_world_3d = true
	panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(panel)
	sun_client = Guest.new()
	panel.add_child(sun_client)
	verify(
		sun_client.start(demo.orchestra, FileAccess.get_file_as_string(folder + "/invite")),
		"second connection"
	)
	var other = sun_client.j
	sun_client.zone = "roof"
	sun_client.h.hide()
	sun_client.player.global_position = original + Vector3(1.6, 0, 0)
	verify(
		await until(func(): return other.seat == 2 and b.actors.has(2), 6.), "two separate seats"
	)
	if failures:
		return
	await press(KEY_F8)
	await press(KEY_ENTER)
	await press(KEY_F8)
	await key(KEY_F8)
	await key(KEY_PERIOD)
	await key(KEY_ENTER)
	await key(KEY_F8)
	verify(
		await until(
			func():
				return (
					first.coins == 2 and other.coins == 2 and first.owned == 1 and other.owned == 2
				),
			4.
		),
		"independent purchases"
	)
	await press(KEY_1)
	await press(KEY_F7)
	other.pattern = 255
	await invite(b, other)
	if failures:
		return
	var old_offer = other.ticket
	await shot("pending")
	mark("drop")
	verify(
		await until(
			func():
				return (
					b.can_redial()
					and not other.direction
					and FileAccess.file_exists(folder + "/dropped")
				),
			6.
		),
		"dropped during swap"
	)
	if failures:
		return
	verify(quiet(b) and not first.net and first.code.is_empty(), "old connection retired")
	verify(other.owned == 2 and other.coins == 2 and other.count == 1, "visitor keeps clock")
	other.ask(5, old_offer)
	verify(
		await until(func(): return not other.processing_order and other.command.is_empty(), 3.),
		"stale acceptance answered"
	)
	verify(other.owned == 2 and not other.direction, "stale ticket transfers nothing")
	await shot("lost")
	await create_timer(.75).timeout
	verify(b.offline() and other.count == 1, "no automatic reconnection")
	await press(KEY_F4)
	verify(demo.bill.menu and b.can_redial(), "return action on playbill")
	await shot("playbill")
	# Point only this isolated retry at an absent test key. Redial cannot
	# mint a fresh household in place of one that was previously verified.
	var profile = b.redial.profile
	b.redial.profile = "user://missing_return_profile.key"
	await press(KEY_R)
	verify(
		await until(func(): return b.can_redial() and "4B key" in b.jam.message, 5.),
		"absent key refused"
	)
	verify(
		not FileAccess.file_exists("user://missing_return_profile.key"),
		"no replacement key created"
	)
	if failures:
		return
	b.redial.profile = profile
	await press(KEY_F4)
	await press(KEY_R)
	verify(
		await until(func(): return b.jam.seat > 2 and b.actors.has(2), 7.),
		"keyboard redial after drop"
	)
	if failures:
		return
	await finish_swap(b, other, original, old_offer, first)


func finish_swap(b, other, original, old_offer, first):
	var home = b.jam
	verify(
		b.redial.is_empty() and home != first and not home.direction, "new session no commitments"
	)
	verify(home.coins == 2 and home.owned == 1 and not home.placed, "home survives loss")
	verify(
		not home.dancing and not home.pattern and not home.shelf and not b.selected,
		"no performance or selection replay"
	)
	verify(demo.player.global_position.distance_to(original) < .15, "stay on the same roof tile")
	await shot("reconnected")
	await invite(b, other)
	verify(other.ticket != old_offer, "fresh ticket")
	await key(KEY_Y)
	verify(
		await until(func(): return home.owned == 2 and other.owned == 1 and not home.direction, 4.),
		"one new agreement exchanges the pieces"
	)
	verify(home.coins == 2 and other.coins == 2, "trade has no duplicate debit")
	if failures:
		return
	await press(KEY_F8)
	await press(KEY_V)
	verify(await until(func(): return other.kind == other.INVITE, 3.), "new invitation arrives")
	await key(KEY_Y)
	verify(await until(func(): return home.kind == home.VISIT, 3.), "new visit accepted")
	if failures:
		return
	sun_client.sit(Vector3(2.25, 10.29, -4.48), Vector3(.18, 11.51, -3.15))
	demo._finish_roof(false)
	await create_timer(9.).timeout
	var h = demo.street_scene.house
	h.next_practice = 99999.
	h.enter(true)
	await create_timer(1.).timeout
	await place(h, Vector3(1.98, 10.29, -2.61), Vector3(.18, 11.51, -3.15))
	verify(
		await until(func(): return home.shared and other.shared and b.actors.has(2), 6.),
		"both arrive in 4B"
	)
	if failures:
		return
	await press(KEY_F8)
	await press(KEY_PERIOD)
	await press(KEY_ENTER)
	await press(KEY_F8)
	verify(
		await until(func(): return home.placed == 2 and other.decor == 2, 4.),
		"display the traded clock"
	)
	sun_client.hold = true
	verify(
		await until(
			func():
				return (
					not home.shared and not home.decor and not b.actors.has(2)
					and home.roster.has(2) and home.roster[2][7]
					and sun_client.stand.actors.is_empty()
				),
			3.
		),
		"pause suspends the shared flat"
	)
	sun_client.hold = false
	verify(
		await until(
			func(): return home.shared and other.shared and other.decor == 2 and b.actors.has(2), 4.
		),
		"short pause preserves visit"
	)
	if failures:
		return
	await pair("visit")
	var at = demo.player.global_position
	mark("restart")
	verify(
		await until(
			func(): return b.can_redial() and FileAccess.file_exists(folder + "/second"), 8.
		),
		"club restart ends active visit"
	)
	if failures:
		return
	verify(
		quiet(b) and not demo.keepsake.visible and not demo.turntable.deck.visible,
		"borrowed displays and sound retire"
	)
	await press(KEY_F4)
	await pad_x()
	verify(
		await until(func(): return b.can_redial() and "No answer" in b.jam.message, 6.),
		"pad redial refused after code rotation"
	)
	verify(quiet(b) and not demo.bill.menu, "declined redial never restores old view")
	await shot("declined")
	await press(KEY_F4)
	await press(KEY_6)
	verify(demo.bill.input_ip and demo.bill.address == "127.0.0.1", "previous address editable")
	await press(KEY_ENTER)
	await press(KEY_0)
	await press(KEY_ENTER)
	verify(demo.bill.entering_code and demo.bill.menu and b.offline(), "short code stays local")
	demo.bill.code = FileAccess.get_file_as_string(folder + "/second")
	await shot("masked")
	await press(KEY_ENTER)
	verify(
		await until(func(): return b.jam.seat == 1 and b.jam.home and b.jam.placed == 2, 7.),
		"new invitation restores the same home"
	)
	if failures:
		return
	verify(
		(
			b.jam.coins == 2
			and b.jam.owned == 2
			and not b.jam.shared
			and not b.jam.direction
			and not b.selected
		),
		"committed trade persists with no guest"
	)
	verify(
		demo.bill.code.is_empty() and not b.can_redial() and b.jam.count == 1,
		"no retained menu digits or other player"
	)
	verify(at.distance_to(demo.player.global_position) < .15, "stay in front of the display")
	await shot("clock")
	await press(KEY_F4)
	await press(KEY_0)
	verify(
		not b.dedicated and not b.jam.net and b.redial.is_empty() and not b.offline(),
		"leave forgets the address and invitation"
	)
	verify(b.rejoin(demo) == ERR_UNAVAILABLE, "cannot resume after leaving")


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_return",
				"scope": "One city and flat, staged approach, server drop and new invitation.",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	file.close()
