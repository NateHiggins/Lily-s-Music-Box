extends "v4_walk.gd"
## Stand at each established street survey mark. Wait for ordinary streaming,
## walk representative curbs with normal movement and record the view.
const STOPS = [
	["westgate", -.6, 48.8, -1., 34.5],
	["eastgate", 28.4, 49.6, 28.4, 34.],
	["behind", -3., 53., -3., 68.],
	["across", 29., 51., 43., 51.],
	["corner", 14., 15.6, 30., 12.],
	["el", 72., 6., 90., 4.],
	["avenue", 108, 10, 126, 10],
	["east", 144, 62, 144, 84],
	["trade", 172, 84, 172, 116],
	["garden", 84, 160, 100, 160],
	["south", 0, 172, 0, 195],
	["lane", -86, 100, -62, 100],
	["west", -184, -80, -184, -60],
	["junction", -144, -68, -143, -40],
	["north", 68, -170, 72, -145],
	["northwest", -96, -200, -96, -180],
	["northeast", 200, -90, 200, -60],
	["tram", 80, -22, 80, -4],
	["court", 24, -56, 26, -36],
	["station", 0, -192, 0, -176],
	["farNorth", 0, -235, 0, -201],
	["farWest", -230, -24, -230, 1],
	["farSouth", 0, 233, 0, 207],
	["farEast", 226, 84, 222, 57],
	["eastRow", 110, -58, 133, -58],
	["westRow", -60, -64, -60, -37],
	["backLane", -36, 178, -36, 154],
	["lastRow", 14, 138, 37, 138],
	["home", 19, 2.72, 3.6, 3.],
	["commons", 112, 42, 86, 42],
	["grove", 99, 29, 110, 52],
	["gardens", 132, 49, 100, 42],
	["lawn", 110, 55, 110, 31],
	["eastfront", 36, 40, 26, 40],
	["eastcourt", 39, 55, 34, 27],
	["courtWest", 46, 46, 26, 46],
	["courtEast", 28, 42, 54, 46],
	["courtLane", 28, 32, 29, 54],
	["pier", 43, 31, 37, 52],
	["loading", -37, 44, -17, 44],
	["turn", -9, 55, -28, 39],
	["post", -154, 166, -166, 177],
	["downhill", -164, 176, -145, 168],
	["level", 118, -20, 132, 0],
	["viaduct", 106, 3, 103, -13],
	["northend", 66, -140, 48, -141],
	["terrace", -66, 178, -64, 198],
	["row", 109, 16, 109, 27],
	["return", 28, 32, 22, 19],
]


