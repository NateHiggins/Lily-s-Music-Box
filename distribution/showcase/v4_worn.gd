extends "v4_club.gd"
## One window, one actual route through Radio Service, a second
## listener socket at the Orison and the packaged club on loopback.
const TUNE = 2810201
var desk
var radio
var link
var cabinet
var shops
var heard = {}
var observer = {}


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.get("ready_for_input") == true, 600.), "open playbill")
	if not failures:
		verify(await enter("invite"), "register presenter")
	if not failures:
		verify(
			await until(func(): return FileAccess.file_exists(folder + "/ready"), 6.),
			"roof listener ready"
		)
	if not failures:
		await approach()
	if not failures:
		await audition()
	if not failures:
		await broadcast()
	if not failures:
		await local()
	mark("done")
	_save_checks()
	quit(failures)


func stride(hall, target):
	var body = demo.player
	for i in 200:
		var at = hall.to_local(body.global_position)
		var vector = Vector3(target.x - at.x, 0., target.y - at.z)
		if vector.length() < .095:
			break
		body.autopilot = hall.global_basis * vector.normalized()
		await physics_frame
	body.autopilot = Vector3.ZERO
	await create_timer(.26).timeout
	var end = hall.to_local(body.global_position)
	print("RADIO approach ", target, " actual ", end)
	verify(Vector2(end.x, end.z).distance_to(target) < .27, "walk to " + str(target))


func approach():
	radio = demo.stand.jam
	link = radio.studio
	demo._finish_roof(false)
	verify(
		await until(
			func():
				return demo.street_scene and demo.street_scene.phase == demo.street_scene.Phase.WALK,
			22.
		),
		"land"
	)
	if failures:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	demo.street_scene.house.next_practice = 99999.
	var hall = demo.parked_bar.post.resident_hall
	shops = hall.shops
	var frame = hall.global_transform.affine_inverse() * shops.doors[6].global_transform
	var centre = frame * Vector3.RIGHT
	stage(
		hall,
		centre + frame.basis.z * 1.16 + Vector3.UP * .06,
		centre - frame.basis.z * 2. + Vector3.UP * 1.5
	)
	verify(
		await until(func(): return demo.district() == "arcade" and shops.studio != null, 6.),
		"Radio Service reached from the gallery"
	)
	if failures:
		return
	desk = shops.studio
	cabinet = desk.console
	print("RADIO entrance ", centre, " point ", cabinet.global_position)
	await create_timer(.56).timeout
	await shot("door")
	await stride(hall, Vector2(18.97, 52.58))
	aim(cabinet, Vector3(0., 1.49, .31))
	await create_timer(.69).timeout
	await shot("console")
	verify(shops.last_room == 6 and shops.press != null, "radio and enamel machines coexist")
	print(
		"RADIO station ",
		radio.where,
		" at ",
		radio.here[1],
		" dial ",
		link.active,
		" ",
		link.ready,
		" ",
		link.tune
	)
	verify(
		await until(func(): return link.ready and link.tune == TUNE, 4.),
		"only the presenter's filed tune at the console"
	)
	verify(not radio.record and not radio.tracks.size(), "studio never interpreted as a cut disc")


func point_key(i):
	aim(cabinet, cabinet.targets[i])
	var ok = await until(func(): return desk.feeling == i and not desk.moving(), 1.4)
	verify(ok, "aim at " + cabinet.LEGENDS[i])
	if not ok:
		print("RADIO AIM ", desk.feeling, " ", desk.aimed(), " ", desk.hint)
	return ok


func tap_key(i, picture = "", pad = false):
	if not await point_key(i):
		return
	var e = InputEventJoypadButton.new() if pad else InputEventKey.new()
	if pad:
		e.button_index = JOY_BUTTON_A
	else:
		e.physical_keycode = KEY_E
		e.keycode = KEY_E
	for down in [true, false]:
		e.pressed = down
		root.push_input(e, true)
		await process_frame
		e = e.duplicate()
	var contact = await until(func(): return cabinet.pressed == i and desk.age >= .21, .68)
	verify(
		contact and desk.moving() and shops.pose == "shop_tap",
		"glove follows " + cabinet.LEGENDS[i]
	)
	if contact:
		var face = cabinet.to_global(cabinet.keys[i].position + Vector3.BACK * .03)
		verify(
			shops.button().distance_to(face) < .001 and demo.gloves.gesture == "shop_tap",
			"fingertip target tracks the depressed face"
		)
	if picture:
		await shot(picture)
	await create_timer(.25).timeout


func choose(button):
	for down in [true, false]:
		var e = InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		root.push_input(e, true)
		await process_frame
	await create_timer(.13).timeout


