extends "v4_tower.gd"
## One full game plus a second copy of the bath scene, with its own
## viewport, club connection and household. Both use the shipped board.
var site
var hroom
var twin
var lead
var other
var fee
var max_error = 0.
var clock_gap = 0.
var turns = 0
var swing_gap = 0.


class SecondHall:
	extends Node3D
	var baths = load("res://showcase/v4/baths.gd").new()
	var stand
	var orchestra
	var player = {}
	var street_scene = {"hint": {"text": ""}, "zoom": false}
	var errands = {"finished": {}}
	var bill
	var menu = false
	var original
	var view

	func district():
		return "overlook"

	func tucked():
		return false

	func shared_card():
		return false

	func setup(companion, railway):
		bill = self
		original = companion
		stand = companion.stand
		orchestra = companion.orchestra
		view = companion.eye
		player = {"global_position": companion.player.global_position, "camera": view}
		global_transform = railway.deck.global_transform
		add_child(baths)
		baths.install(self, railway)
		var key_light = DirectionalLight3D.new()
		key_light.rotation_degrees = Vector3(-52, 29, 0)
		add_child(key_light)
		point_at(Vector3(-16.4, 1., -6.))

	func point_at(point):
		view.look_at(baths.hall.to_global(point))

	func _process(delta):
		if original:
			player.global_position = original.player.global_position
			baths.advance(delta)


func outlet(label):
	await shot(label + "_city")
	var frame = panel.get_texture().get_image()
	frame.save_jpg(folder + "/" + label + "_companion.jpg", .94)


func walk_hall(x, z):
	await walk_to(hroom, Vector2(x, z))
	var pos = hroom.to_local(demo.player.global_position)
	print("BATH walk ", pos)
	verify(
		demo.district() == "overlook" and absf(pos.y) < .16,
		"level aisle " + str(x) + " / " + str(z)
	)


func outbound():
	await super.outbound()
	if failures:
		return
	site = demo.street_scene.songpost.baths
	hroom = site.hall
	await walk_to(deck, Vector2(0, -3.87))
	await walk_to(deck, Vector2(-6.67, -2.85))
	aim(deck, Vector3(-10.48, 1.91, -2.85))
	await shot("gate")
	await walk_to(deck, Vector2(-10.08, -2.85))
	await walk_to(deck, Vector2(-15.46, -2.85))
	var mid = deck.to_local(demo.player.global_position)
	print("BATH stair ", mid)
	verify(
		absf(mid.y - 2.2) < .31 and demo.district() == "overlook", "mid flight without a teleport"
	)
	aim(deck, Vector3(-20.6, 6.12, -2.85))
	await shot("stair")
	if failures:
		return
	await walk_hall(-11.57, -2.85)
	await walk_hall(-12.15, -3.42)
	aim(hroom, Vector3(-16.9, 1.55, -8.2))
	await create_timer(.33).timeout
	await shot("hall")
	clearance()
	aim(hroom, Vector3(-14., 1.73, -11.49))
	await create_timer(.2).timeout
	await shot("pumps")
	verify(site.crew.visible and site.water.visible, "animated bathers on water")
	var volume = AABB(Vector3(-22.4, .03, -11.9), Vector3(12., 5.24, 10.35))
	var conflicts = []
	var horizon = demo.world.find_child("CityHorizon", true, false)
	for part in horizon.find_children("*", "MeshInstance3D", true, false):
		if part.has_meta("v2_city_horizon_building"):
			var body = (
				hroom.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
			)
			if body.intersects(volume):
				conflicts.append(part.name)
	verify(not conflicts, "factory roof clear of hall")
	await walk_hall(-12.15, -10.62)
	aim(hroom, Vector3(-20., 2., -6.3))
	await shot("vault")
	await walk_hall(-20.65, -10.62)
	aim(hroom, Vector3(-16., 1., -7.2))
	await shot("linen")
	await walk_hall(-20.65, -4.14)
	await walk_hall(-16.4, -4.14)
	aim(hroom, Vector3(-16.4, 1.12, -6.))
	await create_timer(.4).timeout
	await shot("dial")
	verify(site.near and site.board.level == 4, "arrive at cold and hot wheels")


func clearance():
	var chorus = demo.orchestra.horizon.get_node("Chorus")
	var anchor = deck.to_local(chorus.global_position)
	print("BATH laundry anchor ", anchor)
	var gap = 99.
	var count = 0
	for petticoat in chorus.get_children():
		var shade = petticoat.get_node_or_null("Parasol")
		if not shade:
			continue
		count += 1
		for draw in shade.find_children("*", "MeshInstance3D", true, false):
			var local = petticoat.global_transform.affine_inverse() * draw.global_transform
			for i in 25:
				var pose = petticoat.transform
				pose.basis = Basis(Vector3.BACK, lerpf(-.61, .61, i / 24.))
				var xform = (
					hroom.global_transform.affine_inverse() * chorus.global_transform * pose * local
				)
				var box = xform * draw.get_aabb()
				gap = minf(gap, -11.9 - box.end.z)
	swing_gap = gap
	print("BATH laundry count ", count, " gap ", gap)
	verify(
		count == 5 and gap > .15 and gap < 9., "five parasols clear the wall across the full swing"
	)


