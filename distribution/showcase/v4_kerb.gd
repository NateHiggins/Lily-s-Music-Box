extends "v4_walk.gd"
## One way from Eastern Plaza to the arcade apron, then back over the same kerb.
## Restage only after a failed approach so each direction has independent evidence.
const ROAD = Vector2(14., 8.)
const APRON = Vector2(14., 15.605)
var samples = []


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 785.):
		verify(false, "city ready")
		_save_checks()
		quit(3)
		return
	await press(KEY_1)
	verify(demo.table.mode == 1 and not demo.table.net and not demo.bill.menu, "solo city")
	demo._finish_roof(false)
	await create_timer(8.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	demo.street_scene.house.next_practice = 99999.
	var w = demo.street_scene.house.exterior
	await start_at(w, Vector2(29., -13.995), Vector2(26., -14.), "foot")
	for mark in [Vector2(26., -14.), Vector2(26., -3.), Vector2(26., 8.), ROAD]:
		if not await leg(w, mark):
			await shot("approachBlocked")
			await start_at(w, ROAD, APRON, "roadReset")
			break
	aim(w, Vector3(14., 1.55, 19.))
	await shot("road")
	if not await leg(w, APRON):
		await shot("outBlocked")
		await start_at(w, APRON, ROAD, "apronReset")
	else:
		await shot("apron")
	aim(w, Vector3(14., 1.55, 6.))
	await shot("reverse")
	await leg(w, ROAD)
	await shot("returned")
	var north = Vector2(22., 12.)
	var south = Vector2(22., 16.)
	await start_at(w, north, south, "eastNorth")
	check_guide(w, north, south)
	if not await leg(w, south):
		await shot("eastBlocked")
		await start_at(w, south, north, "eastReset")
	else:
		await shot("eastSouth")
	check_guide(w, south, north)
	await leg(w, north)
	await shot("eastReturned")
	_save_checks()
	quit(failures)


func check_guide(w, from, to):
	var guide = w.calls.guide
	guide.begin(Vector3(to.x, 0., to.y))
	while guide.cursor < guide.tail:
		guide.expand()
	var at = guide.nearest(Vector3(from.x, 0., from.y), false)
	var steps = guide.distance[at] if at >= 0 else -1
	for z in [12, 14, 16]:
		var hit = w.blocks.ground(Vector3(22, 0, z))
		print(
			"KERB guide z ",
			z,
			" mask ",
			guide.links[(128 + z / 2) * 256 + 139],
			" floor ",
			hit.get("position", null)
		)
	print("KERB route ", from, " to ", to, " steps ", steps)
	verify(steps == 2, "street guide uses four-metre crossing from " + str(from))


func start_at(w, mark, facing, label):
	await place(w, Vector3(mark.x, .13, mark.y), Vector3(facing.x, 1.55, facing.y))
	verify(sample(w, mark), "staged " + label)
	await shot(label)


func leg(w, mark):
	await walk_to(w, mark)
	var reached = sample(w, mark)
	verify(reached, "grounded on street at " + str(mark))
	return reached


func sample(w, mark):
	var body = demo.player
	var pos = w.to_local(body.global_position)
	var contacts = []
	for i in body.get_slide_collision_count():
		var hit = body.get_slide_collision(i)
		var other = hit.get_collider()
		contacts.append([str(other.get_path() if other is Node else other), str(hit.get_normal())])
	var row = {
		"goal": [mark.x, mark.y],
		"ward": [pos.x, pos.y, pos.z],
		"floor": body.is_on_floor(),
		"district": demo.district(),
		"contacts": contacts
	}
	samples.append(row)
	print("KERB W end ", pos, " floor height ", pos.y, " ", row)
	return (
		body.is_on_floor()
		and absf(pos.y) < .5
		and demo.district() == "street"
		and Vector2(pos.x, pos.z).distance_to(mark) < .5
	)


func _save_checks():
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var report = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_kerb",
		"scope":
		"Solo station approach and two-way arcade kerb walk with route guidance checked separately",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"samples": samples,
		"status": "PASS" if not failures else "FAIL"
	}
	f.store_string(JSON.stringify(report, "  "))
	f.close()
