extends "v4_tower.gd"
## Share the real Eastern Plaza train and roof walk with the radio probe.
## The second client uses the same club as the visitor probe, on a second
## connection. Its garden positions and both players' visit to 4B are staged.
var roof
var florist
var neighbour
var buyer
var paid
var picked = []
var pad_error = 0.
var plucks = 0


func outbound():
	await super.outbound()
	if failures:
		return
	roof = demo.street_scene.songpost.gardens
	await walk_to(deck, Vector2(0, -3.93))
	await walk_to(deck, Vector2(8.28, -3.9))
	aim(deck, Vector3(11., 1.79, -3.9))
	await shot("gate")
	await walk_to(deck, Vector2(12., -3.9))
	aim(deck, Vector3(16.5, 1.3, -8.82))
	await create_timer(.45).timeout
	await shot("promenade")
	verify(roof.inside and demo.district() == "overlook", "continuous walk past fifth key")
	var volume = AABB(Vector3(10.42, .04, -11.95), Vector3(11.93, 3.87, 10.43))
	var shells = demo.world.find_child("CityHorizon", true, false)
	var conflicts = []
	for part in shells.find_children("*", "MeshInstance3D", true, false):
		if part.has_meta("v2_city_horizon_building"):
			var room = (
				deck.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
			)
			if room.intersects(volume):
				conflicts.append(part.name)
	verify(conflicts.is_empty(), "no horizon shell cuts through the terrace")
	await walk_to(deck, Vector2(12., -10.))
	await walk_to(deck, Vector2(20.4, -10.))
	verify(demo.district() == "overlook", "far corner remains on elevated platform")
	aim(deck, Vector3(11., 1.34, -4.))
	await shot("return_view")
	await walk_to(deck, Vector2(12., -10.))
	await walk_to(deck, Vector2(12., -7.18))


func station(i):
	return Vector2(14. + 2.5 * i, -7.18) if i < 3 else Vector2(20.7, -3.92)


func attend(i):
	await walk_to(deck, station(i))
	aim(deck, roof.bench.keys[i].position)
	await create_timer(.28).timeout
	verify(roof.focus == i, "faced control " + str(i))


func tap(i, photo = ""):
	aim(deck, roof.bench.keys[i].position)
	await create_timer(.12).timeout
	verify(roof.bench.aim(demo.player.camera) == i, "aim " + str(i))
	var previous = florist.receipt if florist else 0
	var e = InputEventKey.new()
	e.physical_keycode = KEY_E
	e.keycode = KEY_E
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await create_timer(.205).timeout
	if roof.moving() and roof.pressed == i and demo.gloves.gesture == "shop_tap":
		contacts += 1
		peak_gap = maxf(peak_gap, roof.contact.distance_to(roof.bench.keys[i].global_position))
	if photo:
		await shot(photo)
		if i < 3:
			var head = roof.plants.grips[i]
			var error = glove_error(head.global_position)
			print("CUT flower ", i, " pad error ", error, " at ", roof.age)
			pad_error = maxf(pad_error, error)
			plucks += 1
			verify(head.visible and error < .055, "index pad on moving flower " + str(i))
			verify("WORN" not in demo.street_scene.hint.text, "florist owns garden prompt")
			var before = roof.draft
			roof.choose(i)
			verify(roof.draft == before, "one stem per regrowth")
			await create_timer(.64).timeout
			verify(head.visible and head.scale.is_equal_approx(Vector3.ONE), "bloom regrows")
	if florist:
		verify(await until(func(): return florist.receipt > previous, 2.), "ack " + str(i))
	await create_timer(.22).timeout


func counter():
	await walk_to(deck, Vector2(18.68, -3.93))
	await attend(4)


func glove_error(mark):
	var gloves = demo.gloves
	var right = gloves.arms[1]
	var rig = right.skeleton
	var bone = rig.global_transform * rig.get_bone_global_pose(right._fingers[1])
	var tip = gloves.camera.unproject_position(bone * Vector3(0, .041, 0))
	var eye = demo.player.camera
	var goal = eye.unproject_position(mark)
	var size = eye.get_viewport().get_visible_rect().size
	return (tip / Vector2(gloves.view.size) - goal / size).length()