func grip_error(mark):
	var gloves = demo.gloves
	var right = gloves.arms[1]
	var rig = right.skeleton
	var bone = rig.global_transform * rig.get_bone_global_pose(right._fingers[1])
	var tip = gloves.camera.unproject_position(bone * Vector3(0, .041, 0))
	var eye = demo.player.camera
	return (
		(
			tip / Vector2(gloves.view.size)
			- eye.unproject_position(mark) / eye.get_viewport().get_visible_rect().size
		)
		. length()
	)


func crank(side, photo = ""):
	var key = site.panel.keys[side]
	aim(hroom, hroom.to_local(key.global_position))
	await create_timer(.127).timeout
	verify(site.focus == side, "wheel or bell targeted " + str(side))
	var e = InputEventKey.new()
	e.keycode = KEY_E
	e.physical_keycode = KEY_E
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await create_timer(.224).timeout
	if site.moving() and site.pressed == side and demo.gloves.gesture == "shop_tap":
		contacts += 1
		peak_gap = maxf(peak_gap, site.contact.distance_to(key.global_position))
		if side < 2:
			var error = grip_error(key.global_position)
			print("BATH roll ", site.age, " screen gap ", error)
			max_error = maxf(max_error, error)
			verify(error < .065, "glove follows turning crank " + str(side))
	if photo:
		await shot(photo)
	await create_timer(.215).timeout


func shifts():
	fee = demo.errands.pennies
	var board = site.personal
	aim(site.panel, Vector3(.35, .42, .2))
	await create_timer(.18).timeout
	verify(site.focus == -1, "clicking trim cannot pair keepers")
	var activator = site.panel.keys[2]
	aim(hroom, hroom.to_local(activator.global_position))
	await create_timer(.2).timeout
	await pad_press(JOY_BUTTON_DPAD_LEFT)
	verify(site.cursor == 0, "D-pad to cold")
	await pad_press(JOY_BUTTON_DPAD_RIGHT)
	verify(site.cursor == 2, "D-pad to hint")
	await pad_press(JOY_BUTTON_A)
	verify(
		board.level == 4 and "HOT" in site.prompt(),
		"first hint is hot and leaves the pressure alone"
	)
	await pad_press(JOY_BUTTON_B)
	print("BATH back ", site.cursor, " ", site.open(), " ", site.focus)
	verify(site.cursor == -1, "release the pad")
	if failures:
		return
	await crank(1, "hot")
	verify(board.level == 7 and board.solved == 1, "first goal by hot wheel")
	await crank(0, "cold")
	verify(board.level == 5 and board.solved == 1, "first cold cut")
	await crank(0)
	verify(board.level == 3 and board.solved == 2, "second target")
	await crank(1)
	verify(
		board.solved == 3 and site.party > 0. and board.paid, "third target starts the water ballet"
	)
	verify(contacts >= 4 and peak_gap < .01, "live glove tracks the moving handles")
	verify(demo.errands.pennies == fee + 1, "carpetbag wage")
	var copy = preload("res://showcase/neighbourhood.gd").new()
	var restored = {"owned": {}, "finished": {}, "pennies": 0}
	copy.restore(restored)
	verify(
		restored.pennies == fee + 1 and restored.finished.get("Baths.shifts") == 1,
		"local order and wage survive restore"
	)
	aim(hroom, Vector3(-16.4, 1.24, -7.9))
	await create_timer(.52).timeout
	await shot("whirl")
	await create_timer(1.18).timeout
	await shot("steam")
	verify(
		await until(func(): return board.order == 1 and board.solved == 0, 3.),
		"fresh order and second shift"
	)
	for n in 6:
		board.order = n
		board.level = 4
		board.solved = 0
		for j in 18:
			if board.solved == 3:
				break
			board.spin(board.tip())
		verify(board.solved == 3, "tip can solve all three marks on order " + str(n))
	site.start_shift()


func neighbour_key(wheel):
	var remote = twin.baths
	var key = remote.panel.keys[wheel]
	twin.point_at(remote.hall.to_local(key.global_position))
	await create_timer(.1).timeout
	var e = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	verify(remote.use(e), "second viewport click " + str(wheel))
	await create_timer(.46).timeout


func teamed():
	return lead.role == 2 and other.role == 3 and lead.partner == 2 and other.partner == 1


func agreement():
	return (
		lead.level == other.level
		and lead.order == other.order
		and lead.solved == other.solved
		and lead.serial == other.serial
	)


