extends "v4_walk.gd"
## Two fully composed cities in one QA process. The detached campaign, input
## hardware, audio device and GPU are shared. Each seat owns its player, camera,
## World3D, controls, campaign files and network peer.
var sun
var panel = SubViewport.new()
var guest_file = "user://sun_evening.cfg"
var host_file = "user://moon_return.cfg"
var guest_digest


func run():
	check_collision_listeners()
	var history = ConfigFile.new()
	history.set_value("calls", "completed", 3)
	verify(history.save("user://v4_calls.cfg") == OK, "returning player fixture")
	household(guest_file, 4, 3, 0, 0)
	guest_digest = FileAccess.get_sha256(guest_file)
	household(host_file, 8, 7, 3, 2)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await boot(demo, "Moon"):
		finish()
		return
	await press(KEY_1)
	panel.size = Vector2i(1280, 720)
	panel.own_world_3d = true
	panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	panel.handle_input_locally = true
	root.add_child(panel)
	# Loading after startup is essential for GameBoot and the campaign autoloads.
	var second = load(folder + "/v4_second_city.gd")
	if not second or not second.can_instantiate():
		verify(false, "second player script")
		finish()
		return
	sun = second.new()
	sun.host_city = demo
	sun.book.file = "user://sun_closet.cfg"
	sun.table.save_path = guest_file
	sun.calls_path = "user://sun_calls.cfg"
	sun.neighbourhood_path = "user://sun_neighbourhood.json"
	panel.add_child(sun)
	if not await boot(sun, "Sun"):
		finish()
		return
	await process_frame
	sun.bill.menu = false
	verify(demo.world.get_world_3d() != sun.world.get_world_3d(), "distinct physics worlds")
	verify(root.get_camera_3d() == demo.player.camera and panel.get_camera_3d() == sun.player.camera, "separate cameras")
	verify(demo.personal == 3 and sun.personal == 0, "separate personal histories")
	for city in [demo, sun]:
		var gallery = city.world.passage_region.get_node_or_null("StreetGallery")
		verify(gallery != null and gallery.music == city.orchestra, "own gallery conductor")
	if await connect_pair(32429):
		await route_pair()
	demo.table.stop()
	sun.table.stop()
	panel.queue_free()
	await process_frame
	await process_frame
	finish()


func finish():
	_save_checks()
	quit(failures)