func shifts():
	paid = demo.errands.pennies
	for i in 3:
		await attend(i)
		await tap(i, "pick" + str(i))
		picked.append(roof.draft)
		verify(roof.draft == [1, 5, 18][i], "personal stem " + str(i + 1))
	if failures:
		return
	await counter()
	for i in 3:
		demo.preview_clock.seek([480., 1030., 1410.][i])
		aim(deck, Vector3(20.72, 1.27, -5.74))
		await create_timer(.7).timeout
		verify(roof.shift == i and roof.plants.visible, "basket shift " + str(i))
		await shot("basket" + str(i))
		aim(deck, roof.bench.caption.position)
		verify(roof.bench.aim(demo.player.camera) == -1, "order card is not a trade button")
	aim(deck, roof.bench.keys[4].position)
	await process_frame
	await pad_press(JOY_BUTTON_DPAD_LEFT)
	verify(roof.cursor == 3, "d-pad to undo")
	await pad_press(JOY_BUTTON_A)
	verify(roof.draft == 5, "undo last flower")
	await pad_press(JOY_BUTTON_B)
	verify(roof.cursor == -1, "B releases table")
	if failures:
		return
	await walk_to(deck, Vector2(18.82, -3.9))
	await attend(2)
	await tap(2)
	await counter()
	await tap(4, "wrapped")
	verify(demo.errands.pennies == paid + 1 and not roof.draft, "wrap pays one personal penny")
	verify(roof.order == 20, "second order")
	var copy = preload("res://showcase/neighbourhood.gd").new()
	var restored = {"owned": {}, "finished": {}, "pennies": 0}
	copy.restore(restored)
	verify(
		restored.pennies == paid + 1 and restored.finished.get("Gardens.vase") == 18,
		"saved personal vase and fee"
	)
	verify(contacts >= 4 and peak_gap < .05, "glove follows flower and brass key targets")


func guest_pick(i):
	sun_client.player.global_position = deck.to_global(
		Vector3(station(i).x - .47, .02, station(i).y)
	)
	var box = neighbour.florist
	await create_timer(.32).timeout
	verify(await until(func(): return box.nonce != 0, 2.), "guest garden ticket")
	var old = box.receipt
	verify(box.choose(i, box.nonce), "guest chooses " + str(i))
	verify(await until(func(): return box.receipt > old, 2.), "guest confirms " + str(i))


func broadcast():
	await press(KEY_F4)
	verify(await enter("invite"), "enter club from garden")
	if failures:
		return
	buyer = demo.stand.jam
	florist = buyer.florist
	verify(
		await until(func(): return florist.nonce and roof.link == florist, 4.),
		"host florist ticket"
	)
	sun_client = Guest.new()
	panel.size = Vector2i(768, 432)
	panel.own_world_3d = true
	panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(panel)
	panel.add_child(sun_client)
	verify(
		sun_client.start(demo.orchestra, FileAccess.get_file_as_string(folder + "/invite")),
		"start second household"
	)
	sun_client.zone = "overlook"
	sun_client.h.hide()
	sun_client.player.global_position = deck.to_global(Vector3(14., .02, -7.2))
	neighbour = sun_client.j
	verify(
		await until(func(): return neighbour.seat == 2 and neighbour.florist.nonce, 5.),
		"independent visitor on terrace"
	)
	if failures:
		return
	verify(buyer.coins == 4 and not florist.saved, "club starts separate from carpetbag")
	await walk_to(deck, Vector2(14., -3.92))
	for i in [0, 2, 2]:
		await attend(i)
		await tap(i)
	if failures:
		return
	verify(florist.held == 21, "draft needs a poppy")
	await counter()
	await tap(5)
	verify(florist.seconds > 0, "open trade requires explicit action")
	verify(not florist.choose(4, florist.nonce + 1), "stale table cannot wrap a changed draft")
	var live_seconds = florist.seconds
	florist.seconds = 0
	roof.choose(5)
	verify(florist.button == 6, "visible STOP survives an expiry between frames")
	florist.seconds = live_seconds
	florist.button = -1
	await tap(5)
	verify(not florist.seconds, "withdraw before matching")
	for i in [2, 1, 0]:
		await guest_pick(i)
	if failures:
		return
	await guest_pick(5)
	verify(neighbour.florist.seconds > 0 and florist.held == 21, "one offer alone cannot swap")
	await tap(5)
	verify(
		await until(func(): return florist.held == 18 and neighbour.florist.held == 37, 3.),
		"centre stems cross once"
	)
	verify(not florist.saved and not neighbour.florist.saved, "neither arrangement filed by swap")
	if failures:
		return
	aim(deck, Vector3(20.54, 1.12, -5.52))
	await shot("exchange")
	await tap(4)
	verify(
		florist.saved == 18 and buyer.coins == 5 and florist.cooldown > 0,
		"club pays bouquet exactly once"
	)
	await guest_pick(4)
	verify(
		neighbour.florist.saved == 37 and neighbour.coins == 4,
		"other visitor keeps a custom bouquet"
	)
	verify(demo.errands.pennies == paid + 1, "club does not spend home fee")
	await walk_to(deck, Vector2(12., -3.9))
	await walk_to(deck, Vector2(8.2, -3.9))
	verify(not florist.active and not florist.held, "walk out closes the workbench")
	await visit()
	await walk_to(deck, Vector2(0., -3.9))
	await press(KEY_F4)
	await press(KEY_0)
	verify(not demo.stand.dedicated, "solo for return train")


