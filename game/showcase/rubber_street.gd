extends MeshInstance3D
## Two continuous pavement drawings share a tessellated asphalt patch over
## the original carriageway. The feet and the road use the same compression timing.
const RADIUS := 3.6
const SIDE := 49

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
			uv.append(Vector2(p.x, p.z) * 0.55)
			if z < SIDE - 1 and x < SIDE - 1:
				indices.append_array(PackedInt32Array([i, i+1, i+SIDE, i+1, i+SIDE+1, i+SIDE]))
	rest[Mesh.ARRAY_TEX_UV] = uv
	rest[Mesh.ARRAY_INDEX] = indices
	road.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rest, [catch_shape, rim])
	var paving := MatLib.get_mat("asphalt", Color(0.73, 0.72, 0.68)).duplicate() as StandardMaterial3D
	paving.uv1_triplanar = false
	paving.normal_scale = 0.35
	road.surface_set_material(0, SurfacePass.weather_surface(paving, {}))
	var markings := ShaderMaterial.new()
	markings.shader = preload("res://showcase/road_markings.gdshader")
	material_overlay = markings
	mesh = road
	custom_aabb = AABB(Vector3(-RADIUS, -0.25, -RADIUS), Vector3(2*RADIUS, 1.6, 2*RADIUS))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _shape(drawing: int) -> Array:
	var position_array := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangent := PackedFloat32Array()
	for row in SIDE:
		var z := lerpf(-RADIUS, RADIUS, float(row) / (SIDE - 1))
		for col in SIDE:
			var x := lerpf(-RADIUS, RADIUS, float(col) / (SIDE - 1))
			var dx := (_height(x+0.01,z,drawing) - _height(x-0.01,z,drawing)) / 0.02
			var dz := (_height(x,z+0.01,drawing) - _height(x,z-0.01,drawing)) / 0.02
			position_array.append(Vector3(x, _height(x,z,drawing), z))
			normals.append(Vector3(-dx, 1.0, -dz).normalized())
			var u := Vector3(1, dx, 0).normalized()
			tangent.append_array(PackedFloat32Array([u.x, u.y, u.z, -1.0]))
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = position_array
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_TANGENT] = tangent
	return surface

func _height(x: float, z: float, drawing: int) -> float:
	var radius := Vector2(x, z).length() / RADIUS
	# Let every outer triangle disappear into the existing carriageway.
	var feather := 1.0 - smoothstep(0.80, 1.0, radius)
	var height := lerpf(-0.065, 0.025, feather)
	if drawing == 1:
		height += 0.86 * exp(-5.0 * radius * radius) * feather
	elif drawing == 2:
		height += 1.06 * exp(-32.0 * pow(radius - 0.54, 2.0)) * feather
	return height
