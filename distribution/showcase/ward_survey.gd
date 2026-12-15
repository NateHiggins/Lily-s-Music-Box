extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0


## Scripted V3 ward_survey regression. Use the isolated QA player with
## ORISON_SHOWCASE_QA pointing to a writable evidence directory.
## Walk the exterior collision grid and exercise the twelve trades at the mist.
func _initialize() -> void:
	run.call_deferred()


func verify(ok: bool, label: String) -> void:
	checks.append({"claim": label, "passed": ok})
	print("SHOWCASE CHECK ", label, " ", ok)
	if not ok:
		failures += 1


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	print(
		"PROFILE ",
		label,
		" fps ",
		Engine.get_frames_per_second(),
		" draws ",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	)
	var frame := root.get_texture().get_image()
	if frame.get_width() > 1920:
		frame.resize(1920, roundi(1920.0 * frame.get_height() / frame.get_width()))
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


func mouse_button(btn):
	var event = InputEventMouseButton.new()
	event.button_index = btn
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame


func pad(btn):
	var event = InputEventJoypadButton.new()
	event.button_index = btn
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame


func run() -> void:
	create_timer(2200.).timeout.connect(
		func():
			verify(false, "timeout")
			_save_checks()
			quit(3)
	)
	if not current_scene:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
	demo = current_scene
	if demo.get_script() == null:
		quit(3)
		return
	if not await until(func() -> bool: return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	print("PLAYBILL READY ms ", Time.get_ticks_msec())
	await create_timer(.65).timeout
	verify(demo.player.flashlight.visible and demo.player.flashlight.light_energy > .1, "roof beam")
	demo._finish_roof(false)
	await create_timer(6.5).timeout
	var road = demo.street_scene
	var p = demo.player
	var h = road.house
	var w = h.exterior
	var c = w.calls
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	h.next_practice = 99999.
	for key in [
		"StreetLamps", "CityNearFurniture", "CityFronts", "StreetPavingDetails", "Midground"
	]:
		var n = demo.world.find_child(key, true, false)
		var total = 0
		var live = 0
		if n:
			for draw in n.find_children("*", "GeometryInstance3D", true, false):
				total += 1
				if draw.is_visible_in_tree():
					live += 1
		print("STOCK ", key, " ", live, " / ", total)
		verify(live > 0, key)
	for pos in [
		Vector3(10., 0, 6.),
		Vector3(24., 0, 6.),
		Vector3(19., 0, 8.),
		Vector3(-65., 0, 6.),
		Vector3(-58., 0, 6.),
		Vector3(71., 0, 6.),
		Vector3(120., 0, 26.),
		Vector3(88., 0, 57.)
	]:
		var ground_hit = w.trace(pos + Vector3.UP * 4., pos - Vector3.UP * 8.)
		if ground_hit.is_empty():
			continue
		var key = int(pos.x)
		var look = {
			19: Vector3(17., 8.3, 4.),
			-65: Vector3(-62.7, 2.58, 4.255),
			10: Vector3(17., 5.9, 4.),
			24: Vector3(17., 3.3, 4.),
			-58: Vector3(-62.7, 2.59, 4.25),
			71: Vector3(75.7, 3.11, 4.25),
			120: Vector3(120., 1.51, 30.),
			88: Vector3(92., 1.32, 62.)
		}
		await place(w, ground_hit.position + Vector3.UP * .09, look[key])
		await create_timer(.72).timeout
		await shot("detail" + str(key))
	var data = FileAccess.open(folder + "/heights.tsv", FileAccess.WRITE)
	var ground = {}
	for z in range(-248, 249, 2):
		for x in range(-248, 249, 2):
			if x * x + z * z > 249 * 249:
				continue
			var a = Vector3(x, 0, z)
			var hit = w.trace(a + Vector3.UP * 10, a - Vector3.UP * 9)
			if hit.is_empty():
				var high = w.trace(a + Vector3.UP * 115., a - Vector3.UP * 20.)
				if high.is_empty():
					data.store_line("%d\t%d\tvoid" % [x, z])
				else:
					data.store_line(
						"%d\t%d\t%.3f\t%s" % [x, z, high.position.y, high.collider.name]
					)
				continue
			var point = hit.position
			data.store_line("%d\t%d\t%.3f\t%s" % [x, z, point.y, hit.collider.name])
			if hit.normal.y > .91 and point.y < 4.85 and point.y > -5.8:
				ground[Vector2i(x, z)] = point
		if z % 16 == 0:
			await physics_frame
	data.close()
	print("SURVEY heights ", ground.size())
	for x in range(-11, 11):
		for z in range(-11, 11):
			var tile = Vector2i(x, z)
			if w.drawn.has(tile) or Vector2(x + .5, z + .5).length() > 11.25:
				continue
			w.drawn[tile] = true
			for j in 16:
				w.sample_tile(tile, 15 - j)
			w.flush()
		await physics_frame
	print("LOTS ", w.lots_by_tile.size()," examined ",w.inspected_lots.size()," opened ",w.inspected_lots.values().count(true))
	print("SURVEY shops ", c.sites.size(), " windows ", w.windows)
	var menus = FileAccess.open(folder + "/shops.tsv", FileAccess.WRITE)
	var selection = {}
	var far = 0.
	for site in c.sites:
		var o = site.base.origin
		var dist = Vector2(o.x, o.z).length()
		menus.store_line(
			(
				"%s\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f"
				% [site.title, o.x, o.y, o.z, site.base.basis.z.x, site.base.basis.z.z]
			)
		)
		if site.venue >= 0:
			continue
		if not selection.has(site.kind) or dist > selection[site.kind].base.origin.length():
			selection[site.kind] = site
		far = maxf(far, dist)
	menus.close()
	verify(far > 232., "outer doors")
	verify(selection.size() == 12, "all trades")
	print("WALK start")
	for clock in get_nodes_in_group("v2_street_lamp_clocks"):
		print(
			"LAMP ",
			clock.clock_override,
			" lit ",
			clock.lit,
			" # ",
			clock.lights.size(),
			" first ",
			clock.lights[0].global_position
		)
		verify(clock.lit > .5, "opening lamps on")
	var start_cell = Vector2i(0, 8)
	var visited = {}
	var file = FileAccess.open(folder + "/visited.tsv", FileAccess.WRITE)
	var path = [start_cell]
	var inbound = [0]
	var dirs = [Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(0, -2)]
	var travel = 0.
	var resets = []
	var blocked = 0
	var checks_run = 0
	p.set_physics_process(false)
	p.global_position = w.to_global(ground[start_cell] + Vector3.UP * .08)
	p.velocity = Vector3.ZERO
	var visited_sector = {}
	while not path.is_empty():
		var idx = path.size() - 1
		var pos = path[idx]
		if not visited.has(pos):
			visited[pos] = true
			file.store_line("%d\t%d" % [pos.x, pos.y])
		var retreat = inbound[idx] >= 4
		if retreat and idx == 0:
			break
		var dest
		if retreat:
			dest = path[idx - 1]
		else:
			dest = pos + dirs[inbound[idx]]
			inbound[idx] += 1
			if visited.has(dest) or not ground.has(dest):
				continue
		var here = ground[pos]
		var there = ground[dest]
		if absf(here.y - there.y) > .33:
			continue
		var target = w.to_global(there + Vector3.UP * .08)
		var direction = target - p.global_position
		var hit = p.move_and_collide(direction, true)
		if hit and not retreat:
			blocked += 1
			continue
		if retreat:
			path.pop_back()
			inbound.pop_back()
		else:
			path.append(dest)
			inbound.append(0)
		var origin = p.global_transform
		if not hit:
			hit = p.move_and_collide(direction)
			travel += p.global_position.distance_to(origin.origin)
		if hit:
			var body = hit.get_collider()
			var obstacle = str(body.get_path()) if body is Node else str(body)
			print("RESET ", pos, " to ", dest, " on ", obstacle, " normal ", hit.get_normal())
			resets.append([origin, direction, pos, dest])
			p.global_position = target
		checks_run += 1
		if checks_run % 440 == 0:
			p.global_rotation.y = atan2(-direction.x, -direction.z)
			p.reset_physics_interpolation()
			await physics_frame
			if h.active:
				print("UNEXPECTED FOG")
				break
		var sector = Vector2i(floori(dest.x / 84.), floori(dest.y / 84.))
		if (
			not visited_sector.has(sector)
			and Vector2(dest).length() < 238.
			and abs(dest.x) % 84 in range(18, 62)
			and abs(dest.y) % 84 in range(18, 62)
		):
			visited_sector[sector] = true
			aim(w, there + Vector3(-signf(dest.x) * 16., 2.35, -signf(dest.y) * 11.))
			p.reset_physics_interpolation()
			await create_timer(.25).timeout
			await shot("block_%d_%d" % [dest.x, dest.y])
	file.close()
	print(
		"WALK finish ",
		visited.size(),
		" / ",
		ground.size(),
		" edges ",
		checks_run,
		" distance ",
		travel,
		" blocked ",
		blocked,
		" resets ",
		resets.size(),
		" sectors ",
		visited_sector.size()
	)
	# A tram can sweep through a previously open edge. Recheck from the
	# same transform after the circuit, and record persistent obstructions.
	for edge in resets:
		var still_blocked = p.test_move(edge[0], edge[1])
		print("RECHECK ", edge[2], " to ", edge[3], " blocked ", still_blocked)
	# A reachable sample need not connect to its immediate neighbour.
	# Record both directions separately for the walking guide.
	var edges = FileAccess.open(folder + "/links.tsv", FileAccess.WRITE)
	var tested = 0
	for cell in visited:
		var here_pos = ground[cell]
		var origin_pose = Transform3D(Basis.IDENTITY,w.to_global(here_pos + Vector3.UP*.08))
		var mask = 0
		for k in 4:
			var next_cell = cell + dirs[k]
			if not visited.has(next_cell) or absf(ground[next_cell].y-here_pos.y)>.33:
				continue
			if not p.test_move(origin_pose,w.global_basis*(ground[next_cell]-here_pos)):
				mask |= 1<<k
		edges.store_line("%d\t%d\t%d"%[cell.x,cell.y,mask])
		tested+=1
		if tested%2500==0:await physics_frame
	edges.close()
	print("STREET LINKS ",tested)
	var linked = 0
	var floor_doors = 0
	for site in c.sites:
		var base = site.base
		var porch = base * Vector3(0, 0, 1.45)
		var connected = false
		for i in [-2, 0, 2]:
			for j in [-2, 0, 2]:
				var cell = Vector2i(roundi(porch.x / 2.) * 2 + i, roundi(porch.z / 2.) * 2 + j)
				if not visited.has(cell):
					continue
				var start = ground[cell]
				if start.distance_to(porch) > 3. or absf(start.y - porch.y) > .53:
					continue
				var pose = Transform3D(Basis.IDENTITY, w.to_global(start + Vector3.UP * .09))
				if not p.test_move(pose, porch - start):
					connected = true
		if connected:
			linked += 1
		else:
			print("DISCONNECTED ", site.title, " ", site.base.origin)
		if not p.test_move(
			Transform3D(Basis.IDENTITY, w.to_global(porch + Vector3.UP * .15)), Vector3.UP * .05
		):
			floor_doors += 1
	verify(linked == c.sites.size(), "public path to every offered shop")
	verify(floor_doors == c.sites.size(), "every doorstep fits player")
	print("ROUTES ", linked, " / ", c.sites.size(), " clear ", floor_doors)
	p.set_physics_process(true)
	verify(visited.size() > 9500, "connected district walk")
	for at in [
		Vector3(2, 1.5, 6),
		Vector3(-45, 1.3, 8),
		Vector3(60, 1.65, 8),
		Vector3(-130, .1, 8),
		Vector3(148, 1.6, 9),
		Vector3(215, 1.6, 9),
		Vector3(-205, -1.34, 9)
	]:
		var foot = w.trace(Vector3(at.x, 6, at.z), Vector3(at.x, -8, at.z))
		if foot.is_empty():
			continue
		var target = foot.position + Vector3(-16 if at.x < 0 else 16, 3., -4.)
		await place(w, foot.position + Vector3.UP * .08, target)
		await shot("avenue" + str(int(at.x)))
	var census = FileAccess.open(folder + "/horizon.tsv",FileAccess.WRITE)
	for mesh in demo.world.find_children("*","MeshInstance3D",true,false):
		if not mesh.has_meta("v2_city_horizon_building"):continue
		var xf = w.global_transform.affine_inverse()*mesh.global_transform
		var bounds = xf * mesh.get_aabb()
		var start=bounds.position
		var end=bounds.end
		census.store_line("%s\t%s\t%f\t%f\t%f\t%f\t%f\t%f\t%d" % [mesh.get_meta("v2_city_horizon_building"),mesh.name,start.x,start.y,start.z,end.x,end.y,end.z,int(mesh.has_node("HorizonCollision"))])
	census.close()
	var match_file=FileAccess.open(folder+"/walls.tsv",FileAccess.WRITE)
	for entry in c.sites:
		var eye=entry.base.origin+Vector3.UP*entry.get("anchor_height",1.64 if entry.has("stoop") else 1.42)
		var dir=entry.base.basis.z
		var hit=w.trace(eye+dir*.2,eye-dir*(entry.stoop+1.)) if entry.has("stoop") else w.trace(eye+dir*.57,eye-dir*.33)
		if hit.is_empty():continue
		var body=hit.collider
		match_file.store_line("%s\t%s\t%s\t%s\t%s" % [entry.address,entry.title,body.name,body.get_parent().name,entry.base.origin])
	match_file.close()
	for entry in c.sites:
		if not entry.has("stoop"):continue
		print("PORCH ",entry.address,entry.base)
		await place(w, entry.base*Vector3(0,.08,1.72),entry.base*Vector3(0,1.56,0))
		await shot(entry.address)
		verify(c.nearby==entry,"at porch")
		await key(KEY_E)
		await create_timer(.72).timeout
		verify(c.current==entry,"entered house")
		if not c.room:continue
		await walk_to(c.room,Vector2(0,1.2))
		await walk_to(c.room,Vector2(0,3.22))
		aim(c.room,Vector3(0,1.4,4.5))
		await create_timer(.29).timeout
		await key(KEY_E)
		await create_timer(.41).timeout
		verify(not c.room and p.is_on_floor(),"outside again")
	var house_file=FileAccess.open(folder+"/neighbours.tsv",FileAccess.WRITE)
	for draw in demo.world.find_children("site_*","MeshInstance3D",true,false):
		if not draw.has_meta("retained_city_shell") or not (str(draw.name).ends_with("__roof_bitumen") or draw.name=="site_nw2__galvanized_roof"):continue
		var bounds = (w.global_transform.affine_inverse()*draw.global_transform)*draw.get_aabb()
		house_file.store_line("%s\t%s\t%s"%[draw.name,bounds.position,bounds.end])
	house_file.close()
	var venues = {}
	for entry in c.sites:
		if entry.venue >= 0:
			venues[entry.venue] = entry
	verify(venues.size() == 4, "four social rooms")
	for n in venues:
		var entry = venues[n]
		for visit in 2:
			print("CLUB ", n, " ", entry.address, " ", entry.base.origin)
			await place(w,entry.base*Vector3(0,.12,1.72),entry.base*Vector3(0,1.5,0))
			verify(c.nearby == entry, "club doorway")
			await shot("front"+str(n))
			var wallet = demo.errands.pennies
			await key(KEY_E)
			await create_timer(.68).timeout
			verify(c.room != null and c.current == entry, "enter club")
			if not c.room: continue
			var r = c.room
			verify(entry.voices == (0 if visit==0 else 7),"remembered combination")
			await shot("club"+str(n))
			for which in 3:
				var at = r.MARKS[which]
				await walk_to(r,Vector2(at.x*.49,at.z*.49))
				aim(r,at+Vector3.UP*.43)
				await create_timer(.20).timeout
				verify(c.focus==which,"face instrument "+str(which))
				var prev=entry.voices
				await key(KEY_E)
				verify(entry.voices == (prev ^ (1<<which)), "switch one")
				await shot("part"+str(n)+"_"+str(which))
			verify(entry.voices == (7 if visit==0 else 0),"ensemble")
			if n==3 and visit==0:
				await walk_to(r,Vector2(0,1.98))
				aim(r,Vector3(0,2.35,-3.71))
				var initial=r.miniature.position
				await create_timer(1.17).timeout
				verify(r.shower.visible and r.daybreak>.9 and r.miniature.position.distance_to(initial)>.05, "live picture")
				await shot("theatre")
			verify(wallet==demo.errands.pennies,"free admission")
			await walk_to(r,Vector2(0,3.1))
			aim(r,Vector3(0,1.4,4.5))
			await create_timer(.24).timeout
			await key(KEY_E)
			verify(not c.room,"return street")
			if c.room:c.leave()
			await create_timer(.46).timeout
	var lodgings = {}
	for entry in c.sites:
		if entry.lot >= 0 and entry.venue < 0:
			lodgings[entry.lot%3] = entry
	verify(lodgings.size()==3,"all side rooms")
	for n in lodgings:
		var address=lodgings[n]
		print("LODGING ",n," ",address.address," ",address.base)
		await place(w,address.base*Vector3(0,.1,1.72),address.base*Vector3(0,1.52,0))
		await key(KEY_E)
		await create_timer(.6).timeout
		verify(c.room!=null and c.room.lodging==n,"lodging "+str(n))
		if not c.room:continue
		aim(c.room, Vector3(-4.,1.5,3.25))
		await shot("side"+str(n))
		await walk_to(c.room,Vector2(-5.5,3.25))
		aim(c.room, Vector3(-6.8,1.,.25))
		await create_timer(.36).timeout
		await shot("room"+str(n))
		await walk_to(c.room,Vector2(-6.45,3.25))
		aim(c.room,c.room.keepsake_at)
		await create_timer(.3).timeout
		verify(c.focus==5,"find "+str(n))
		await key(KEY_E)
		verify(c.discoveries.has(address.key) and c.progress==0,"inspect "+str(n))
		await shot("inspect"+str(n))
		await create_timer(.74).timeout
		await key(KEY_E)
		verify(c.banner==c.room.FINDS[n][2],"repeat "+str(n))
		await walk_to(c.room,Vector2(0,3.25))
		aim(c.room,Vector3(0,1.4,4.5))
		await create_timer(.22).timeout
		await key(KEY_E)
		verify(not c.room,"walk out "+str(n))
		if c.room:c.leave()
		await create_timer(.41).timeout
	var visits = selection.keys()
	if selection.has(10):
		visits.append(10)
	for k in visits:
		var returning = c.paid.has(selection[k].key)
		var site = selection[k]
		var base = site.base
		await place(w, base * Vector3(0, .12, 1.72), base * Vector3(0, 1.5, 0))
		verify(c.nearby == site, "door " + str(k))
		if c.nearby != site:
			continue
		await shot("door" + str(k))
		await key(KEY_E)
		await create_timer(.54).timeout
		verify(c.room != null and p.is_on_floor(), "entered " + str(k))
		if not c.room:
			continue
		if k == 10:
			verify(c.room.encore == returning, "keeper remembers the first shift")
			verify(c.room.order == ([1, 2, 0, 2, 1] if returning else [0, 2, 1]), "bell order")
			if returning:
				await create_timer(2.1).timeout
				verify(c.room.bell_queue.is_empty() and c.room.clicked == 1, "keeper played the call")
		await shot(("encore" if returning else "trade") + str(k))
		var wallet = demo.errands.pennies
		for goal in c.room.order + [3]:
			if returning and c.progress == 2:
				await walk_to(c.room, Vector2(0, -1.45))
				aim(c.room, c.room.marks[3])
				await create_timer(.18).timeout
				await key(KEY_E)
				verify(c.progress == 2 and not c.room.bell_queue.is_empty(), "keeper echoes remaining notes")
				await create_timer(1.35).timeout
			var mark = c.room.marks[goal]
			var standing = (
				Vector3(signf(mark.x) * 1.26, .06, mark.z) if goal != 3 else Vector3(0, .06, -1.45)
			)
			await walk_to(c.room, Vector2(standing.x, standing.z))
			aim(c.room, mark)
			await create_timer(.13).timeout
			verify(c.focus == goal, "focus " + str(k) + " " + str(goal))
			await key(KEY_E)
		verify(demo.errands.pennies == wallet + (0 if returning else 2), "pay " + str(k))
		if returning:
			verify(c.room.flourish > 0 and "solo" in c.banner, "keeper takes the solo")
			await shot("solo")
			await create_timer(2.4).timeout
			verify(c.room.bell_queue.is_empty() and c.room.clicked == 1, "turnaround complete")
		if k % 3 == 1:
			await shot("keeper" + str(k))
		if k == 0:
			for goal in c.room.order + [3]:
				var mark = c.room.marks[goal]
				await place(
					c.room,
					(
						Vector3(signf(mark.x) * 1.26, .06, mark.z)
						if goal != 3
						else Vector3(0, .06, -1.45)
					),
					mark
				)
				await key(KEY_E)
			verify(demo.errands.pennies == wallet + 2, "no second payment")
		await walk_to(c.room, Vector2(0, 3.1))
		aim(c.room, Vector3(0, 1.4, 4.5))
		await create_timer(.14).timeout
		await key(KEY_E)
		await create_timer(.37).timeout
		verify(not c.room and p.global_position.distance_to(c.last_place) < .66, "return " + str(k))
		if c.room:
			c.leave()
	verify(c.stamps.size() == 12, "all twelve finished")
	print("SURVEY done ", c.stamps.size())
	_save_checks()
	quit(failures)


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v2",
				"production_runtime": true,
				"suite": "ward_survey",
				"scope": "Isolated V3 packaged player",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()


func place(shop, at, target):
	stage(shop, at, target)
	await create_timer(.25).timeout
	aim(shop, target)
	await create_timer(.21).timeout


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


func walk_to(h, mark):
	var deadline = Time.get_ticks_msec() + 6000
	var p = demo.player
	while Time.get_ticks_msec() < deadline:
		var at = h.to_local(p.global_position)
		var diff = mark - Vector2(at.x, at.z)
		if diff.length() < .17:
			break
		p.global_rotation.y = atan2(-diff.x, -diff.y)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	await create_timer(.25).timeout
	var pos = h.to_local(p.global_position)
	verify(mark.distance_to(Vector2(pos.x, pos.z)) < .5, "walked to " + str(mark))
