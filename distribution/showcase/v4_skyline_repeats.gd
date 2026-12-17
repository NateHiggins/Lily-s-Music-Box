extends "v4_skyline_timing.gd"

func story_scope():
	return ["v4_skyline_repeats", "Exact and translation-only shape reuse upper bound"]

func _measure(h):
	var reader = load("res://scripts/building/orison_v2_native_faces.gd")
	var count = 0
	var vertices = 0
	var mismatch = 0
	var read_us = 0
	var shape_us = 0
	var lod_read_us = 0
	var surface_us = 0
	var rows = []
	var seen = {}
	var translated = {}
	var normalized = 0
	var exact = 0
	var repeat_us = 0
	var translated_us = 0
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
		var cost = Time.get_ticks_usec() - end
		shape_us += cost
		var key = hash(faces)
		var repeated = seen.has(key) and seen[key].get_faces() == faces
		if repeated:
			repeat_us += cost
			exact += 1
		else:
			seen[key] = body.get_child(0).shape
		var local = Transform3D(Basis.IDENTITY, -faces[0]) * faces
		var pivot = hash(local)
		if translated.has(pivot):
			var copy = translated[pivot].get_faces()
			if Transform3D(Basis.IDENTITY, -copy[0]) * copy == local:
				normalized += 1
				translated_us += cost
		else:
			translated[pivot] = body.get_child(0).shape
		rows.append([str(draw.name),faces.size(),cost,middle-start,end-middle])
		if probe.get_faces() != body.get_child(0).shape.get_faces():
			mismatch += 1
		count += 1
		vertices += faces.size()
	verify(count == h.collision_parts and mismatch == 0, "recreated every collision face")
	return {"repeat_us":repeat_us,"exact":exact,"normalized":normalized,"translated_us":translated_us,"rows":rows,"count":count, "vertices":vertices, "mismatch":mismatch, "shared_lod_read_us":lod_read_us,
		"other_surface_us":surface_us, "expand_us":read_us, "set_faces_us":shape_us}
