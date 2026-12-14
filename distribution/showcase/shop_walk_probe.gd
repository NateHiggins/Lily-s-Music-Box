extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0


# Isolated QA player. Stage front, side and counter views, but walk across
# every threshold both ways using movement input. Alternate keyboard and pad.
func _initialize() -> void:
	if folder.is_empty():
		quit(2)
		return
	run.call_deferred()


func verify(ok: bool, label: String) -> void:
	checks.append({"claim": label, "passed": ok})
	print("SHOWCASE CHECK ", label, " ", ok)
	if not ok:
		failures += 1


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.get_width() > 1920:
		frame.resize(1920, 1080)
	frame.save_jpg(folder + "/" + label + ".jpg", .9)


func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await process_frame


func run() -> void:
	if not current_scene:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
	demo = current_scene
	if demo.get_script() == null:
		quit(3)
		return
	if not await until(func() -> bool: return demo.get("ready_for_input") == true, 300):
		quit(3)
		return
	demo._finish_roof(true)
	await create_timer(1.).timeout
	var hall = demo.bar_scene.post.encore
	var passage = demo.world.passage_region
	var shops = hall.shops
	var p = demo.player
	verify(shops.doors.size() == 11 and shops.castings.size() == 11, "eleven shop acts present")
	verify(shops.get_node("NightWindows").get_child_count() >= 5, "baked shop windows")
	stage(hall, Vector3(14, .07, 39.44), Vector3(14, 2.1, 51.))
	await create_timer(.45).timeout
	await shot("row")
	stage(hall, Vector3(13, .07, 55.2), Vector3(12.99, 1.7, 62.))
	await create_timer(.3).timeout
	await shot("cross")
	for cart in passage.finish.pushcarts:
		print("PARKED ", cart.cart_id, " ", cart.position)
	await move("move_forward", 1.62)
	print("BYPASS ", hall.to_local(p.global_position))
	verify(
		demo.bar_scene.post.encore == hall and hall.to_local(p.global_position).z > 57.8,
		"bypass to rear cross aisle"
	)
	if demo.bar_scene.post.encore == null:
		quit(4)
		return
	for i in shops.doors.size():
		var door = shops.doors[i]
		var name_tag = shops.TRADES[i][0]
		var mat = hall.global_transform.affine_inverse() * door.global_transform
		var center = mat * Vector3.RIGHT
		var out = mat.basis.z
		var focus = shops.marks[i].origin + Vector3.UP * .26
		print("MOUNT ", name_tag, " ", focus, " door ", center)
		verify(focus.y > .74 and focus.y < 2.15 and shops.room(focus) == i, "fitted " + name_tag)
		stage(
			hall,
			center + out * (1.32 if i >= 8 else 3.17) + Vector3.UP * .068,
			center - out * 3. + Vector3.UP * 1.44
		)
		await create_timer(.48).timeout
		await shot("front" + str(i))
		var coordinate = [40.6, 46.6, 51.3, 54.92, 40.3, 46.11, 50.86, 55.72, 3.77, 15.4, 24.52][i]
		var display = center - out * .44 + Vector3.UP * 1.09
		if i >= 8:
			display.x = coordinate
		else:
			display.z = coordinate
		aim(hall, display)
		await create_timer(.14).timeout
		await shot("display" + str(i))
		var view = display + out * (1.73 if i >= 8 else 1.18)
		view.y = .047
		stage(hall, view, display)
		await create_timer(.19).timeout
		await shot("window" + str(i))
		stage(
			hall,
			center + out * (1.32 if i >= 8 else 3.17) + Vector3.UP * .068,
			center - out * 3. + Vector3.UP * 1.44
		)
		await create_timer(.19).timeout
		await advance(hall, center - out * 1.15, 2.45)
		var at = hall.to_local(p.global_position)
		print("REACHED ", name_tag, " ", at, " door ", door.leaf_state, " moving ", door.get("_moving"))
		verify(shops.room(at) == i and (at - center).dot(out) < -.61, "enter " + name_tag)
		if shops.room(at) != i:
			await shot("blocked" + str(i))
			stage(hall, center - out * 1.26 + Vector3.UP * .074, focus)
			await create_timer(.36).timeout
		aim(hall, focus)
		await create_timer(.24).timeout
		await shot("room" + str(i))
		var span = Vector3.RIGHT if i >= 8 else Vector3.BACK
		for sign in [-1, 1]:
			aim(hall, center - out * 3.48 + span * sign * 2.85 + Vector3.UP * 1.92)
			await create_timer(.09).timeout
			await shot(("near" if sign < 0 else "far") + str(i))
		aim(hall, focus)
		if at.distance_to(focus) > 2.:
			var dest = focus + (at - focus).normalized() * 1.46
			await advance(hall, dest, 1.94)
		aim(hall, focus)
		await create_timer(.32).timeout
		print("COUNTER ", i, " ", hall.to_local(p.global_position), " ", hall.post.hint.text)
		await shot("portrait" + str(i))
		verify(shops.focus == i and hall.target == -1, "focus " + name_tag)
		shops.ready_again = 0.
		if i % 2:
			await key(KEY_E)
		else:
			var tap = InputEventJoypadButton.new()
			tap.button_index = JOY_BUTTON_A
			tap.pressed = true
			Input.parse_input_event(tap)
			await process_frame
			tap = tap.duplicate()
			tap.pressed = false
			Input.parse_input_event(tap)
		await until(func(): return shops.elapsed > .235 and shops.reading == i, .46)
		await shot("press" + str(i))
		var gloves = demo.gloves
		var arm = gloves.arms[1]
		var rig = arm.skeleton
		var tip = rig.global_transform * rig.get_bone_global_pose(arm._fingers[1]) * Vector3(0, .041, 0)
		if shops.reading == i:
			var tap = (
				gloves.camera.unproject_position(tip) / gloves.camera.get_viewport().get_visible_rect().size
			)
			var target = (
				p.camera.unproject_position(shops.button()) / p.camera.get_viewport().get_visible_rect().size
			)
			print(
				"TOUCH ",
				i,
				" ",
				tap,
				" vs ",
				target,
				" distance ",
				tap.distance_to(target),
				" time ",
				shops.elapsed
			)
			verify(tap.distance_to(target) < .034, "finger " + name_tag)
		await create_timer(.22).timeout
		await shot("action" + str(i))
		verify(shops.reading == i and shops.clips.has(i), "interaction " + name_tag)
		await create_timer(.5).timeout
		verify(shops.fallen > .55 and hall.gesture() == "buckled", "startle " + name_tag)
		await create_timer(1.19).timeout
		await shot("receipt" + str(i))
		verify(
			shops.fallen == 0. and not shops.kneel and shops.notes.has(i) and "Ledger" in shops.hint,
			"recovered " + name_tag
		)
		await advance(hall, center - out * .79, 2.1)
		await advance(hall, center + out * 1.02, 2.1)
		at = hall.to_local(p.global_position)
		print("EXIT ", i, " ", at)
		verify(shops.room(at) == -1 and (at - center).dot(out) > .4, "exit " + name_tag)
		if shops.room(at) != -1:
			await shot("stuck" + str(i))
	verify(shops.notes.size() == 11, "all mystery slips")
	verify(shops.pending, "return waits for witness")
	stage(hall, Vector3(13.34, .05, 44.03), Vector3(11.12, .04, 42.76))
	await create_timer(.6).timeout
	await shot("firstsole")
	verify(not shops.pending and shops.trail_age >= 0., "witnessed return")
	await create_timer(7.).timeout
	verify(
		shops.twelfth and shops.prints.size() > 10 and shops.prints.all(func(f): return f.visible),
		"missing sole answers"
	)
	stage(hall, Vector3(13.34, .05, 49.03), Vector3(13.29, .0, 46.77))
	await create_timer(.32).timeout
	await shot("footprints")
	for slot in hall.MARKS.size():
		var mark = hall.MARKS[slot]
		stage(hall, Vector3(14, .06, mark.z), mark + Vector3.UP * 1.31)
		await create_timer(.2).timeout
		verify(hall.target == slot, "cabinet " + str(slot))
	stage(hall, Vector3(15.02, .06, 56.18), Vector3(15.02, 1.55, 59.1))
	await create_timer(.25).timeout
	await shot("runner")
	await move("move_forward", 1.32)
	verify(demo.bar_scene.post.encore == null, "walk to bar")
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify({"status": "PASS" if failures == 0 else "FAIL", "checks": checks}, "  ")
	)
	receipt.close()
	print("SHOPS FINISHED ", failures)
	quit(1 if failures else 0)


