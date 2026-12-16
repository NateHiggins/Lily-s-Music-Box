extends "v4_two_views.gd"
## One full city and a separate musician with their own copy of 4B.
## The loopback host uses only the packaged local desk to make decisions.
var lead
var peer_clerk
var slip
var club_code


func pad(button):
	var e = InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await create_timer(.23).timeout


func shortcut():
	var e = InputEventKey.new()
	e.keycode = KEY_BRACKETRIGHT
	e.physical_keycode = KEY_BRACKETRIGHT
	e.ctrl_pressed = true
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await create_timer(.23).timeout


func receipt(file):
	return await until(func(): return FileAccess.file_exists(folder + "/" + file), 6.)


func duet():
	lead = demo.stand.jam
	slip = lead.desk
	club_code = FileAccess.get_file_as_string(folder + "/invite")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await shortcut()
	verify(slip.state == slip.PICK and not slip.number, "no guessed seat for a lone musician")
	await shot("alone")
	await press(KEY_ESCAPE)
	verify(not demo.bill.menu and slip.state == slip.CLOSED, "close directly to the roof")
	if failures:
		return
	sun_client = Guest.new()
	panel.size = Vector2i(1280, 720)
	panel.own_world_3d = true
	panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(panel)
	panel.add_child(sun_client)
	verify(sun_client.start(demo.orchestra, club_code), "guest starts from home")
	peer_clerk = sun_client.j
	verify(
		await until(func(): return peer_clerk.seat == 2 and peer_clerk.voices == 4, 7.),
		"guest in 4B"
	)
	verify(
		lead.count == 2 and not slip.recent and peer_clerk.desk.recent.is_empty(),
		"occupancy reveals no private room to either desk"
	)
	if not failures:
		await neighbours()
	if not failures:
		await report()
	if not failures:
		await decision()
	sun_client.j.stop()


func neighbours():
	await key(KEY_F8)
	await key(KEY_COMMA)
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	await key(KEY_F8)
	verify(peer_clerk.placed == 32 and peer_clerk.coins == 2, "install before the host review")
	await pair("before")
	sun_client.zone = "roof"
	sun_client.h.hide()
	var base = demo.player.global_transform
	sun_client.player.global_position = base * Vector3(1., 0, -3.)
	sun_client.player.global_rotation.y = demo.player.global_rotation.y + PI
	verify(
		await until(func(): return demo.stand.actors.has(2) and peer_clerk.roster.has(1), 4.),
		"both neighbours visible"
	)
	await press(KEY_BRACKETLEFT)
	verify(demo.stand.selected == 2 and slip.recent.keys() == [2], "one selectable neighbour")
	await shot("meet")
	await press(KEY_F4)
	await shot("menu")
	await pad(JOY_BUTTON_X)
	verify(slip.state == slip.PICK and slip.number == 2, "open desk with X")
	await pad(JOY_BUTTON_DPAD_UP)
	verify(slip.subject == 3, "wrap backwards through four reasons")
	await pad(JOY_BUTTON_DPAD_DOWN)
	verify(slip.subject == 0, "D-pad down returns to the first reason")
	await press(KEY_I)
	verify(not demo.errands.bag.visible and not paused, "slip keeps carpetbag closed")
	await pad(JOY_BUTTON_A)
	verify(slip.state == slip.REVIEW and not lead.ticket, "review does not file")
	await pad(JOY_BUTTON_B)
	verify(slip.state == slip.PICK, "back to reason")
	await pad(JOY_BUTTON_B)
	verify(demo.bill.menu and not slip.state, "cancel returns to menu")
	verify(not is_instance_valid(slip.capture), "dismissal releases the slip keys")
	await press(KEY_F4)
	mark("review")
	verify(await receipt("clean"), "dismissed draft leaves host queue empty")