func run():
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
	print(
		"HARDWARE ",
		b.hardware.keys(),
		" boxes ",
		b.boxes,
		" utility ",
		b.poles.size(),
		" spans ",
		b.wires,
		" shifts ",
		b.motors.size(),
		" lamps ",
		b.posts.size()
	)
	await evening_shift(w)
	await street_life(w)
	verify(w.v4_streets, "V4 street dressing")
	verify(is_instance_valid(w.paint.bindery), "lit bindery advert over East Row shutters")
	await visit(w, "printworks", 117, -62, Vector3(133.54, 5., -63.))
	await visit(w, "shellCourt", 60, -139, Vector3(49, 2., -139))
	await visit(w, "shellSide", 53, -145, Vector3(49, 1.7, -139))
	await visit(w, "sashes", 0, 172, Vector3(-8.3, 6., 171.))
	await visit(w, "evening", 29., 47.9, Vector3(31., 6.1, 57.7))
	var near = 0
	var leads = 0
	for row in STOPS:
		var label = row[0]
		var a = Vector3(row[1], 0, row[2])
		var hit = b.ground(a)
		verify(not hit.is_empty(), label + " survey mark")
		if hit.is_empty():
			print("BAD START ", label, " ", a)
			continue
		var look = Vector3(row[3], hit.position.y + 1.84, row[4])
		await place(w, hit.position + Vector3.UP * .058, look)
		await until(func(): return w.queue.is_empty() and w.todo == 0, 5.)
		aim(w, look)
		await create_timer(.25).timeout
		await shot(label)
		var lead = w.calls.trail
		if lead and demo.street_scene.hint.text.begins_with(lead):
			leads += 1
			var cue = demo.bill.cues
			var walking = cue.walking(demo, "street")
			verify(
				walking.begins_with(lead.get_slice("   •   ", 0))
				and "turquoise" in walking and " m " not in walking and "THE ORISON" not in walking,
				"stable walking caption on " + label,
			)
			if leads == 1:
				await shot("lead")
				await press(KEY_F1)
				var full = cue.walking(demo, "street")
				verify(cue.pinned and "THE ORISON" in full and " m " in full, "F1 reveals both bearings")
				await shot("bearing")
				await press(KEY_F1)
				verify(not cue.pinned and not demo.bill.reading(), "tuck the street guide")
		var actual = w.to_local(demo.player.global_position)
		verify(
			actual.distance_to(hit.position) < .7 and demo.district() == "street",
			"stand on " + label
		)
		var people = 0
		for walker in b.walkers.values():
			if walker.node.is_visible_in_tree() and walker.node.position.distance_to(actual) < 32.:
				people += 1
		var cars = 0
		for m in b.motors:
			if m.car.is_visible_in_tree() and m.car.position.distance_to(actual) < 40.:
				cars += 1
		if people > 0:
			near += 1
		var doors = 0
		for site in w.calls.sites:
			if site.base.origin.distance_to(actual) < 32.:
				doors += 1
		print("BLOCK ", label, " ", actual, " people ", people, " cars ", cars, " doors ", doors)
		if label in ["avenue", "row", "grove", "viaduct", "level"]:
			verify(doors > 0, label + " has a registered entrance within 32 m")
		if (
			label
			in [
				"westgate",
				"eastgate",
				"north",
				"west",
				"south",
				"east",
				"farNorth",
				"farSouth",
				"farWest",
				"eastRow",
				"westRow",
				"lastRow"
			]
		):
			var dir = Vector2(row[3] - row[1], row[4] - row[2]).normalized()
			await walk_to(w, Vector2(row[1], row[2]) + dir * 5.)
			aim(w, look)
			await shot(label + "After")
	print(
		"COVERAGE ",
		near,
		" people / ",
		STOPS.size(),
		" sites ",
		w.calls.sites.size(),
		" lots ",
		w.inspected_lots.size()
	)
	print("UPSTAIRS ", w.bays.boxes, " flowers ", w.bays.shades, " shades ", w.bays.rails, " rails")
	verify(
		w.bays.boxes > 0 and w.bays.shades > 0 and w.bays.rails > 0, "residential sashes dressed"
	)
	print("PASSIVE LEADS ", leads)
	verify(leads > 0, "tested at least one unclaimed doorway")
	verify(b.boxes > 30 and b.wires > 6, "period curb hardware and wires")
	print("STREET SWEEP ", b.swept)
	verify(b.swept > 0, "remove volunteer growth from pavement")
	verify(near >= STOPS.size() * .75, "people within 32 m on three quarters of the sampled blocks")
	await frontage_walk(w)
	_save_checks()
	quit(failures)


func frontage_walk(w):
	var boards = w.bays.shops
	var iron = w.bays.workshops
	print("SHOPFRONTS ", boards.shops.size(), " pairs ", boards.letters.size(), " fascia boards ", iron.fitted.size(), " light wells")
	var south = []
	var designs = {}
	var aligned = true
	var clear = true
	for entry in boards.letters:
		var f = entry.shop.frame
		var local = f.affine_inverse() * entry.label.position
		aligned = aligned and local.y > 1.63 and local.y < 2.31 and local.z > .22
		aligned = aligned and entry.label.basis.z.dot(f.basis.z) > .99
		var width = entry.label.font.get_string_size(entry.label.text, HORIZONTAL_ALIGNMENT_LEFT, -1., entry.label.font_size).x * entry.label.pixel_size
		clear = clear and width < entry.width - .86
		if f.origin.distance_to(Vector3(0, 1.9, 179.)) < 10.:
			south.append(entry)
		designs[entry.shop.trade] = true
		print("SIGN ",entry.shop.title," ",f.origin," trade ",entry.shop.trade," ",snappedf(width,.01)," of ",snappedf(entry.width,.01))
	verify(boards.shops.size() > 40 and boards.letters.size() >= 8 and designs.size() == 4, "all four retail trades represented on walked blocks")
	verify(aligned and clear, "lettering faces out and stays inside the fascia")
	verify(south.size() == 2 and south[0].shop.trade != south[1].shop.trade, "different shops across the south avenue")
	for entry in south:
		var f = entry.shop.frame
		var point = f * Vector3(0, 0, 8.)
		await visit(w, "southSign" + ("East" if f.origin.x > 0 else "West"), point.x, point.z, f.origin)
	verify(not iron.fitted.is_empty(), "basement grilles and iron rain conductors")
	var captured = 0
	for frame in iron.fitted.duplicate():
		var point = frame * Vector3(.47, 0., 3.1)
		if w.blocks.ground(Vector3(point.x, 0., point.z)).is_empty():
			continue
		var seen = frame * Vector3(0., 1.04, .2)
		if not w.trace(point + Vector3.UP * 1.5, seen).is_empty():
			continue
		await visit(w, "cellar" + str(captured), point.x, point.z, seen)
		var actual = w.to_local(demo.player.global_position)
		verify(actual.distance_to(point) < .77 and demo.district() == "street", "clear cellar approach " + str(captured))
		captured += 1
		if captured == 2:
			break
	verify(captured > 0, "at least one cellar accessible from a walkable mark")
	var ids = {}
	for entry in boards.letters:
		ids[entry.shop.frame.origin] = true
	verify(ids.size() == boards.letters.size(), "one board per recess after return visits")