func advance(hall, dest, seconds):
	var start = hall.to_local(demo.player.global_position)
	var start2 = Vector2(start.x, start.z)
	var end2 = Vector2(dest.x, dest.z)
	if start2.distance_to(end2) < .16:
		return
	aim(hall, Vector3(dest.x, 1.52, dest.z))
	Input.action_press("move_forward")
	var until_ms = Time.get_ticks_msec() + seconds * 1000.
	while Time.get_ticks_msec() < until_ms:
		await physics_frame
		var at = hall.to_local(demo.player.global_position)
		var here = Vector2(at.x, at.z)
		if here.distance_to(end2) < .13 or (end2 - here).dot(end2 - start2) < 0.:
			break
	Input.action_release("move_forward")
	await create_timer(.2).timeout


func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())


func stage(parent, at, target):
	demo.player.global_position = parent.to_global(at)
	demo.player.velocity = Vector3.ZERO
	demo.player.reset_physics_interpolation()
	aim(parent, target)


func aim(parent, target):
	var body = demo.player
	var dir = parent.to_global(target) - body.camera.global_position
	body.global_rotation.y = atan2(-dir.x, -dir.z)
	body.camera.rotation = Vector3(atan2(dir.y, Vector2(dir.x, dir.z).length()), 0, 0)


func move(action, seconds):
	Input.action_press(action)
	await create_timer(seconds).timeout
	Input.action_release(action)
	await physics_frame
