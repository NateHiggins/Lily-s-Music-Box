extends "v4_walk.gd"
## Reuse the east pavement from ward_keys. Stage only the starting phase
## of the passer. First wait on the path, then walk toward the same visitor.
const ROUTE = 117


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 785.):
		quit(3)
		return
	await press(KEY_1)
	demo._finish_roof(false)
	await create_timer(8.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var h = demo.street_scene.house
	h.next_practice = 99999.
	var w = h.exterior
	var b = w.blocks
	await pavement(w, b)
	var ids = b.get("centre_routes")
	print("CENTRAL LANES ", ids)
	verify(ids != null and ids.size() >= 1, "new 41st Avenue pavement walk")
	if ids != null:
		for id in ids:
			await inspect_lane(w, b, id)
	_save_checks()
	quit(failures)


func inspect_lane(w, b, id):
	var path = b.routes[id]
	var at = path[0]
	var edge = path[1] * path[2]
	print("LANE ", id, " ", at - edge, " to ", at + edge)
	var hit = b.ground(at - edge)
	verify(not hit.is_empty(), "ground at start " + str(id))
	if not hit:
		return
	await place(w, hit.position + Vector3.UP * .06, at + Vector3.UP * 1.38)
	await until(func(): return w.queue.is_empty() and w.todo == 0, 5.)
	var here = await until(func(): return b.walkers.has(id), 1.6)
	verify(here and b.walkers[id].node.is_visible_in_tree(), "visible on route " + str(id))
	verify(b.walkers.size() <= 10, "local budget " + str(id))
	await shot("avenue" + str(id))
	await walk_to(w, Vector2(at.x + edge.x, at.z + edge.z))
	verify(demo.district() == "street", "outside both entrances " + str(id))


func pavement(w, b):
	var path = b.routes[ROUTE]
	var start = b.ground(path[0] - path[1] * 3.)
	verify(not start.is_empty(), "east pavement")
	if not start:
		return
	var eye = start.position + Vector3.UP * 1.41
	await place(w, start.position + Vector3.UP * .08, eye + Vector3.RIGHT * 4.)
	await until(func(): return w.queue.is_empty() and w.todo == 0, 5.)
	var here = await until(func(): return b.walkers.has(ROUTE), 2.)
	verify(here, "oncoming neighbour")
	if not here:
		return
	var walker = b.walkers[ROUTE]
	for moving in [false, true]:
		walker.time = 27.
		walker.speed = 0.
		walker.reply = 0.
		walker.node.position = b.ground(path[0]).position
		var mark = walker.node.position + Vector3.UP * walker.node.scale.y * .97
		aim(w, mark)
		await create_timer(.45).timeout
		var tag = "walking" if moving else "waiting"
		if moving:
			Input.action_press("move_forward")
		else:
			verify(b.neighbour == ROUTE and walker.speed < .05, "wait while asked for directions")
			await shot("greeting")
			aim(w, eye + Vector3.RIGHT * 4.)
		var minimum = INF
		var shift = 0.
		var visible = true
		var end = Time.get_ticks_msec() + 8500
		var progress = -3.
		var recorded = false
		while Time.get_ticks_msec() < end:
			await physics_frame
			var visitor = w.to_local(demo.player.global_position)
			var gap = visitor - walker.node.position
			minimum = minf(minimum, gap.length())
			progress = gap.dot(path[1])
			shift = maxf(shift, absf(walker.slide))
			visible = visible and walker.node.is_visible_in_tree()
			if not moving and not recorded and absf(progress) < .15:
				recorded = true
				await shot("alongside")
			if progress > 2.92:
				break
		Input.action_release("move_forward")
		print("PASS ", tag, " nearest ", minimum, " shift ", shift, " end ", progress)
		verify(progress > 2.92, "cross paths while " + tag)
		verify(visible and minimum > .58 and minimum < 1.15, "visible with clearance " + tag)
		verify(shift > .7, "step aside " + tag)
		await create_timer(.66).timeout
		verify(absf(walker.slide) < .01, "return to pavement " + tag)
		if not moving:
			var visitor = w.to_local(demo.player.global_position)
			verify(visitor.distance_to(start.position) < .18, "player stood still")
			aim(w, walker.node.position + Vector3.UP * .94)
		await shot(tag)


func _save_checks():
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	f.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_passers",
				"scope": "V4 solo staged passerby, idle visitor and walking encounters",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	f.close()