func broadcast():
	await press(KEY_F4)
	verify(await enter("invite"), "take shift at dedicated club")
	if failures:
		return
	var j = demo.stand.jam
	lead = j.baths
	verify(await until(func(): return lead.nonce and site.board == lead, 5.), "club pump active")
	verify(
		j.coins == 4 and lead.total == 0 and lead.level == 4, "club independent of personal work"
	)
	sun_client = Guest.new()
	panel.size = Vector2i(1152, 648)
	panel.own_world_3d = true
	panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(panel)
	panel.add_child(sun_client)
	verify(
		sun_client.start(demo.orchestra, FileAccess.get_file_as_string(folder + "/invite")),
		"second connection"
	)
	sun_client.zone = "overlook"
	sun_client.h.hide()
	sun_client.player.global_position = hroom.to_global(Vector3(-15.56, .02, -4.34))
	twin = SecondHall.new()
	panel.add_child(twin)
	twin.setup(sun_client, rail)
	var remote = sun_client.j
	other = remote.baths
	verify(
		await until(func(): return remote.seat == 2 and other.nonce and lead.nonce, 5.),
		"independent second keeper"
	)
	if failures:
		return
	await crank(2)
	verify(lead.role == 1 and not other.partner, "first bell cannot take over another board")
	await neighbour_key(2)
	verify(await until(teamed, 3.), "two bell rings assign cold and hot")
	if failures:
		return
	await crank(1)
	verify(
		lead.level == 4 and other.level == 4 and not lead.serial,
		"wrong wheel leaves both dials alone"
	)
	await crank(2)
	verify(
		await until(
			func(): return not lead.role and not other.role and lead.nonce and other.nonce, 3.
		),
		"withdraw closes both boards"
	)
	await crank(2)
	await neighbour_key(2)
	verify(await until(teamed, 3.), "new shift needs both keepers")
	if failures:
		return
	for wheel in [1, 0, 0, 1]:
		var last = lead.serial
		if wheel:
			await neighbour_key(1)
		else:
			await crank(0)
		verify(
			await until(func(): return lead.serial > last and agreement(), 2.),
			"both gauges track stroke " + str(turns + 1)
		)
		if failures:
			return
		turns += 1
		aim(hroom, Vector3(-16.4, 1.18, -7.))
		twin.point_at(Vector3(-16.4, 1.18, -7.))
		if turns == 2:
			await outlet("pair")
	verify(
		lead.solved == 3 and other.solved == 3 and lead.finale == other.finale, "one finale time"
	)
	verify(
		j.coins == 5 and remote.coins == 5 and lead.paid and other.paid, "one penny to each keeper"
	)
	verify(demo.errands.pennies == fee + 1, "carpetbag unchanged by club")
	await create_timer(.48).timeout
	clock_gap = absf(site.party - twin.baths.party) * 4.
	verify(site.party > 0. and clock_gap < .15, "two ballet clocks within 150 ms")
	await outlet("ballet")
	verify(
		await until(
			func(): return agreement() and lead.order == 1 and not lead.role and not other.role, 5.
		),
		"roles released at final bow"
	)
	verify(
		lead.cooldown > 0 and other.cooldown > 0 and lead.total == 1 and other.total == 1,
		"cooldowns and both shift records"
	)
	await crank(2)
	await neighbour_key(2)
	verify(await until(teamed, 3.), "second commission")
	sun_client.hold = true
	verify(
		await until(func(): return lead.role == 0 and not lead.partner and not other.active, 3.),
		"pause releases both keepers"
	)
	sun_client.hold = false
	verify(
		await until(func(): return other.nonce and not other.role, 3.),
		"resume requires fresh consent"
	)
	sun_client.j.stop()
	twin.original = null
	await press(KEY_F4)
	await press(KEY_0)
	verify(not demo.stand.dedicated and site.board == site.personal, "personal shift on exit")


func inbound():
	await walk_hall(-12.18, -3.55)
	await walk_hall(-11.5, -2.85)
	aim(deck, Vector3(-8., 1.2, -2.85))
	await shot("down")
	await walk_to(deck, Vector2(-15.42, -2.85))
	await walk_to(deck, Vector2(-9.11, -2.85))
	await walk_to(deck, Vector2(-2.66, -3.7))
	verify(not site.crew.visible and not site.near, "pool effects sleep off the approach")
	if failures:
		return
	await super.inbound()


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_baths",
		"scope":
		"Staged platform and second player, real walks and two rendered baths in one process.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"status": "PASS" if not failures else "FAIL",
		"glove_contacts": contacts,
		"max_target_gap": peak_gap,
		"max_screen_fraction": max_error,
		"clock_gap_seconds": clock_gap,
		"laundry_gap": swing_gap,
		"shared_strokes": turns
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
