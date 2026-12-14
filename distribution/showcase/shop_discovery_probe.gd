extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0


# Stage diagonal aim, all window views, interrupted ledgers and a last visit
# to the shoe shop. Walk both branches of the return junction with input.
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

	var shops = hall.shops
	var p = demo.player
	for i in hall.MARKS.size():
		var mark = hall.MARKS[i]
		for offset in [-.8, 0., .8]:
			stage(hall, Vector3(14, .055, mark.z + offset), mark + Vector3.UP * 1.31)
			await create_timer(.14).timeout
			verify(hall.target == i, "aim " + str(i) + " " + str(offset))
	for spot in [Vector3(14.93, .05, 48.45), Vector3(13.1, .05, 42.95)]:
		var i = 7 if spot.x > 14 else 8
		if hall.MARKS[i].x < 14. and spot.x > 14. or hall.MARKS[i].x > 14. and spot.x < 14.:
			i = 15 - i
		stage(hall, spot, hall.MARKS[i] + Vector3.UP * 1.31)
		await create_timer(.3).timeout
		await shot("angle" + str(i))
		verify(hall.target == i, "diagonal " + str(i))
	stage(hall, Vector3(14, .05, 39.45), Vector3(14, 1.5, 48.))
	await create_timer(.37).timeout
	verify(hall.house_bill.visible and hall.bill_time < 2., "bill starts when seen")
	await shot("bill")
	for i in shops.windows.displays.size():
		var window = shops.windows.displays[i]
		var out = Vector3.RIGHT if i < 4 else (Vector3.LEFT if i < 8 else Vector3.FORWARD)
		var position = window + out * (1.7 if i >= 8 else 1.18)
		position.y = .05
		stage(hall, position, window)
		await create_timer(.26).timeout
		verify(shops.WINDOW_LINES[i] in hall.post.hint.text, "unique window " + str(i))
		await shot("pane" + str(i))
	var home = p.camera.position.y
	for i in [10, 9, 8, 7, 6, 5, 4, 3, 2, 0, 1]:
		var focus = shops.marks[i].origin + Vector3.UP * .26
		var center = hall.to_local(shops.doors[i].to_global(Vector3.RIGHT))
		var seat = focus + (center - focus).normalized() * 1.33
		seat.y = .055
		stage(hall, seat, focus)
		await create_timer(.32).timeout
		verify(shops.focus == i, "target ledger " + str(i))
		if i == 1:
			for delay in [.25, .8]:
				shops.ready_again = 0.
				await key(KEY_E)
				await create_timer(delay).timeout
				await shot("retreat" + str(delay))
				stage(hall, Vector3(14, .05, 49.), center)
				await create_timer(.21).timeout
				verify(
					(
						not shops.kneel
						and not shops.twelfth
						and shops.notes.size() == 10
						and absf(p.camera.position.y - home) < .005
						and absf(p.camera.rotation.z) < .005
					),
					"no early award or tilt " + str(delay)
				)
				stage(hall, seat, focus)
				await create_timer(.22).timeout
		await key(KEY_E)
		await until(func(): return shops.notes.has(i), 2.2)
		verify(shops.notes.has(i) and "Ledger" in shops.hint, "visible receipt " + str(i))
		if i == 1:
			await shot("last")
	stage(hall, Vector3(14, .05, 54.), Vector3(14, 1., 57.))
	await create_timer(10.).timeout
	verify(shops.pending and shops.trail_age < 0. and not shops.kneel, "delayed finale")
	await shot("wait")
	stage(hall, Vector3(13.34, .05, 44.03), Vector3(11.12, .04, 42.76))
	await create_timer(.56).timeout
	await shot("firstsole")
	await create_timer(2.).timeout
	await shot("answer")
	verify(
		not shops.pending and shops.trail_age > 0. and shops.prints.any(func(f): return f.visible),
		"witnessed answer"
	)
	var target = shops.marks[0].origin + Vector3.UP * .26
	var loc = (
		target
		+ (hall.to_local(shops.doors[0].to_global(Vector3.RIGHT)) - target).normalized() * 1.33
	)
	loc.y = .05
	stage(hall, loc, target)
	await create_timer(.3).timeout
	shops.ready_again = 0.
	await key(KEY_E)
	await create_timer(.5).timeout
	verify(
		shops.pending and shops.notes.size() == 11 and not shops.kneel and "Ledger" in shops.hint,
		"quiet reread and replay"
	)
	await shot("reread")
	for i in shops.windows.displays.size():
		var window = shops.windows.displays[i]
		var out = Vector3.RIGHT if i < 4 else (Vector3.LEFT if i < 8 else Vector3.FORWARD)
		var position = window + out * (1.7 if i >= 8 else 1.18)
		position.y = .05
		stage(hall, position, window)
		await create_timer(.22).timeout
		verify(shops.TRADES[i][5] in hall.post.hint.text, "recalled clue " + str(i))
		if i == 3:
			await shot("recall")
	stage(hall, Vector3(14, .05, 54.1), Vector3(14, 1.6, 61.9))
	await create_timer(.3).timeout
	await shot("junction")
	verify(not hall.house_bill.visible, "rear sightline clear")
	for i in shops.doors.size():
		var center = hall.to_local(shops.doors[i].to_global(Vector3.RIGHT))
		var side = hall.global_basis.inverse() * shops.doors[i].global_basis.z
		stage(
			hall,
			center + side * (3.17 if i < 8 else 1.29) + Vector3.UP * .05,
			center - side * 2. + Vector3.UP * 1.44
		)
		await create_timer(.22).timeout
		print("SIGN ", i, " ", hall.post.hint.text)
		verify(shops.TRADES[i][1] in hall.post.hint.text, "identify doorway " + str(i))
		await shot("shop" + str(i))
	stage(hall, Vector3(14, .05, 54.22), Vector3(14, 1.46, 61.9))
	await create_timer(.28).timeout
	await shot("runner")
	await move("move_forward", 1.66)
	verify(
		demo.bar_scene.post.encore == hall and hall.to_local(p.global_position).z > 58.,
		"unmarked central walk reaches cross aisle"
	)
	if demo.bar_scene.post.encore == hall:
		stage(hall, Vector3(15.02, .05, 56.18), Vector3(15.02, 1.47, 59.9))
		await create_timer(.25).timeout
		await move("move_forward", .57)
		verify(demo.bar_scene.post.encore == null, "marked return to bar")
	var report = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	report.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v2",
				"production_runtime": true,
				"suite": "ShopDiscovery",
				"scope": "Staged approaches and input in the packaged arcade",
				"source": {"row": FileAccess.get_sha256("res://showcase/shop_row.gd")},
				"status": "FAIL" if failures else "PASS",
				"checks": checks
			},
			"  "
		)
	)
	report.close()
	quit(1 if failures else 0)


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
