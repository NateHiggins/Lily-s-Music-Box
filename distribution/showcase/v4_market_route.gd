extends "v4_walk.gd"
## One staged arrival. Every subsequent metre uses the live first-person controller.
var ward
var desk
var samples = []


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.get("ready_for_input") == true, 785.), "city ready")
	if not failures:
		await press(KEY_1)
		verify(demo.table.mode == 1 and not demo.table.net and not demo.bill.menu, "solo city")
	if not failures:
		demo._finish_roof(false)
		await create_timer(8.).timeout
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		demo.street_scene.house.next_practice = 99999.
		ward = demo.street_scene.house.exterior
		desk = demo.street_scene.songpost
		verify(desk and desk.booths.size() == 2 and ward.railway.cab, "station and both counters")
	if not failures:
		await journey()
	Input.action_release("move_forward")
	_save_checks()
	quit(1 if failures else 0)


func journey():
	var rail = ward.railway
	await place(rail, Vector3(79., 16.78, 5.9), Vector3(61.,18.,6.))
	if not await step_to(rail, [79,5.9,"platform",16.68]):
		return
	for mark in [
		[61,6,"stairs",16.68], [61,3.225], [67.2,3.225,"turnOne",14.03], [67.2,4.775],
		[61,4.775,"bridgeHead",11.38], [61,6], [46,6,"bridge"], [30.8,6,"plaza",11.38],
		[30.8,3.225], [36.97,3.225,"turnTwo",8.79], [36.97,4.775], [30.8,4.775,"gallery",6.2],
		[30.8,-5.75,"below",6.2], [37.8,-5.75,"turnThree",3.1], [37.8,-4.2], [30,-4.2,"foot",0.]
	]:
		if not await step_to(rail, mark):
			return
	for mark in [
		[26,-14,"station"], [26,-3], [26,8,"avenue"], [14,8,"road"], [14,15.605,"vantry"],
		[14,31.205,"arcade"], [14,49.355,"cross"], [4,49.355,"west"], [-2,49.355,"outside"],
		[-2,50], [-36,50,"dispatch"], [-36,43], [-35.18,43,"yard"],
		[-36,43], [-36,58,"backLane"], [-150,58,"southTurn"], [-150,178,"market"],
		[-161,178,"counter"], [-161,177.18,"hall"]
	]:
		var label = mark[2] if mark.size() > 2 else ""
		var area = "arcade" if label in ["arcade","cross","west"] else "street"
		if not await step_to(ward, mark, area):
			return
		if label in ["yard","hall"]:
			var n = 1 if label == "yard" else 2
			aim(desk.booths[n-1], Vector3(0,1.42,.58))
			await create_timer(.34).timeout
			verify(await until(func(): return desk.active == n and desk.available(), 4.), label+" live")
			await shot(label+"Close")
			if failures:
				return


func step_to(frame, mark, area = "street"):
	var goal = Vector2(mark[0], mark[1])
	var label = mark[2] if mark.size() > 2 else ""
	var body = demo.player
	var best = INF
	var last = Time.get_ticks_msec()
	var timeout = last + 120000
	var contacts = []
	while Time.get_ticks_msec() < timeout:
		var at = frame.to_local(body.global_position)
		var diff = goal - Vector2(at.x, at.z)
		if diff.length() < .17:
			break
		if diff.length() < best - .08:
			last = Time.get_ticks_msec()
			best = diff.length()
		elif Time.get_ticks_msec() - last > 4300:
			for i in body.get_slide_collision_count():
				var hit = body.get_slide_collision(i)
				var other = hit.get_collider()
				contacts.append([str(other.get_path() if other is Node else other), str(hit.get_normal())])
			break
		var heading = frame.global_basis * Vector3(diff.x, 0., diff.y)
		body.global_rotation.y = atan2(-heading.x,-heading.z)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	await create_timer(.25).timeout
	var pos = frame.to_local(body.global_position)
	var wp = ward.to_local(body.global_position)
	var row = {
		"name": label, "target": mark, "ward": [wp.x, wp.y, wp.z], "floor": body.is_on_floor(),
		"district": demo.district(), "contacts": contacts
	}
	samples.append(row)
	print("MARKET WALK ", row)
	verify(goal.distance_to(Vector2(pos.x,pos.z)) < .5 and body.is_on_floor()
		and demo.district() == area and (mark.size() < 4 or absf(pos.y-mark[3]) < .32),
		"grounded in "+area+" at "+str(mark))
	if label or failures:
		await shot("blocked" if failures else label)
	return failures == 0


func _save_checks():
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var report = {
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_market_route",
		"scope": "Single solo walk from Eastern Plaza via Vantry to both Songpost counters",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks, "samples": samples, "status": "PASS" if not failures else "FAIL"
	}
	f.store_string(JSON.stringify(report, "  "))
	f.close()
