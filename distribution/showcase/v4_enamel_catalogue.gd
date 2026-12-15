extends "v4_walk.gd"
## Use the packaged meshes and enamel shader at a fixed distance.
## Each page is a rim. Rows are emblems, columns are colours.
const Plate = preload("res://showcase/v4/enamel_plate.gd")


func run():
	var panel = SubViewport.new()
	panel.size = Vector2i(2304, 1344)
	panel.own_world_3d = true
	root.add_child(panel)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 5.12
	camera.position.z = 3.
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("18141a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff6ec")
	env.ambient_light_energy = .48
	camera.environment = env
	panel.add_child(camera)
	var lamp = DirectionalLight3D.new()
	lamp.light_color = Color("fff7e0")
	lamp.light_energy = 1.7
	lamp.rotation = Vector3(-.38, -.28, 0.)
	panel.add_child(lamp)
	var rack = []
	for i in 64:
		var tile = Plate.new()
		panel.add_child(tile)
		tile.position = Vector3((i % 8 - 3.5) * 1.082, (3.5 - floori(i / 8.)) * .64, 0)
		rack.append(tile)
	var seen = {}
	var peak = 0
	for rim in 8:
		for i in 64:
			var tile = rack[i]
			var code = 1 + rim * 64 + i
			tile.fit(code)
			var mesh = tile._stamp.mesh
			var bounds = mesh.get_aabb()
			var data = mesh.surface_get_arrays(0)
			var digest = HashingContext.new()
			digest.start(HashingContext.HASH_SHA256)
			for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
				digest.update(data[slot].to_byte_array())
			var key = digest.finish().hex_encode()
			tile.fit(code)
			var fits = (
				tile.visible
				and mesh == tile._stamp.mesh
				and mesh.get_surface_count() == 1
				and data[Mesh.ARRAY_INDEX].size() >= 300
				and not seen.has(key)
				and bounds.position.is_finite()
				and bounds.end.is_finite()
				and bounds.size.x < 1.02
				and bounds.size.x > .93
				and bounds.size.y < .58
				and bounds.size.y > .49
				and bounds.size.z < .055
			)
			if not fits:
				print("CHECK PLATE ", code, " ", bounds, " previous ", seen.get(key, 0))
			verify(
				fits,
				(
					"plate %d / %s / %s / %s"
					% [code, Plate.HUES[i % 8], Plate.MOTIFS[i >> 3], Plate.BORDERS[rim]]
				)
			)
			seen[key] = code
			peak = maxi(peak, data[Mesh.ARRAY_INDEX].size() / 3)
		panel.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var image = panel.get_texture().get_image()
		verify(
			image.save_jpg(folder + "/samples%d.jpg" % rim, .97) == OK,
			"capture " + Plate.BORDERS[rim]
		)
	verify(seen.size() == 512, "512 different stamps")
	print("ENAMEL ", seen.size(), " peak triangles ", peak)
	rack[0].fit(0)
	verify(not rack[0].visible, "no design clears the display")
	panel.queue_free()
	await process_frame
	await process_frame
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	f.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_enamel_catalogue",
				"scope": "Packaged workshop stamp geometry and contact sheets",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	f.close()
	quit(failures)
