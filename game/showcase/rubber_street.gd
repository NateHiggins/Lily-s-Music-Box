extends MeshInstance3D
## Two continuous pavement drawings share a tessellated asphalt patch over
## the original carriageway. The feet and the road use the same compression timing.
const RADIUS := 3.6
const SIDE := 49
const DEPTH := 1.12
const CREST := 0.36
const CUT_RADIUS := 3.22
var _native: Array[Dictionary] = []
var _cut_materials: Dictionary = {}
var _cut_shaders: Dictionary = {}
var _markings: ShaderMaterial
var _matched_road := false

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
	var paving := MatLib.get_mat("asphalt", Color(0.73, 0.72, 0.68)).duplicate() as StandardMaterial3D
	paving.uv1_triplanar = false
	paving.normal_scale = 0.35
	road.surface_set_material(0, SurfacePass.weather_surface(paving, {}))
	_markings = ShaderMaterial.new()
	_markings.shader = preload("res://showcase/road_markings.gdshader")
	material_overlay = _markings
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
	# The rim is pinned at the native road elevation. Only the outer seam
	# feathers beneath stock outside the circular opening.
	var falloff := pow(maxf(0.0, 1.0 - radius * radius), 3.0)
	var base := 0.023 - 0.085 * smoothstep(0.93, 1.0, radius)
	if drawing == 1:
		return base - DEPTH * falloff
	if drawing == 2:
		return base + CREST * falloff
	return base

func open_carriageway() -> void:
	# Query the renderer's spatial index for just the road occupying the
	# spring footprint. An instance-local cut leaves its original material
	# and native collision intact elsewhere, including vehicles crossing it.
	var low := global_position - Vector3(CUT_RADIUS, DEPTH + 0.2, CUT_RADIUS)
	var area := AABB(low, Vector3(2*CUT_RADIUS, DEPTH + 0.48, 2*CUT_RADIUS))
	for id in RenderingServer.instances_cull_aabb(area, get_world_3d().scenario):
		var draw := instance_from_id(id) as MeshInstance3D
		if draw == null or draw == self or draw.mesh == null or not draw.is_visible_in_tree():
			continue
		var path := str(draw.get_path()).to_lower()
		if not ("ground" in path or "street" in path or "paving" in path or "pavement" in path):
			continue
		if "traffic" in path or "vehicle" in path or "tram" in path or "lamp" in path:
			continue
		var count := draw.mesh.get_surface_count()
		if not _matched_road and count > 0 and draw.has_meta("v2_city_streets") and str(draw.name).ends_with("__road"):
			var pavement := draw.get_active_material(0)
			if pavement != null:
				# Preserve the original road finish across the replacement seam.
				(mesh as ArrayMesh).surface_set_material(0, pavement)
				_matched_road = true
		var cuts: Array[Material] = []
		var originals: Array[Material] = []
		for i in count:
			var mask := _cut_material(draw.get_active_material(i))
			if mask == null:
				break
			cuts.append(mask)
			originals.append(draw.get_surface_override_material(i))
		if count == 0 or cuts.size() != count:
			continue
		_native.append({"draw": draw, "override": draw.material_override, "surfaces": originals})
		draw.material_override = null
		for i in count:
			draw.set_surface_override_material(i, cuts[i])
	print("SHOWCASE STREET native cut surfaces ", _native.size(), " matching road finish ", _matched_road)

func _cut_material(source: Material) -> ShaderMaterial:
	if source == null:
		return null
	if _cut_materials.has(source):
		return _cut_materials[source] as ShaderMaterial
	var stock := source as ShaderMaterial
	if stock == null and source is BaseMaterial3D:
		stock = SurfacePass.surface_for(source, {"uv_mode": 0, "relief_mul": 0.0})
	if stock == null or stock.shader == null:
		return null
	var original := stock.shader
	if not _cut_shaders.has(original):
		var fragment := RegEx.new()
		fragment.compile("void\\s+fragment\\s*\\(\\s*\\)\\s*\\{")
		var matched := fragment.search(original.code)
		if matched == null:
			return null
		var scoped := Shader.new()
		var cut := "uniform vec3 exhibit_catch_origin;\n" + matched.get_string() + "\n"
		cut += "vec3 exhibit_at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - exhibit_catch_origin;\n"
		cut += "if (length(exhibit_at.xz) < %s && exhibit_at.y > -1.44 && exhibit_at.y < 0.25) { discard; }\n" % CUT_RADIUS
		scoped.code = original.code.left(matched.get_start()) + cut + original.code.substr(matched.get_end())
		_cut_shaders[original] = scoped
	var masked := stock.duplicate() as ShaderMaterial
	masked.shader = _cut_shaders[original]
	for item in original.get_shader_uniform_list():
		var key: StringName = item.name
		var value: Variant = stock.get_shader_parameter(key)
		if value != null:
			masked.set_shader_parameter(key, value)
	masked.set_shader_parameter("exhibit_catch_origin", global_position)
	_cut_materials[source] = masked
	return masked

func restore_carriageway() -> void:
	set_blend_shape_value(0, 0.0)
	set_blend_shape_value(1, 0.0)
	_restore_materials()
	# Leave the worn paint and iron on the flat native asphalt. No coloured
	# disc or replacement road remains beneath walkers.
	material_overlay = null
	material_override = _markings

func _restore_materials() -> void:
	for record: Dictionary in _native:
		var draw := record.draw as MeshInstance3D
		if not is_instance_valid(draw):
			continue
		for index in record.surfaces.size():
			draw.set_surface_override_material(index, record.surfaces[index])
		draw.material_override = record.override
	_native.clear()
	_cut_materials.clear()
	_cut_shaders.clear()

func _exit_tree() -> void:
	_restore_materials()