func visit(w, label, x, z, target):
	var hit = w.blocks.ground(Vector3(x, 0, z))
	verify(not hit.is_empty(), label + " ground")
	if not hit:
		return
	await place(w, hit.position + Vector3.UP * .065, target)
	await until(func(): return w.queue.is_empty() and w.todo == 0, 5.)
	aim(w, target)
	await create_timer(.44).timeout
	await shot(label)


func dial(w, label, x, z, target, music):
	await visit(w, label, x, z, target)
	var b = w.blocks
	var guide = w.calls.guide
	var right = b.tip_ready() and b.listing != null and b.listing.music == music
	print("OFFER ", label, " ", demo.street_scene.hint.text, " ", w.row.eye, " ", w.row.watching)
	verify(right, label + " correct offer")
	if not right:
		return
	var dest = b.suggestion
	verify((dest.venue >= 0) == music, label + " matching destination")
	await press(KEY_E)
	await create_timer(.4).timeout
	verify(guide.band == guide.COMPANY and guide.playhouse == dest, label + " starts directions")
	if guide.band < 0:
		return
	await shot(label + "Route")
	await press(KEY_M)
	await create_timer(.42).timeout
	verify(guide.band < 0 and not guide.visible, label + " cancel directions")


func street_life(w):
	await visit(w, "fromSquare", 32., 50.105, Vector3(24., 1.79, 50.105))
	await walk_to(w, Vector2(23., 50.105))
	verify(demo.district() == "arcade", "walk from square into arcade")
	await shot("arcade")
	aim(w, Vector3(36., 1.73, 50.105))
	await walk_to(w, Vector2(32., 50.105))
	verify(demo.district() == "street", "walk from arcade to square")
	await shot("toSquare")
	var coins = demo.errands.pennies
	var court = w.service.exchange
	var garden = w.service.commons
	verify(
		court.dials.size() == 2 and court.arrivals.size() == 3,
		"clock island and three pedestrian routes"
	)
	verify(
		garden.installed and garden.people.size() == 2 and garden.keys.size() == 5,
		"music garden active"
	)
	await visit(w, "clockface", 30.1, 45., Vector3(37.5, 2.65, 44.5))
	if court.pendulum:
		var initial = court.pendulum.rotation.z
		var movement = 0.
		for i in 20:
			await process_frame
			movement = maxf(movement, absf(court.pendulum.rotation.z - initial))
		verify(
			movement > .025 and court.minute == w.row.conductor.demo.preview_clock.minute_of_day(),
			"running clock reads showcase time"
		)
	await dial(w, "listening", 35.6, 43.184, Vector3(37.5, 1.43, 43.184), true)
	await dial(w, "postbox", 35.6, 45.816, Vector3(37.5, 1.16, 45.816), false)
	await visit(w, "radios", 29.82, 41.8, Vector3(26.86, 1.74, 41.8))
	await visit(w, "apothecary", 29.82, 37.05, Vector3(26.86, 1.74, 37.05))
	await visit(w, "cameras", 29.82, 32.3, Vector3(26.86, 1.74, 32.3))
	await visit(w, "bandstand", 112, 30, Vector3(112, 2.55, 42))
	await visit(w, "canopy", 125, 31, Vector3(112, 2.39, 42))
	await visit(w, "gardenWalk", 112, 35, Vector3(112, .72, 42))
	var piano = w.galleries.piano
	print("GARDEN ", garden.installed, " ", garden.people, " ", garden.trees.size())
	if garden.installed:
		var notes = []
		var heard = []
		var start = Time.get_ticks_msec()
		aim(w, Vector3(112, .14, 42))
		Input.action_press("move_forward")
		while Time.get_ticks_msec() - start < 7800:
			await physics_frame
			var step = garden.playing
			if step >= 0 and step not in notes:
				notes.append(step)
				if garden.bells[step].playing and garden.flashes[step].visible:
					heard.append(step)
				if step == 2:
					await shot("ringing")
			if w.to_local(demo.player.global_position).z >= 48.9:
				break
		Input.action_release("move_forward")
		print(
			"PHRASE ",
			notes,
			" ",
			heard,
			" ",
			piano.phrase,
			" ",
			w.to_local(demo.player.global_position)
		)
		verify(
			w.to_local(demo.player.global_position).z >= 48.9, "cross garden without obstruction"
		)
		verify(notes == [0, 1, 2, 3, 4] and notes == heard, "five bells with light and audio")
		verify(piano.phrase == [0, 4, 9, 7, 12], "carry ascending phrase")
		aim(w, Vector3(112, 1.14, 42))
		await walk_to(w, Vector2(112, 35))
		verify(piano.phrase == [12, 7, 9, 4, 0], "carry returning phrase")
	await dial(w, "gardenPhone", 114, 34.7, Vector3(114, 1.43, 36.5), true)
	var far = 0
	for board in w.blocks.boards:
		if board.base.origin.length() > 214. and board.music and board.base.basis.z.z < 0.:
			far += 1
			print("KIOSK ", board.base.origin)
	verify(far == 9, "nine open markets in outer galleries")
	var ground = w.blocks.ground(Vector3(-161, 0, 168.8))
	if ground:
		for show in [true, false]:
			var pos = ground.position + Vector3(0, 1.73 if show else .54, 1.8)
			await dial(w, "flowerShow" if show else "pressWork", -161, 168.8, pos, show)
	verify(coins == demo.errands.pennies, "looking up listings costs nothing")