func boot(city, label):
	var ok = await until(func(): return city.ready_for_input or city.startup_refused, 220.)
	verify(ok and not city.startup_refused, label + " city startup")
	print("CITY ", label, " memory ", Performance.get_monitor(Performance.MEMORY_STATIC), " vram ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	return ok and not city.startup_refused


func household(path, chapter, purse, cases, stock):
	var saved = ConfigFile.new()
	saved.set_value("party", "chapter", chapter)
	saved.set_value("party", "purse", purse)
	saved.set_value("party", "cases", cases)
	saved.set_value("party", "stock", stock)
	verify(saved.save(path) == OK, "fixture " + path)


func check_collision_listeners():
	var cell = Node3D.new()
	var draw = MeshInstance3D.new()
	draw.mesh = ArrayMesh.new()
	draw.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
	draw.set_meta("native_collision_key", "lintel")
	var collider = CollisionShape3D.new()
	var shape = draw.mesh.create_trimesh_shape()
	collider.shape = shape
	cell.add_child(draw)
	draw.add_child(collider)
	var cache = load("res://scripts/building/orison_v2_fitting_collision_cache.gd")
	var a = cache.new()
	var b = cache.new()
	verify(a.seed({0: cell}) and b.seed({0: cell}), "two collision caches share an immutable mesh")
	shape.emit_changed()
	verify(a.paths.lintel.shape_rid == 0 and b.paths.lintel.shape_rid == 0, "both worlds invalidate the changed shape")
	a.dispose()
	b.paths.lintel.shape_rid = shape.get_rid().get_id()
	shape.emit_changed()
	verify(b.paths.lintel.shape_rid == 0, "disposing one listener preserves its neighbour")
	b.dispose()
	cell.free()


func connect_pair(port):
	var host = demo.table
	var join = sun.table
	verify(host.start(Table.HOST, "", port, "127.0.0.1") == OK, "open Moon table")
	verify(join.start(Table.GUEST, "127.0.0.1", port, "*", host.invite) == OK, "Sun enters invitation")
	var ok = await until(func(): return join.packet_count > 1 and host.connected and host.newest >= 0, 7.)
	verify(ok, "both peers received live poses")
	return ok


func route_pair():
	var host = demo.table
	var join = sun.table
	var centre = demo.player.global_position
	sun.player.global_position = centre + Vector3(1., 0., -2.)
	await face_each_other()
	await together("roof")
	verify(present(demo) and present(sun), "both players see a rooftop visitor")
	await tap(panel, KEY_F6)
	verify(sun.bill.signal_time > 0. and demo.bill.signal_time == 0., "gesture confined to guest input")
	var start = sun.player.global_position
	sun.player.autopilot = Vector3.LEFT
	await until(func(): return start.distance_to(sun.player.global_position) > .57, 2.)
	sun.player.autopilot = Vector3.ZERO
	await create_timer(.35).timeout
	verify(start.distance_to(sun.player.global_position) > .46 and demo.player.global_position.distance_to(centre) < .22, "one walks while partner waits")
	verify(host.players[1][1].distance_to(sun.player.global_position) < .4, "guest walk received by host")
	demo._finish_roof(false)
	await create_timer(3.).timeout
	await together("split")
	verify(
		"F7" not in demo.bill.objective() and "F7" not in sun.bill.objective(),
		"no pickup prompt from the street or roof",
	)
	verify(demo.district() == "street" and sun.district() == "roof" and not present(demo) and not present(sun), "no visitor across venues")
	sun._finish_roof(false)
	await create_timer(6.).timeout
	var a = demo.street_scene.grocery
	var b = sun.street_scene.grocery
	locate(demo, a, Vector3(.28, .12, -3.75))
	locate(sun, b, Vector3(1.68, .12, -5.16))
	await face_each_other()
	await together("shop")
	verify(
		demo.bill.opportunity and sun.bill.opportunity
		and "F7" in demo.bill.objective() and "F7" in sun.bill.objective(),
		"both guides offer pickup in reach",
	)
	verify(demo.district() == "shop" and sun.district() == "shop" and present(demo) and present(sun), "two players meet inside Half Baked")
	await tap(root, KEY_F7)
	verify(await until(func(): return a.carrying and join.state.chapter == 1, 3.), "Moon lifts the quart")
	verify(a.carried.visible and not b.carrying and not b.milk.visible, "no duplicate bottle on Sun")
	await together("lift")
	verify(
		"F7" in demo.bill.objective() and "receive" in sun.bill.objective(),
		"only the carrier can pass the quart",
	)
	await tap(root, KEY_F7)
	verify(await until(func(): return b.carrying and host.state.chapter == 2, 3.), "handoff reaches Sun")
	verify(b.carried.visible and not a.carrying and not a.milk.visible, "one in-hand prop after transfer")
	await together("pass")
	verify(
		"Night delivery" not in demo.street_scene.hint.text and "Night delivery" not in sun.street_scene.hint.text,
		"no duplicate F7 footer after a handoff",
	)
	verify(
		"F7" not in demo.bill.objective() and "F7" not in sun.bill.objective(),
		"no delivery prompt before reaching the till",
	)
	locate(demo, a, Vector3(0., .12, -3.05))
	locate(sun, b, Vector3(-.31, .12, -2.7))
	await create_timer(.6).timeout
	for store in [a, b]:
		var city = demo if store == a else sun
		look_from(city, store.to_global(Vector3(-1.474, 1.769, -2.097)))
	await together("register")
	verify(
		sun.bill.opportunity and "F7" in sun.bill.objective() and "F7" not in demo.bill.objective(),
		"only the new carrier can deliver at the till",
	)
	await tap(panel, KEY_F7)
	verify(await until(func(): return join.state.chapter == 3 and host.state.chapter == 3, 4.), "Sun delivers at register")
	verify(join.state.purse == 5 and host.state.purse == 5 and not b.carrying, "one five-penny payment")
	await together("till")
	verify(not present(sun) and not present(demo), "both counter sightlines clear")
	host.stop()
	join.stop()
	host.save_path = host_file
	if await connect_pair(32430):
		await shared_phone()


func present(city):
	return is_instance_valid(city.neighbour) and city.neighbour.is_visible_in_tree()


func locate(city, parent, at):
	city.player.global_position = parent.to_global(at)
	city.player.velocity = Vector3.ZERO
	city.player.reset_physics_interpolation()


func face_each_other():
	await create_timer(.5).timeout
	look_from(demo, sun.player.global_position + Vector3.UP * 1.32)
	look_from(sun, demo.player.global_position + Vector3.UP * 1.32)


func look_from(city, target):
	var body = city.player
	var dir = target - body.camera.global_position
	body.global_rotation.y = atan2(-dir.x, -dir.z)
	body.camera.rotation = Vector3(atan2(dir.y, Vector2(dir.x, dir.z).length()), 0., 0.)


func send_key(view, k, down):
	var e = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	view.push_input(e, true)
	await process_frame


func tap(view, k):
	await send_key(view, k, true)
	await send_key(view, k, false)
	await create_timer(.31).timeout


func together(label):
	await create_timer(.9).timeout
	print("SCENES ", label, " ", demo.district(), " ", sun.district(), " ", demo.table.connected, " ", sun.table.connected, " ", demo.player.global_position, " ", sun.player.global_position)
	await shot(label)
	var image = panel.get_texture().get_image()
	verify(image.save_jpg(folder + "/" + label + "_guest.jpg", .93) == OK, "Sun frame " + label)


func shared_phone():
	var host = demo.table
	var join = sun.table
	var moon_flat = demo.street_scene.house
	var sun_flat = sun.street_scene.house
	verify(await until(func(): return host.next_call() == 0 and join.next_call() == 0, 4.), "earliest call agreed despite saved three")
	verify("2A" in demo.bill.objective() and "2A" in sun.bill.objective(), "both directed to Mina from the shop")
	for h in [moon_flat, sun_flat]:
		h.next_practice = 99999.
		h.enter(true)
	await together("home")
	verify(moon_flat.open_case == 3 and sun_flat.open_case == 0, "personal waking cells preserved")
	verify(moon_flat.stops == 1 and sun_flat.stops == 1 and moon_flat.route_case() == 0, "both lifts default to 2A")
	verify(host.state.stock == 2 and join.state.stock == 2 and sun.keepsake.visible, "borrowed household visible in 4B")
	var point = Vector3(moon_flat.FLATS[0][1], moon_flat.H + .09, -2.96)
	locate(demo, moon_flat, point + Vector3(1.05, 0., -.38))
	locate(sun, sun_flat, point)
	await create_timer(.6).timeout
	look_from(demo, moon_flat.to_global(point + Vector3(0., 1.2, -2.)))
	look_from(sun, sun_flat.to_global(point + Vector3(0., 1.2, -2.)))
	var matched = await until(func(): return host.joint_call() == 0 and join.joint_call() == 0, 4.)
	verify(matched, "two players at the same phone")
	if matched:
		await tap(root, KEY_F7)
		await tap(panel, KEY_F7)
		var live = await until(func(): return host.line.ready == 3 and host.line.age > 0., 5.)
		verify(live and host.line.lead == 1 and join.line.lead == 1, "newcomer leads, veteran supports")
		if live:
			await send_key(root, KEY_F7, true)
			await together("call")
			for i in 3:
				await tap(panel, KEY_F7)
				await create_timer(.68).timeout
			await send_key(root, KEY_F7, false)
			var reply = await until(func(): return sun_flat.reel.visible and sun_flat.reel.stage == "reply", 8.)
			verify(reply and sun.pending_reply == 0, "newcomer has a private reply")
			verify(not moon_flat.reel.visible and demo.pending_reply < 0, "no repeat reply for the veteran")
			await together("reply")
			verify("Waiting for your partner" in demo.bill.objective() and not moon_flat.at_both_phones, "no replay invitation during private reply")
			if reply:
				if sun_flat.reel.YES[0]:
					await tap(panel, KEY_RIGHT)
				await tap(panel, KEY_SPACE)
				verify(await until(func(): return sun_flat.open_case == 1 and host.next_call() == 1 and join.next_call() == 1, 6.), "both ready for the next call")
				verify(demo.personal == 3 and sun.personal == 1 and host.state.cases == 3 and host.state.purse == 7, "no history loss or second payment")
				verify(moon_flat.route_case() == 1 and sun_flat.route_case() == 1, "shared guidance advances")
				await together("next")
	sun_flat.enter(true)
	await create_timer(.6).timeout
	host.stop()
	verify(await until(func(): return not join.connected and not sun.keepsake.visible, 13.), "host departure clears furnishings")
	verify(join.state.purse == 0 and join.state.stock == 0 and join.packet_count == 0, "borrowed purse retired")
	verify(sun_flat.partner_case == -1 and moon_flat.partner_case == -1, "landing lights return to personal stops")
	verify(FileAccess.get_sha256(guest_file) == guest_digest, "guest household untouched")
	await tap(panel, KEY_F4)
	await tap(panel, KEY_1)
	verify(join.mode == Table.SOLO and join.state.chapter == 4 and join.state.purse == 3 and join.state.stock == 0, "Sun reopens own household via F4")
	var personal = ConfigFile.new()
	verify(personal.load(sun.calls_path) == OK and personal.get_value("calls", "completed", 0) == 1, "new reply saved to guest history")
	await together("solo")


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_city_pair",
				"scope": "Two rendered V4 cities and two ENet peers in one QA process",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path), "second": FileAccess.get_sha256(folder + "/v4_second_city.gd")},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()
