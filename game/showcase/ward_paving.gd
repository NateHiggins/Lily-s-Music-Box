extends RefCounted
## V3 only, once after street bearing, weather and UV binding. Pack the small
## translation-only ground patches into local draws. Collision remains on
## the original nodes and no display material is duplicated.
const CELL = 32.


static func install(blockout):
	var start = Time.get_ticks_usec()
	# Consume the temporary cache once. A replaced mesh always reads its own data.
	var surfaces = blockout.get_meta("paving_surfaces", {})
	blockout.remove_meta("paving_surfaces")
	var count = 0
	var batches = 0
	for path in ["Ground/orison_ground", "CityFoundations/city_foundations"]:
		var model = blockout.get_node_or_null(path)
		if not model:
			continue
		var cells = {}
		for draw in model.get_children():
			if not draw is MeshInstance3D or not draw.visible or not draw.mesh is ArrayMesh:
				continue
			if not draw.basis.is_equal_approx(Basis.IDENTITY) or draw.mesh.get_surface_count() != 1:
				continue
			if (
				draw.material_overlay
				or not draw.material_override
				or draw.visibility_range_begin
				or draw.visibility_range_end
				or draw.transparency
			):
				continue
			if (
				draw.mesh.surface_get_array_len(0) > 256
				or draw.mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES
			):
				continue
			var pos = draw.position
			var key = [
				floori(pos.x / CELL),
				floori(pos.z / CELL),
				draw.material_override,
				draw.layers,
				draw.cast_shadow,
				draw.gi_mode,
				draw.ignore_occlusion_culling,
				draw.lod_bias
			]
			cells.get_or_add(key, []).append(draw)
		for key in cells:
			var group = cells[key]
			if group.size() < 3:
				continue
			var origin = Vector3((key[0] + .5) * CELL, 0, (key[1] + .5) * CELL)
			var mesh = combine(group, origin, surfaces)
			if not mesh:
				continue
			var batch = MeshInstance3D.new()
			batch.name = "PavingBatch" + str(batches)
			batch.position = origin
			batch.mesh = mesh
			batch.material_override = key[2]
			batch.layers = key[3]
			batch.cast_shadow = key[4]
			batch.gi_mode = key[5]
			batch.ignore_occlusion_culling = key[6]
			batch.lod_bias = key[7]
			var paths = PackedStringArray()
			for draw in group:
				paths.append(draw.name)
				draw.hide()
			batch.set_meta("paving_sources", paths)
			model.add_child(batch)
			count += group.size()
			batches += 1
	print("PAVING ", count, " patches in ", batches, " batches, us ", Time.get_ticks_usec() - start)


static func combine(group, origin, surfaces = {}):
	var merged = []
	for draw in group:
		var cached = surfaces.get(draw.mesh.get_instance_id())
		# Translation and index rebasing must stay local to this draw.
		var arrays = cached.duplicate() if cached != null else draw.mesh.surface_get_arrays(0)
		if not arrays[Mesh.ARRAY_INDEX] is PackedInt32Array or arrays[Mesh.ARRAY_INDEX].is_empty():
			return null
		for slot in range(Mesh.ARRAY_MAX):
			if (
				(
					slot
					not in [
						Mesh.ARRAY_VERTEX,
						Mesh.ARRAY_NORMAL,
						Mesh.ARRAY_TANGENT,
						Mesh.ARRAY_COLOR,
						Mesh.ARRAY_TEX_UV,
						Mesh.ARRAY_TEX_UV2,
						Mesh.ARRAY_INDEX
					]
				)
				and arrays[slot] != null
			):
				return null
		var shift = Transform3D(Basis.IDENTITY, draw.position - origin)
		arrays[Mesh.ARRAY_VERTEX] = shift * arrays[Mesh.ARRAY_VERTEX]
		if merged.is_empty():
			merged = arrays
			continue
		var offset = merged[Mesh.ARRAY_VERTEX].size()
		var indices = arrays[Mesh.ARRAY_INDEX]
		for j in indices.size():
			indices[j] += offset
		arrays[Mesh.ARRAY_INDEX] = indices
		for slot in Mesh.ARRAY_MAX:
			if typeof(merged[slot]) != typeof(arrays[slot]):
				return null
			if arrays[slot] != null:
				merged[slot].append_array(arrays[slot])
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, merged)
	return mesh
