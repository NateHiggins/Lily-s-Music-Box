extends "v4_walk.gd"

func story_scope():
	return ["v4_skyline_timing", "Repeat the original face reader after a normal installed startup"]

func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.ready_for_input, 280.):
		quit(3)
		return
	var h = demo.world.find_child("CityHorizon", true, false)
	verify(h != null, "skyline on live route")
	if not failures:
		verify(h.collision_parts == 997 and h.unreachable_parts == 113, "reach counts unchanged")
		var results = []
		for pass_number in 2:
			results.append(_measure(h))
			await process_frame
		var file = FileAccess.open(folder + "/skyline.json", FileAccess.WRITE)
		file.store_string(JSON.stringify(results, "  "))
		file.close()
	await shot("menu")
	_save_checks()
	quit(failures)


# Repeat the installed face reader against the retained original meshes.
# These new shapes never enter the physics world or replace a player's walls.
func _measure(h):
	var reader = load("res://scripts/building/orison_v2_native_faces.gd")
	var count = 0
	var vertices = 0
	var mismatch = 0
	var read_us = 0
	var shape_us = 0
	var lod_read_us = 0
	var surface_us = 0
	for draw in h.find_children("*", "MeshInstance3D", true, false):
		var body = draw.get_node_or_null("HorizonCollision")
		if not body or not draw.has_meta("v2_city_horizon_faces_mesh"):
			continue
		var mesh = draw.get_meta("v2_city_horizon_faces_mesh")
		var near = draw.has_meta("v2_city_horizon_body_lod")
		var start = Time.get_ticks_usec()
		var arrays = mesh.surface_get_arrays(0)
		var middle = Time.get_ticks_usec()
		var faces = reader.read(mesh, arrays)
		var end = Time.get_ticks_usec()
		if near:
			lod_read_us += middle - start
		else:
			surface_us += middle - start
		read_us += end - middle
		var probe = ConcavePolygonShape3D.new()
		probe.set_faces(faces)
		shape_us += Time.get_ticks_usec() - end
		if probe.get_faces() != body.get_child(0).shape.get_faces():
			mismatch += 1
		count += 1
		vertices += faces.size()
	verify(count == h.collision_parts and mismatch == 0, "recreated every collision face")
	return {"count":count, "vertices":vertices, "mismatch":mismatch, "shared_lod_read_us":lod_read_us,
		"other_surface_us":surface_us, "expand_us":read_us, "set_faces_us":shape_us}
