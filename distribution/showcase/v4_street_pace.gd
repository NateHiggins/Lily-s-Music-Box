extends "v4_walk.gd"
## Repeat the two slowest survey captures with separate approach, stationary
## and walking intervals. No image readback or per-frame logging in samples.
var profiles = []
const MARKS = [["tram", 80., -22., 80., -4.], ["loading", -37., 44., -17., 44.]]


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 220.):
		quit(3)
		return
	await press(KEY_1)
	demo._finish_roof(false)
	await create_timer(8.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	demo.street_scene.house.next_practice = 99999.
	var w = demo.street_scene.house.exterior
	print("SURVEY_VIEW ", root.size, " MSAA ", root.msaa_3d, " vsync ", DisplayServer.window_get_vsync_mode(), " cap ", Engine.max_fps, " minute ", demo.preview_clock.position_minutes, " source ", demo.manager.source)
	for lap in 2:
		for part in MARKS:
			var ground = w.blocks.ground(Vector3(part[1], 0, part[2]))
			var label = part[0] + ("_first" if lap == 0 else "_repeat")
			verify(not ground.is_empty(), label + " ground")
			if not ground:
				continue
			var target = Vector3(part[3], ground.position.y + 1.84, part[4])
			stage(w, ground.position + Vector3.UP * .058, target)
			await sample(w, label + "_arrive", 3.)
			verify(await until(func(): return w.queue.is_empty() and w.todo == 0, 9.), label + " scenery ready")
			aim(w, target)
			await create_timer(.5).timeout
			await sample(w, label + "_rest", 4.)
			var start = w.to_local(demo.player.global_position)
			verify(ground.position.distance_to(start) < .7, label + " stayed at mark")
			Input.action_press("move_forward")
			await sample(w, label + "_walk", 2.)
			Input.action_release("move_forward")
			var end = w.to_local(demo.player.global_position)
			print("LEG ", label, " ", start, " to ", end, " minute ", demo.preview_clock.position_minutes)
			verify(start.distance_to(end) > 1.5 and demo.district() == "street", label + " walked along street")
			await create_timer(.45).timeout
			await shot(label)
	for profile in profiles:
		print("PACE ", profile.label, " ", profile.n, " p95 ", profile.p95)
	var f = FileAccess.open(folder + "/frames.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(profiles, "  "))
	f.close()
	_save_checks()
	quit(failures)


func sample(w, label, duration):
	var samples = []
	var busy = 0
	var over = 0
	var first = Time.get_ticks_usec()
	var then = first
	while then - first < duration * 1000000.:
		if w.todo > 0 or not w.queue.is_empty():
			busy += 1
		await process_frame
		var stamp = Time.get_ticks_usec()
		var ms = (stamp - then) / 1000.
		if ms > 1000. / 30.:
			over += 1
		samples.append(ms)
		then = stamp
	var n = samples.size()
	var ordered = samples.duplicate()
	ordered.sort()
	profiles.append({"label": label, "ms": (then-first)/1000., "n": n, "frames_over_33ms": over, "queue_active": busy, "p50": ordered[ceili(n*.50)-1], "p95": ordered[ceili(n*.95)-1], "p99": ordered[ceili(n*.99)-1], "max": ordered[-1], "intervals": samples})


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_street_pace",
				"scope": "Solo timed returns to the tram and loading area",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()