func visit():
	var h = demo.street_scene.house
	sun_client.player.global_position = deck.to_global(Vector3(9.49, .02, -3.92))
	verify(
		await until(func(): return buyer.roster.has(2) and neighbour.roster.has(1), 4.),
		"gardeners meet back on platform"
	)
	await create_timer(.44).timeout
	verify(
		not buyer.room_bouquet and not neighbour.room_bouquet,
		"home arrangements hidden on the platform"
	)
	verify(neighbour.control(KEY_V, 1), "visitor invites the city player")
	verify(await until(func(): return buyer.kind == buyer.INVITE, 3.), "invitation delivered")
	await press(KEY_Y)
	verify(await until(func(): return buyer.kind == buyer.VISIT, 4.), "explicit visit consent")
	if failures:
		return
	h.next_practice = 99999.
	h.enter(true)
	await create_timer(.82).timeout
	var at = Vector3(3.29, 10.29, -4.66)
	var look = Vector3(3.84, 11.45, -6.18)
	await place(h, at, look)
	verify(
		await until(func(): return demo.flower_code == 18 and not buyer.shared, 3.),
		"waiting player still sees their own flowers"
	)
	sun_client.sit(Vector3(2.08, 10.29, -4.3), look)
	verify(
		await until(
			func():
				return (
					buyer.shared
					and neighbour.shared
					and demo.flower_code == 37
					and neighbour.room_bouquet == 37
				),
			5.
		),
		"guest sees only host vase once both arrive"
	)
	if not failures:
		await create_timer(.4).timeout
		await shot("visit_flowers")
	sun_client.hold = true
	verify(
		await until(func(): return not buyer.shared and demo.flower_code == 18, 4.),
		"brief pause hides the borrowed flowers"
	)
	sun_client.hold = false
	verify(
		await until(func(): return buyer.shared and demo.flower_code == 37, 4.),
		"resume restores correct vase"
	)
	await press(KEY_N)
	verify(
		await until(func(): return not buyer.direction and demo.flower_code == 18, 4.),
		"ending visit restores the visitor's own bouquet"
	)
	await shot("private_flowers")
	h.exit_house()
	await place(deck, Vector3(8.24, .03, -3.95), Vector3(0., 1.7, -3.9))


func inbound():
	await super.inbound()
	if failures:
		return
	var h = demo.street_scene.house
	h.next_practice = 99999.
	h.enter(true)
	await create_timer(1.).timeout
	await place(h, Vector3(3.48, 10.29, -4.61), Vector3(3.83, 11.49, -6.18))
	verify(
		demo.flower_code == 18 and is_instance_valid(demo.flower_vase),
		"personal bouquet on 4B desk"
	)
	await shot("home_flowers")
	neighbour.stop()


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var r = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_gardens",
		"scope":
		"Staged platform and 4B, train and terrace controls, second local client with staged poses.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"status": "PASS" if not failures else "FAIL",
		"glove_contacts": contacts,
		"max_target_gap": peak_gap,
		"picks": picked,
		"plucks": plucks,
		"max_screen_fraction": pad_error
	}
	file.store_string(JSON.stringify(r, "  "))
	file.close()
