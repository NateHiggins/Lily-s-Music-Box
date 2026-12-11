extends MeshInstance3D
## The original street meshes bend in place. Only the paint and iron are an overlay.
const RADIUS := 4.3
const SIDE := 49
const DEPTH := 1.52
const CREST := 0.36
var _native: Array[Dictionary] = []

func _ready() -> void:
	name = "SpringAsphalt"
	var road := ArrayMesh.new()
	road.add_blend_shape(&"Catch")
	road.add_blend_shape(&"Rim")
	road.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var rest := _shape(0)
	var catch_shape := _shape(1)
	var rim := _shape(2)
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for z in SIDE:
		for x in SIDE:
			var i := z * SIDE + x
			var p: Vector3 = rest[Mesh.ARRAY_VERTEX][i]
			uv.append(Vector2(p.x, p.z) * 1.65)
			if z < SIDE - 1 and x < SIDE - 1:
				indices.append_array(PackedInt32Array([i, i+1, i+SIDE, i+1, i+SIDE+1, i+SIDE]))
	rest[Mesh.ARRAY_TEX_UV] = uv
	rest[Mesh.ARRAY_INDEX] = indices
	road.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rest, [catch_shape, rim])
	var markings := ShaderMaterial.new()
	markings.shader = preload("res://showcase/road_markings.gdshader")
	material_override = markings
	mesh = road
	custom_aabb = AABB(Vector3(-RADIUS, -DEPTH - 0.1, -RADIUS), Vector3(2*RADIUS, DEPTH + CREST + 0.3, 2*RADIUS))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _shape(drawing: int) -> Array:
	var position_array := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangent := PackedFloat32Array()
	for row in SIDE:
		var z := lerpf(-RADIUS, RADIUS, float(row) / (SIDE - 1))
		for col in SIDE:
			var x := lerpf(-RADIUS, RADIUS, float(col) / (SIDE - 1))
			var dx := (Tessellation._height(x+0.01,z,drawing) - Tessellation._height(x-0.01,z,drawing)) / 0.02
			var dz := (Tessellation._height(x,z+0.01,drawing) - Tessellation._height(x,z-0.01,drawing)) / 0.02
			position_array.append(Vector3(x, 0.018 + Tessellation._height(x,z,drawing), z))
			normals.append(Vector3(-dx, 1.0, -dz).normalized())
			var u := Vector3(1, dx, 0).normalized()
			tangent.append_array(PackedFloat32Array([u.x, u.y, u.z, -1.0]))
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = position_array
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_TANGENT] = tangent
	return surface

# The authored grade comprises overlapping near-road, terrain and frontage
# surfaces. Retain each owner's transform, UV seams, weather material and
# vertex attributes. Subdivide only source triangles touched by the fall.
# Reusing their vertices removes the artificial border of a replacement disc.
func open_carriageway() -> void:
	var reach := Vector3(RADIUS, DEPTH + .25, RADIUS)
	var box := AABB(global_position - reach, Vector3(RADIUS * 2., DEPTH + .55, RADIUS * 2.))
	for id in RenderingServer.instances_cull_aabb(box, get_world_3d().scenario):
		var draw := instance_from_id(id) as MeshInstance3D
		if draw == null or draw == self or draw.mesh == null or not draw.is_visible_in_tree():
			continue
		var owner_path := str(draw.get_path()).to_lower()
		if not ("ground" in owner_path or "street" in owner_path or "paving" in owner_path or "pavement" in owner_path):
			continue
		if "traffic" in owner_path or "vehicle" in owner_path or "tram" in owner_path or "lamp" in owner_path:
			continue
		_prepare_owner(draw)
	print("SHOWCASE STREET bending native carriageway meshes ", _native.size())

func _prepare_owner(draw: MeshInstance3D) -> void:
	var original := draw.mesh as ArrayMesh
	if original == null or original.get_surface_count() != 1 or original.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		return
	var stock := original.surface_get_arrays(0)
	if stock[Mesh.ARRAY_NORMAL] == null:
		return
	var source_points: PackedVector3Array = stock[Mesh.ARRAY_VERTEX]
	var source_ids := PackedInt32Array()
	if stock[Mesh.ARRAY_INDEX] != null:
		source_ids = stock[Mesh.ARRAY_INDEX]
	var refined := Tessellation.new()
	refined.pose = global_transform.affine_inverse() * draw.global_transform
	refined.attributes = stock
	for pt: Vector3 in source_points:
		refined.positions.append(refined.pose * pt)
	var count := source_points.size() if source_ids.is_empty() else source_ids.size()
	for i in range(0, count, 3):
		var j := i if source_ids.is_empty() else source_ids[i]
		var k := i + 1 if source_ids.is_empty() else source_ids[i + 1]
		var l := i + 2 if source_ids.is_empty() else source_ids[i + 2]
		refined.split(j, k, l)
	if not refined.affected:
		return
	stock[Mesh.ARRAY_INDEX] = refined.indices
	var bend := ArrayMesh.new()
	bend.add_blend_shape(&"Compression")
	bend.add_blend_shape(&"Rebound")
	bend.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	bend.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, stock, [refined.posture(1), refined.posture(2)])
	bend.surface_set_material(0, original.surface_get_material(0))
	var layer := draw.get_surface_override_material(0)
	_native.append({"draw": draw, "mesh": original, "layer": layer})
	draw.mesh = bend
	draw.set_surface_override_material(0, layer)