func audition():
	aim(cabinet, Vector3(0., 1.51, .31))
	await create_timer(.22).timeout
	await choose(JOY_BUTTON_DPAD_LEFT)
	verify(desk.feeling == 2 and cabinet.highlight == 2, "D-pad highlights Cancel from the dial")
	await choose(JOY_BUTTON_DPAD_RIGHT)
	verify(desk.feeling == 0 and cabinet.highlight == 0, "D-pad wraps from Cancel to Listen")
	await choose(JOY_BUTTON_DPAD_RIGHT)
	verify(desk.feeling == 1 and desk.aimed() == 3, "Cue selected without precision aim")
	await choose(JOY_BUTTON_A)
	verify(
		desk.armed > 0. and link.state == link.State.OPEN,
		"controller first press cannot air a card"
	)
	await shot("pad")
	await choose(JOY_BUTTON_B)
	verify(not desk.armed and cabinet.highlight == -1 and not paused, "B cancels and clears focus")
	await tap_key(0, "listen", true)
	verify(desk.preview == TUNE and desk.attacks > 0, "A previews the card locally")
	await until(func(): return desk.sounded >= 9, 3.)
	verify(
		cabinet.beat >= 0 and desk.voices.has(16), "clarinet answers the bells under the live dial"
	)
	verify(link.state == link.State.OPEN and radio.source == 255, "audition stays off air")
	await tap_key(2)
	verify(desk.preview == 0, "Cancel cuts local preview")
	await tap_key(1, "arm")
	verify(desk.armed > 0. and link.state == link.State.OPEN, "one press stays private")
	await point_key(0)
	verify(desk.armed == 0., "looking away cancels confirmation")
	if failures:
		return
	await until(func(): return fposmod(radio.clock, 32.) < 22., 12.)
	await reserve()
	await tap_key(2, "cancel")
	verify(await until(func(): return link.state == link.State.OPEN, 1.4), "withdraw before air")


func reserve():
	await tap_key(1)
	await tap_key(1)
	verify(
		await until(func(): return link.state == link.State.QUEUED, 1.4),
		"double cue reserves one station break"
	)


func broadcast():
	await reserve()
	if failures:
		return
	mark("queued")
	aim(cabinet, Vector3(0., 1.515, .31))
	await create_timer(.3).timeout
	await shot("queue")
	var slot = radio.slot + 1
	var started = await until(func(): return desk.on_air, 35.)
	verify(
		started and radio.slot == slot and radio.serial == TUNE,
		"confirmed next WORN slot carries correct score"
	)
	if not started:
		return
	verify(radio.audience == 2 and link.state == link.State.LIVE, "two WORN listeners")
	var end = Time.get_ticks_msec() + 6600
	var captured = false
	while desk.on_air and Time.get_ticks_msec() < end:
		if desk.sounded >= 0:
			heard[desk.sounded] = true
		if not captured and desk.sounded >= 5:
			await shot("on_air")
			captured = true
		await process_frame
	verify(captured and heard.size() >= 14 and heard.has(15), "both bars reach the studio speaker")
	verify(
		link.state == link.State.REST and radio.source == 255,
		"house programme resumes with a turn for another artist"
	)
	verify(
		await until(func(): return FileAccess.file_exists(folder + "/listener.json"), 3.),
		"second receiver report"
	)
	if FileAccess.file_exists(folder + "/listener.json"):
		observer = JSON.parse_string(FileAccess.get_file_as_string(folder + "/listener.json"))
		print("RADIO second seat ", observer)
		verify(
			(
				observer.get("status") == "PASS"
				and observer.get("slot") == slot
				and observer.get("serial") == TUNE
			),
			"separate listener confirms the same complete spot"
		)
	await tap_key(1)
	verify(not desk.armed and link.state == link.State.REST, "cannot take the next artist's slot")


func local():
	# Verify the other side of the original ledger before leaving the shop.
	aim(shops, shops.marks[6].origin + Vector3.UP * .26)
	await create_timer(.45).timeout
	verify(shops.focus == 6 and desk.feeling == -1, "original horn still reachable")
	await shot("horn")
	mark("done")
	demo.stand.clear()
	await create_timer(.35).timeout
	await tap_key(1)
	verify(
		desk.rehearsal and not desk.on_air and desk.preview == desk.HOUSE,
		"local rehearsal needs no account"
	)
	await shot("local")
	await tap_key(2)
	await press(KEY_E)
	await create_timer(.19).timeout
	verify(not desk.rehearsal and desk.preview == 0, "rehearsal stop")


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_worn",
		"scope": "Loopback operator and scripted receiver. Staged shop approach and filed card.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"receiver": observer,
		"steps": heard.keys(),
		"status": "PASS" if not failures else "FAIL"
	}
	receipt.store_string(JSON.stringify(result, "  "))
	receipt.close()
