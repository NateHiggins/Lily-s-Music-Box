extends "v4_walk.gd"
## One staged arrival. Every subsequent metre uses the live first-person controller.
var ward
var desk
var samples = []
var guide
# Relative turns as the visitor approaches each corner, independently
# of the route's internal indices. Both platform levels share the same x/z.
const TURNS = {
	"stairs": "right",
	"turnOne": "right",
	"bridge": "ahead",
	"plaza": "right",
	"turnTwo": "right",
	"gallery": "right",
	"below": "right",
	"turnThree": "right",
	"station": "left",
	"avenue": "right",
	"road": "left",
	"arcade": "ahead",
	"cross": "right",
	"west": "ahead",
	"dispatch": "right",
	"backLane": "right",
	"southTurn": "left",
	"market": "right",
	"counter": "right",
	"returnMarket": "left",
	"returnNorth": "right",
	"returnEast": "left"
}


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
	guide = desk.walk
	var rail = ward.railway
	await place(rail, Vector3(79., 16.78, 5.9), Vector3(61., 18., 6.))
	if not await step_to(rail, [79, 5.9, "platform", 16.68]):
		return
	verify(
		not guide.stop and not guide.visible and "Songpost" in guide.caption(desk, false),
		"the platform offers a walk without starting one"
	)
	var eye = root.get_camera_3d()
	var gaze = demo.player.camera.global_basis
	await press(KEY_P)
	verify(
		(
			guide.stop == 1
			and guide.visible
			and "Loading Yard" in guide.caption(desk, false)
			and "ahead" in guide.direction()
		),
		"P lights the path along the platform"
	)
	verify(
		root.get_camera_3d() == eye and demo.player.camera.global_basis.z.dot(gaze.z) > .99,
		"the guide leaves the player's view alone"
	)
	await shot("litPlatform")
	if failures:
		return
	for mark in [
		[61, 6, "stairs", 16.68],
		[61, 3.225],
		[67.2, 3.225, "turnOne", 14.03],
		[67.2, 4.775],
		[61, 4.775, "bridgeHead", 11.38],
		[61, 6],
		[46, 6, "bridge"],
		[30.8, 6, "plaza", 11.38],
		[30.8, 3.225],
		[36.97, 3.225, "turnTwo", 8.79],
		[36.97, 4.775],
		[30.8, 4.775, "gallery", 6.2],
		[30.8, -5.75, "below", 6.2],
		[37.8, -5.75, "turnThree", 3.1],
		[37.8, -4.2],
		[30, -4.2, "foot", 0.]
	]:
		if not await step_to(rail, mark):
			return
	for mark in [
		[26, -14, "station"],
		[26, -3],
		[26, 8, "avenue"],
		[14, 8, "road"],
		[14, 15.605, "vantry"],
		[14, 31.205, "arcade"],
		[14, 49.355, "cross"],
		[4, 49.355, "west"],
		[-2, 49.355, "outside"],
		[-2, 50],
		[-36, 50, "dispatch"],
		[-36, 43],
		[-35.18, 43, "yard"],
		[-36, 43],
		[-36, 50],
		[-40, 50, "detour"],
		[-36, 50, "rejoin"],
		[-36, 58, "backLane"],
		[-150, 58, "southTurn"],
		[-150, 178, "market"],
		[-161, 178, "counter"],
		[-161, 177.18, "hall"]
	]:
		var label = mark[2] if mark.size() > 2 else ""
		var area = "arcade" if label in ["arcade", "cross", "west"] else "street"
		if not await step_to(ward, mark, area):
			return
		if label == "arcade":
			await press(KEY_P)
			verify(
				guide.stop == 1 and demo.district() == "arcade",
				"an arcade visit retains its controls"
			)
		if label == "cross":
			# Looking down the west arch after checking the turn should
			# bring the arrows and the destination back into the frame.
			aim(ward, Vector3(-2, 1.42, 49.355))
			await create_timer(.32).timeout
			var camera = root.get_camera_3d()
			var seen = false
			for marker in guide.markers:
				if (
					marker.is_visible_in_tree()
					and camera.is_position_in_frustum(marker.global_position)
				):
					seen = true
					break
			verify(seen and "ahead" in guide.direction(), "westward floor arrows in view")
			await shot("crossWest")
		if label in ["yard", "hall"]:
			var n = 1 if label == "yard" else 2
			aim(desk.booths[n - 1], Vector3(0, 1.42, .58))
			await create_timer(.34).timeout
			verify(
				await until(func(): return desk.active == n and desk.available(), 4.),
				label + " live"
			)
			verify(
				(
					guide.stop == n
					and not guide.visible
					and desk.hint
					and not guide.caption(desk, false)
				),
				label + " yields to the keys"
			)
			await shot(label + "Close")
			if n == 1:
				await shoulder()
				verify(
					(
						guide.stop == 2
						and guide.ready_path
						and guide.ahead.x < -35.9
						and guide.offer().begins_with("LB")
					),
					"LB switches from yard to market"
				)
			if failures:
				return

	await press(KEY_P)
	verify(
		not guide.stop and not guide.visible and not guide.caption(desk, false), "P ends the walk"
	)
	await shoulder()
	verify(
		guide.stop == 1 and guide.ready_path and guide.ahead.z > 177.9,
		"new walk at the market points back out"
	)
	for mark in [
		[-161, 178],
		[-150, 178, "returnMarket"],
		[-150, 58, "returnNorth"],
		[-36, 58, "returnEast"],
		[-36, 43],
		[-35.18, 43, "returnYard"]
	]:
		if not await step_to(ward, mark):
			return
	verify(desk.active == 1 and guide.stop == 1 and not guide.visible, "returned to the live yard")
	await shoulder()
	await shoulder()
	verify(not guide.stop and not guide.visible and not guide.route, "LB cycles to off")