func evening_shift(w):
	# Probe the installed walks rather than assuming a preferred lane fitted.
	var b = w.blocks
	for target in [
		["farNorth", 0., -235., -4., -223.],
		["backLane", -37.6, 178., -34.2, 172.5],
		["farEast", 226., 84., 229., 75.]
	]:
		var key = target[0]
		await visit(w, "shift" + key, target[1], target[2], Vector3(target[3], 1.86, target[4]))
		var ids = b.shift_walks.get(key, [])
		verify(not ids.is_empty(), key + " has an additional route")
		var active = 0
		for index in ids:
			var route = b.routes[index]
			var valid = true
			for j in range(-8, 9):
				var at = route[0] + route[1] * (j / 8. * route[2])
				var ground = b.ground(at)
				if ground.is_empty() or Vector2(at.x, at.z).length() >= 246.:
					valid = false
					break
				var base = ground.position
				if w.trace(base + Vector3.UP * .28, base + Vector3.UP * 1.82):
					valid = false
					break
			verify(valid, key + " no gaps or obstructions on route " + str(index))
			var visible = b.walkers.has(index) and b.walkers[index].node.is_visible_in_tree()
			if visible:
				active += 1
			print("NEW ROUTE ", key, " ", index, " centre ", route[0], " span ", route[2] * 2., " onstage ", visible)
		verify(active >= 1 and b.walkers.size() <= 10, key + " inhabited within the street budget")
	var decor = w.night_shift
	print("NIGHT SHIFT ", decor.transoms.size(), " transoms ", decor.drains.size(), " drains ", decor.north_socket)
	verify(decor.north_socket in w.sockets and decor.north_socket.x < -3., "north lamp connected to pooled lighting")
	verify(not decor.transoms.is_empty() and not decor.drains.is_empty(), "working windows and drains in back lane")
	if not decor.transoms.is_empty():
		var at = decor.transoms.back().origin
		if at.x < -30.:
			await visit(w, "nightWindow", -38., at.z + 1.6, at)
	var pitch = w.galleries.greengrocer
	var display = w.get_node_or_null("OrchardProduce")
	verify(
		pitch != Vector3.ZERO and display != null and display.multimesh.instance_count >= 108,
		"stocked greengrocer under the eastern roof",
	)
	if pitch != Vector3.ZERO:
		print("ORCHARD ", pitch, " props ", display.multimesh.instance_count if display else 0)
		await visit(w, "fruit", pitch.x - 1.18, pitch.z + 3.44, pitch + Vector3.UP * 1.28)
		await walk_to(w, Vector2(pitch.x - 1.18, pitch.z - 1.75))
		aim(w, pitch + Vector3.UP * 1.06)
		await shot("fruitBack")


func _save_checks():
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	f.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_city_walk",
				"scope": "V4 solo street survey and sampled five-metre walking routes",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	f.close()