func report():
	await press(KEY_V)
	verify(
		await until(func(): return peer_clerk.kind == peer_clerk.INVITE, 4.), "active invitation"
	)
	await shortcut()
	await press(KEY_DOWN)
	verify(slip.subject == 1 and slip.number == 2, "choose disruptive play by keyboard")
	await shot("carbon")
	await press(KEY_ENTER)
	verify(
		slip.state == slip.REVIEW and lead.ticket > 0 and lead.kind == lead.INVITE,
		"second step still pending"
	)
	await shot("review")
	await press(KEY_ENTER)
	verify(slip.state == slip.REVIEW, "repeated Enter never consents")
	# The ordinary roster and its current selection vanish. Keep the original number.
	peer_clerk.stop()
	verify(
		await until(func(): return lead.count == 1 and not lead.direction, 4.),
		"departure ends offer"
	)
	verify(
		slip.state == slip.REVIEW and slip.number == 2 and not demo.stand.selected,
		"review remains bound after departure"
	)
	await press(KEY_Y)
	verify(await until(func(): return slip.result == 30, 4.), "receipt after the seat left")
	verify(lead.ticket > 0 and not lead.direction, "independent personal block")
	mark("check")
	verify(await receipt("opened.txt"), "desk sees the original seats and reason")
	await shot("filed")
	await press(KEY_ENTER)
	verify(not demo.bill.menu and not slip.state, "dismiss receipt")
	await shortcut()
	await pad(JOY_BUTTON_DPAD_DOWN)
	verify(slip.subject == 1, "D-pad down selects disruptive play before filing")
	await pad(JOY_BUTTON_A)
	verify(slip.subject == 1 and slip.state == slip.REVIEW, "review keeps controller choice")
	await shot("controller")
	await pad(JOY_BUTTON_Y)
	verify(await until(func(): return slip.result == 31, 4.), "duplicate has a distinct receipt")
	await shot("duplicate")
	await pad(JOY_BUTTON_B)


func connect_guest():
	peer_clerk = VisitorKey.new()
	sun_client.j = peer_clerk
	sun_client.stand.jam = peer_clerk
	sun_client.stand.dedicated = true
	verify(peer_clerk.connect_club("127.0.0.1", club_code) == OK, "connect with same profile")


func decision():
	connect_guest()
	verify(
		await until(func(): return peer_clerk.seat > 2 and lead.count == 2, 5.), "no automatic ban"
	)
	verify(
		not lead.roster.has(peer_clerk.seat) and not peer_clerk.roster.has(1),
		"block protects both after seat change"
	)
	mark("bar")
	verify(await receipt("suspended.txt"), "host alone reviews and suspends")
	verify(
		await until(func(): return lead.count == 1 and sun_client.stand.offline(), 5.),
		"live suspension leaves the reporter connected"
	)
	if failures:
		return
	connect_guest()
	verify(
		await until(func(): return sun_client.stand.offline() and not peer_clerk.net, 5.),
		"suspended key cannot re-enter"
	)
	verify(lead.seat == 1 and lead.coins == 4 and lead.ticket > 0, "reporter keeps collection")
	mark("lift")
	verify(await receipt("cleared.txt"), "host lifts suspension")
	sun_client.sit(Vector3(2., 10.29, -3.15), Vector3(.18, 11.51, -3.15))
	connect_guest()
	verify(
		await until(func(): return peer_clerk.seat > 3 and peer_clerk.voices == 4, 5.),
		"lift admits the same profile"
	)
	verify(
		peer_clerk.placed == 32 and peer_clerk.coins == 2, "guest’s furniture and balance intact"
	)
	await pair("return")
	sun_client.zone = "roof"
	sun_client.h.hide()
	sun_client.player.global_position = demo.player.global_transform * Vector3(1., 0., -3.)
	await create_timer(.5).timeout
	verify(
		not lead.roster.has(peer_clerk.seat) and lead.ticket, "lift does not undo personal block"
	)
	await shifted(KEY_BRACKETLEFT)
	verify(lead.ticket > 0, "undo requires confirmation")
	await shifted(KEY_BRACKETLEFT)
	verify(
		await until(
			func(): return lead.roster.has(peer_clerk.seat) and peer_clerk.roster.has(1), 4.
		),
		"mutual visibility only after personal undo"
	)
	await shortcut()
	verify(slip.number == peer_clerk.seat, "newest contact first")
	await press(KEY_RIGHT)
	verify(slip.number == 2, "old and current numbers are independent")
	await press(KEY_ESCAPE)
	await shot("together")


func _save_checks():
	var data = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_steward",
		"scope": "One city and one staged second client with a separate view and home.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "  "))
	file.close()