func shoulder():
	for held in [true, false]:
		var event = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_LEFT_SHOULDER
		event.pressed = held
		Input.parse_input_event(event)
		await process_frame
	await create_timer(.24).timeout


func step_to(frame, mark, area = "street"):
	var goal = Vector2(mark[0], mark[1])
	var label = mark[2] if mark.size() > 2 else ""
	var body = demo.player
	var start = frame.to_local(body.global_position)
	var course = frame.global_basis * Vector3(goal.x - start.x, 0., goal.y - start.z)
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
				contacts.append(
					[str(other.get_path() if other is Node else other), str(hit.get_normal())]
				)
			break
		var heading = frame.global_basis * Vector3(diff.x, 0., diff.y)
		body.global_rotation.y = atan2(-heading.x, -heading.z)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	# A correction in the last few centimetres can face us into a side
	# shop. Read the sign looking along the segment just walked.
	if course.length_squared() > .04:
		body.global_rotation.y = atan2(-course.x, -course.z)
	await create_timer(.25).timeout
	if label == "detour":
		verify(
			await until(func(): return guide.detour and guide.ready_path, 5.),
			"street survey finds a walk outside the marked lane"
		)
		verify(
			guide.target >= 0 and guide.route.size() > 1 and guide.visible,
			"lit street route after leaving the yard"
		)
	elif label == "rejoin":
		verify(
			guide.stop == 2 and not guide.detour and guide.ready_path and guide.ahead.z > 57.9,
			"rejoined the signed lane for Night Market"
		)
	var pos = frame.to_local(body.global_position)
	var wp = ward.to_local(body.global_position)
	var row = {
		"name": label,
		"target": mark,
		"ward": [wp.x, wp.y, wp.z],
		"floor": body.is_on_floor(),
		"district": demo.district(),
		"contacts": contacts,
		"stop": guide.stop,
		"turn": guide.direction() if guide.ready_path else "",
		"caption": guide.caption(desk, false),
		"ahead": str(guide.ahead),
		"lit": guide.visible
	}
	samples.append(row)
	print("MARKET WALK ", row)
	verify(
		(
			goal.distance_to(Vector2(pos.x, pos.z)) < .5
			and body.is_on_floor()
			and demo.district() == area
			and (mark.size() < 4 or absf(pos.y - mark[3]) < .32)
		),
		"grounded in " + area + " at " + str(mark)
	)
	if label in TURNS:
		verify(
			guide.ready_path and not guide.detour and TURNS[label] in row.turn,
			"guided " + TURNS[label] + " at " + label
		)
	if label in ["arcade", "cross"]:
		verify(
			"Loading Yard" in row.caption and row.lit,
			"directions above idle arcade listings at " + label
		)
	if label or failures:
		await shot("blocked" if failures else label)
	return failures == 0


func _save_checks():
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var report = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_market_route",
		"scope":
		"Solo guided walk from Eastern Plaza through Vantry to both Songpost counters and back to the yard",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"samples": samples,
		"status": "PASS" if not failures else "FAIL"
	}
	f.store_string(JSON.stringify(report, "  "))
	f.close()
