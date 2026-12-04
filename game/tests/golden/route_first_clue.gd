extends "res://tests/orison_v2_vertical_route_test.gd"

const Hand := preload("res://tests/fixed_gesture_patrol_hand.gd")
var checks: Dictionary = {}
var hand: Node

func _tea_check(label: String, passed: bool) -> bool:
	checks[label] = passed
	_require_record(label, passed)
	return passed

func _require_record(label: String, passed: bool) -> void:
	print("FIRST CLUE: ", "PASS " if passed else "FAIL ", label)
	if not passed:
		failures.append(label)

func _walk_all(points: Array) -> bool:
	for point: Vector3 in points:
		if not await _walk(point):
			return false
	return true

func _key(code: int, unicode: int = 0, control := false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.unicode = unicode if pressed else 0
		event.ctrl_pressed = control
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().process_frame

func _until(condition: Callable, seconds := 20.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while not bool(condition.call()) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return bool(condition.call())

func _command(text: String) -> bool:
	var carrier: Node = world.service_set_carrier
	var session: Node = carrier.session
	var paper: Node = carrier.device.teletype
	var opened := false
	for attempt: int in 2:
		if not _tea_check("radio and paper available before " + text, await _until(
				func(): return session.available() and paper.copy_delivered() and session._loop_slips.is_empty())):
			return false
		if not carrier.reading:
			await _key(KEY_E)
		await _key(KEY_ENTER)
		opened = await _until(func(): return session.typing and carrier.rig.typing_ready())
		if opened:
			break
		# A received copy can come due on the loop's one-second poll and take the paper
		# between the look and the key; a person waits for it and presses again.
		print("COMMAND RETRY ", text, " slips=", session._loop_slips.size(), " delivered=", paper.copy_delivered(), " reading=", carrier.reading)
		await _clear_reading()
	if not _tea_check("live keyboard opens for " + text, opened):
		return false
	await _key(KEY_A, 0, true)
	for glyph: String in text:
		await _key(glyph.to_upper().unicode_at(0), glyph.unicode_at(0))
	if not _tea_check("ordinary keys type " + text, session._edit.text == text):
		return false
	await _key(KEY_ENTER)
	return _tea_check("printed reply finishes for " + text, await _until(
			func(): return not session.typing and paper.copy_delivered() and session._loop_slips.is_empty()))

func _clear_reading() -> void:
	if world.service_set_carrier.reading:
		await _key(KEY_E)

func _move_grip(grip: Node, point: Vector3, wanted: float) -> bool:
	var target: Dictionary = {}
	for attempt: int in 2:
		player.face_world_point(point)
		await get_tree().physics_frame
		await get_tree().physics_frame
		target = player._grab.find_target()
		if target.get("owner") == grip:
			break
		var aim := -player.camera.global_basis.z
		print("FIRST CLUE RAY: ", grip.get_path(), " attempt=", attempt, " actual=", target.get("owner"), " position=", player.global_position,
				" camera=", player.camera.global_position, " target=", point, " range=", player.camera.global_position.distance_to(point),
				" aim_error_deg=", rad_to_deg(aim.angle_to(point - player.camera.global_position)), " inspecting=", player.inspecting(),
				" last_hit=", player._grab.last_hit.get("collider"), " grab_active=", player._grab.active())
		# A missed reach is tried once more after a breath, as a person would.
		await get_tree().create_timer(1.5).timeout
	if target.get("owner") != grip:
		return false
	hand.click()
	var began: bool = player._grab.active()
	if not began or player._grab.target.get("owner") != grip:
		print("FIRST CLUE GRAB: acquire ", grip.get_path(), " active=", began, " captured=", player.pointer_captured(),
				" call_locked=", player.call_locked, " mouse_released=", player.mouse_released)
		return false
	var contact_local: Vector3 = player._grab.contact
	var path: NodePath = grip.get_path()
	var extent: float = grip.reach
	var direction: Vector2 = grip.gesture
	var last_travel: float = 0.0
	for tick in range(24):
		if not is_instance_valid(grip) or not player._grab.active():
			break
		last_travel = grip.travel
		var remaining := wanted - last_travel
		if absf(remaining) < .000001:
			break
		var motion := InputEventMouseMotion.new()
		motion.relative = direction * 220.0 * clampf(remaining / extent, -.12, .12)
		motion.screen_relative = motion.relative
		player._unhandled_input(motion)
		await get_tree().physics_frame
	var still_held: bool = player._grab.active()
	if is_instance_valid(grip):
		last_travel = grip.travel
		var contact: Vector3 = grip.part.to_global(contact_local)
		var ray := PhysicsRayQueryParameters3D.create(player.camera.global_position, contact)
		ray.collide_with_areas = true
		ray.exclude = [player.get_rid()]
		var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(ray)
		var collider := hit.get("collider") as Node
		print("FIRST CLUE GRAB: ", path, " travel=", last_travel, " wanted=", wanted, " held=", still_held,
				" first_hit=", str(collider.get_path()) if collider != null else "<none>")
	else:
		print("FIRST CLUE GRAB: ", path, " consumed during the physical gesture")
	if still_held:
		hand.click()
	await get_tree().physics_frame
	return true

func _case_wall() -> bool:
	var loop: Node = world.temporal_loop
	var stage: Node = world.loop_stage
	var frame: Transform3D = stage._wall_frame
	var eye := frame.origin + frame.basis.z * .9
	var feet: Vector3 = world.adapter.root.to_local(eye)
	feet.y = 9.6
	if not await _walk(feet):
		return false
	for id: String in stage.covers:
		if id in loop.covers_down():
			continue
		var cover: Node3D = stage.covers[id]
		var grip: Node = cover.get_meta("grip")
		if not _tea_check("physical cover is taken down: " + id,
				await _move_grip(grip, cover.global_position, grip.reach) and id in loop.covers_down()):
			return false
	if not _tea_check("the cleared wall admits the first carried clue", loop.wall_cleared() and stage.tucked_item == "order_slip"):
		return false
	var pin: Node = stage.tucked_grip
	if not _tea_check("pinned the actual order slip", await _move_grip(pin, stage.tucked.global_position, pin.reach)
			and loop.pinned("order_slip")):
		return false
	var p: Node3D = stage.loose_tag
	var day: int = loop.item_day("order_slip")
	if not _tea_check("the physical date tag files June 13", await _move_grip(stage.loose_tag_grip, p.global_position,
			stage.year_length() * float(day) / loop.days_in_year()) and loop.dated("order_slip")):
		return false
	var card: Node3D = stage.wall_cards["order_slip"]
	var grip: Node = card.get_meta("grip")
	if not _tea_check("the order slip gives its filing string", await _move_grip(grip, card.global_position, grip.reach)
			and stage.string_from == "order_slip"):
		return false
	var cell: Node3D = stage.cell_pins["6C"]
	var cell_grip: Node = cell.get_meta("grip")
	return _tea_check("the actual 6C map pin files the place", await _move_grip(cell_grip, cell.global_position, cell_grip.reach)
			and loop.filed("order_slip"))

func walk_tea() -> void:
	hand = Hand.new()
	add_child(hand)
	hand.player = player
	var loop: Node = world.temporal_loop
	if not _tea_check("the actual handoff offers the unworked 6C visit",
			not loop.awaiting_introduction() and loop.unlocked() == ["tea"] and not loop.in_visit()
			and world.player_unit() == "4B" and not player.noclip):
		return
	if not await _command("jump 1"):
		return
	if not _tea_check("ordinary JUMP reaches the June 13 visit while standing in 4B",
			loop.visit_anchor() == "tea" and loop.today() == "1929-06-13" and world.player_unit() == "4B"
			and loop.steps_done() == 0):
		return
	await _clear_reading()
	var room: String = world.room_at_world(player.global_position + Vector3.UP * .6)
	print("FIRST CLUE START ", room, " ", world.adapter.root.to_local(player.global_position))
	if room == "F04_B_ALCOVE":
		if not await _walk_all([Vector3(-11.95,9.6,7.25), Vector3(-9.8,9.6,7.25), Vector3(-9.8,9.6,5.5)]):return
	elif room == "F04_B_BATH":
		if not await _walk_all([Vector3(-7.9,9.6,4.75), Vector3(-10.5,9.6,4.75)]):return
	if room in ["F04_B_ALCOVE", "F04_B_BATH", "F04_B_PRIVATE_HALL", "F04_B_ALCOVE_APPROACH"]:
		if not await _walk_all([Vector3(-10.05,9.6,4.0), Vector3(-10.05,9.6,2.25),Vector3(-10.8,9.6,2.25)]):return
	var hall := [Vector3(-10.8,9.6,0), Vector3(-8.3,9.6,0), Vector3(-6.65,9.6,0),
		Vector3(-4.65,9.6,0),Vector3(-1.75,9.6,0),Vector3(-1.75,9.6,-3.4),Vector3(1.925,9.6,-3.4)]
	if not await _walk_all(hall):return
	if not _tea_check("walked out of 4B by the joint passage", world.player_unit() == "" and player.is_on_floor()):return
	for floor: float in [9.6,12.8]:
		if not await _walk_all([Vector3(1.925,floor+1.6,1.3),Vector3(3.975,floor+1.6,1.3),Vector3(3.975,floor+3.2,-2.4),
				Vector3(3.975,floor+3.2,-3.4),Vector3(1.925,floor+3.2,-3.4)]):return
	var upper := [Vector3(-1.75,16,-3.4),Vector3(-1.75,16,0),Vector3(-.85,16,2.7),Vector3(-.85,16,3.15),
		Vector3(-.85,16,4.55),Vector3(-.85,16,7.05),Vector3(-2.35,16,8.55),Vector3(-3.12,16,8.6)]
	if not await _walk_all(upper):return
	if not _tea_check("walked the real stair and 6C door to the first study", world.player_unit() == "6C"
			and await _until(func(): return loop.steps_done() == 1)):return
	var stage: Node = world.loop_stage
	var tray: Node = stage.grips["6C_tea_tray"]
	if not _tea_check("actual tray pull exposes the tea order", await _move_grip(tray, tray.part.global_position + Vector3.UP*.008, tray.reach)
			and loop.clue_ready()):return
	var slip: Node3D = stage.cards["order_slip"]
	var slip_grip: Node = slip.get_meta("grip")
	if not _tea_check("ordinary pickup takes the exposed clue", await _move_grip(slip_grip, slip.global_position + Vector3.UP*.008, slip_grip.reach)
			and loop.holds("order_slip")):return
	upper.reverse()
	if not await _walk_all(upper.slice(1) + [Vector3(1.925,16,-3.4)]):return
	for floor: float in [12.8,9.6]:
		if not await _walk_all([Vector3(3.975,floor+3.2,-3.4),Vector3(3.975,floor+1.6,1.3),
				Vector3(1.925,floor+1.6,1.3),Vector3(1.925,floor,-3.4)]):return
	hall.reverse()
	if not await _walk_all(hall.slice(1,6)):return
	if not _tea_check("walked back through the real 4B entrance", world.player_unit() == "4B"):return
	if not await _command("home"):return
	if not _tea_check("HOME retains the first clue without replaying the prologue", not loop.in_visit()
			and loop.carried() == ["order_slip"] and RealityState.data.prologue.phase == "prologue_complete"):return
	await _clear_reading()
	if not await _case_wall():return
	RealityState.flush_background_saves()
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	var saved_item: Dictionary = saved.get("temporal",{}).get("items",{}).get("order_slip",{}) if saved is Dictionary else {}
	_tea_check("the first pin, date and place are kept in the actual save", saved_item.get("pinned",false)
			and saved_item.get("dated",false) and saved_item.get("placed",false)
			and "friday" in loop.unlocked() and "stairs" in loop.unlocked())