class Tessellation:
	static func _height(x: float, z: float, drawing: int) -> float:
		if drawing == 0:
			return 0.0
		var radius := Vector2(x, z).length() / RADIUS
		if radius >= 1.0:
			return 0.0
		var dip := pow(1.0 - radius * radius, 4.0)
		# The narrow uplift runs outward from the hollow to the outer paint.
		if drawing == 1:
			return -DEPTH * dip + .13 * exp(-pow((radius - .59) / .105, 2.0))
		return CREST * dip + .10 * exp(-pow((radius - .80) / .075, 2.0))

	var pose: Transform3D
	var attributes: Array
	var positions := PackedVector3Array()
	var indices := PackedInt32Array()
	var midpoints: Dictionary = {}
	var affected := false

	func split(i: int, j: int, k: int) -> void:
		var u := positions[i]
		var v := positions[j]
		var w := positions[k]
		var lo := u.min(v).min(w)
		var hi := u.max(v).max(w)
		if hi.y >= -DEPTH - .25 and lo.y <= .28 and lo.x <= RADIUS and hi.x >= -RADIUS and lo.z <= RADIUS and hi.z >= -RADIUS:
			affected = true
			var uv := u.distance_squared_to(v)
			var vw := v.distance_squared_to(w)
			var wu := w.distance_squared_to(u)
			if maxf(uv, maxf(vw, wu)) > .095:
				if vw > uv and vw >= wu:
					var m := midpoint(j, k)
					split(j, m, i)
					split(m, k, i)
				elif wu > uv:
					var m := midpoint(k, i)
					split(k, m, j)
					split(m, i, j)
				else:
					var m := midpoint(i, j)
					split(i, m, k)
					split(m, j, k)
				return
		indices.append(i)
		indices.append(j)
		indices.append(k)

	func midpoint(i: int, j: int) -> int:
		var key := Vector2i(mini(i, j), maxi(i, j))
		if midpoints.has(key):
			return midpoints[key]
		var n := positions.size()
		positions.append((positions[i] + positions[j]) * .5)
		for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
			if attributes[slot] != null and attributes[slot].size() > 0:
				attributes[slot].append(attributes[slot][i].lerp(attributes[slot][j], .5))
		if attributes[Mesh.ARRAY_TANGENT] != null:
			for t in 4:
				attributes[Mesh.ARRAY_TANGENT].append((attributes[Mesh.ARRAY_TANGENT][i*4+t] + attributes[Mesh.ARRAY_TANGENT][j*4+t]) * .5)
		midpoints[key] = n
		return n

	func posture(drawing: int) -> Array:
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		var vertices: PackedVector3Array = attributes[Mesh.ARRAY_VERTEX].duplicate()
		var normals: PackedVector3Array = attributes[Mesh.ARRAY_NORMAL].duplicate()
		var inverse := pose.basis.inverse()
		for i in positions.size():
			var pt := positions[i]
			if Vector2(pt.x, pt.z).length_squared() >= RADIUS * RADIUS:
				continue
			var y := _height(pt.x, pt.z, drawing)
			var dx := (_height(pt.x + .01, pt.z, drawing) - _height(pt.x - .01, pt.z, drawing)) / .02
			var dz := (_height(pt.x, pt.z + .01, drawing) - _height(pt.x, pt.z - .01, drawing)) / .02
			vertices[i] += inverse.y * y
			var normal := inverse.transposed() * normals[i]
			normal = Vector3(normal.x - normal.y*dx, normal.y, normal.z - normal.y*dz)
			normals[i] = (pose.basis.transposed() * normal).normalized()
		shape[Mesh.ARRAY_VERTEX] = vertices
		shape[Mesh.ARRAY_NORMAL] = normals
		shape[Mesh.ARRAY_TANGENT] = attributes[Mesh.ARRAY_TANGENT]
		return shape

func drive(dent: float, crest: float) -> void:
	set_blend_shape_value(0, dent)
	set_blend_shape_value(1, crest)
	for record: Dictionary in _native:
		if not is_instance_valid(record.draw):
			continue
		var draw: MeshInstance3D = record.draw
		draw.set_blend_shape_value(0, dent)
		draw.set_blend_shape_value(1, crest)

func restore_carriageway() -> void:
	drive(0., 0.)
	for record: Dictionary in _native:
		if not is_instance_valid(record.draw):
			continue
		var draw: MeshInstance3D = record.draw
		draw.mesh = record.mesh
		draw.set_surface_override_material(0, record.layer)
	_native.clear()

func _exit_tree() -> void:
	if not _native.is_empty():
		restore_carriageway()
