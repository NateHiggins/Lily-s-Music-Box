extends "v4_walk.gd"
## Matched lens, actor, movement and venue lighting. Keep a separate
## no-scattering control so reduced glare isn't counted as skin diffusion.
var lens
var photos = []
var proof = []


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.ready_for_input, 260.):
		quit(3)
		return
	await press(KEY_1)
	demo._finish_roof(false)
	var walking = await until(func(): return (demo.street_scene and
		demo.street_scene.phase == demo.street_scene.Phase.WALK), 25.)
	verify(walking, "street arrival")
	await create_timer(1.).timeout
	verify(RenderingServer.get_current_rendering_method() == "forward_plus", "Forward+")
	verify(not root.transparent_bg, "opaque viewport")
	var key = "rendering/environment/subsurface_scattering/subsurface_scattering_quality"
	verify(ProjectSettings.get_setting(key) == 3, "native high quality skin diffusion")
	lens = Camera3D.new()
	lens.near = .025
	lens.fov = 35.
	lens.cull_mask = demo.player.camera.cull_mask
	demo.add_child(lens)
	if walking:
		await street_portraits()
	demo.street_scene.phase = demo.street_scene.Phase.ENTERED
	demo.street_scene.hud.hide()
	demo._start_bar(false)
	await create_timer(1.).timeout
	var bar = demo.bar_scene
	if bar and bar.actors.size() >= 3:
		lens.cull_mask = demo.player.camera.cull_mask
		freeze()
		for id in ["stacy", "adela_voss", "lily"]:
			await portrait(bar.actors[id], "club", .29)
		var guests = demo.world.visiting_patrons
		for id in guests:
			var body = demo.world.resident_routes[id].actor.cast_body
			if body and body.is_visible_in_tree():
				await portrait(body, "table", -.25)
				break
		unfreeze()
	else:
		verify(false, "venue unavailable")
	verify(proof.size() >= 4, "street and stage controls captured")
	verify(proof.any(func(n): return n > 0.), "skin mode changes the diffuse image")
	_save_checks()
	quit(failures)


func freeze():
	paused = true
	demo.process_mode = Node.PROCESS_MODE_DISABLED
	for layer in demo.find_children("*", "CanvasLayer", true, false):
		if layer.visible:
			photos.append(layer)
			layer.hide()
	lens.make_current()


func unfreeze():
	demo.player.camera.make_current()
	for layer in photos:
		if is_instance_valid(layer):
			layer.show()
	photos.clear()
	demo.process_mode = Node.PROCESS_MODE_INHERIT
	paused = false


func street_portraits():
	var walkers = demo.errands.passers
	verify(walkers.size() >= 1, "walking cast")
	freeze()
	for walker in walkers:
		if is_instance_valid(walker.cast_body) and walker.cast_body.is_visible_in_tree():
			await portrait(walker.cast_body, "street", -.35)
	unfreeze()


func portrait(body, district, angle):
	var label = district + "_" + body.person_id
	var sk = body.skeleton
	var head = sk.find_bone("Head")
	if head < 0:
		verify(false, label + " head")
		return
	var previous = body.process_mode
	body.process_mode = Node.PROCESS_MODE_DISABLED
	for _i in 3:
		await RenderingServer.frame_post_draw
	var bone = sk.global_transform * sk.get_bone_global_pose(head)
	var orientation = (bone.basis * sk.get_bone_global_rest(head).basis.inverse()).orthonormalized()
	var focus = bone.origin + orientation * Vector3(0., .045, .07)
	lens.global_position = focus + orientation * Vector3(sin(angle), .04, cos(angle)) * .75
	lens.look_at(focus)
	lens.reset_physics_interpolation()
	var draws = body.model.find_children("Skin_*", "MeshInstance3D", true, false)
	var states = []
	for part in draws:
		var finish = part.get_active_material(0)
		if not finish is StandardMaterial3D or not finish.subsurf_scatter_enabled:
			verify(false, label + " missing skin " + part.name)
			return
		var plain = finish.duplicate()
		plain.subsurf_scatter_transmittance_enabled = false
		plain.subsurf_scatter_enabled = false
		var paint = part.material_overlay
		var prior = paint.duplicate() if paint else null
		if prior:
			prior.roughness = .42
			prior.metallic_specular = .5
			prior.roughness_texture = part.mesh.surface_get_material(0).roughness_texture
		states.append([part, finish, plain, paint, prior])
		part.set_surface_override_material(0, null)
		part.material_overlay = prior
	await capture(label + "_imported")
	for state in states:
		state[0].set_surface_override_material(0, state[2])
		state[0].material_overlay = state[3]
	var flat = await capture(label + "_matte")
	for state in states:
		state[0].set_surface_override_material(0, state[1])
	var now = await capture(label + "_skin")
	var change = 0.
	var side = flat.get_height()
	for x in range(int(side * .33), int(side * .67), 2):
		for y in range(int(side * .31), int(side * .69), 2):
			var diff = flat.get_pixel(x, y) - now.get_pixel(x, y)
			change += abs(diff.r) + abs(diff.g) + abs(diff.b)
	print("TRANSPORT ", label, " ", change)
	var after = sk.global_transform * sk.get_bone_global_pose(head)
	verify(after.origin.distance_to(bone.origin) < .001, label + " held pose")
	body.process_mode = previous
	proof.append(change)
	verify(lens.is_current() and body.is_visible_in_tree(), label + " in live world")


func capture(label):
	for i in 6:
		await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	var size = image.get_size()
	var crop = Rect2i(size/2 - Vector2i.ONE * int(size.y * .38),
		Vector2i.ONE * int(size.y * .76))
	var face = image.get_region(crop)
	verify(face.save_png(folder + "/" + label + ".png") == OK, label)
	return face


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_skin_look",
		"scope": "Packaged bar and street actors. Paused inspection cameras and matched controls.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks, "status": "PASS" if not failures else "FAIL"
	}, "  "))
	file.close()
