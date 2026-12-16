extends Node3D
## The show's measured standing profiles, foot contacts and seat transfers use
## the validated base wardrobe. Bind the new panels to those same skin binds.
## Keep the original panels as the source of truth for seated/standing changes.
const SILK = preload("res://showcase/stage_silk.gdshader")
const PALETTES = {
	"adela_voss": ["86132c", "bd3143", "220c1a", "efbf72", "ff364b", "ce334a", "ffeacb",
		"b78671", "380919"],
	"lily": ["006065", "08a498", "061d2d", "bbdfe9", "27ffe0", "129a97", "edfefa", "c38e6d", "022a30"],
	"stacy": ["692577", "c45298", "26102e", "f4b69a", "f77fcc", "a443ae", "fff0ea",
		"c99582", "340d38"],
}
const PATTERNS = [
	"p_top_DressTop", "p_top_DressSkirt", "p_top_seated_DressSkirt", "p_feet_Shoes"
]
const PIECES = ["Bodice", "Skirt", "Seated", "Pumps"]
var originals := {}


static func apply(actor: Node3D) -> void:
	if ProjectSettings.get_setting("application/run/main_scene") != "res://showcase/v4.tscn":
		return
	var id := str(actor.get("person_id"))
	if id not in PALETTES or "p_top" not in actor.worn_parts():
		return
	if actor.has_node("Midnight"):
		return
	var gown = new()
	gown.name = "Midnight"
	actor.add_child(gown)
	if not gown.fit(actor.skeleton, id):
		push_warning("Stage kept the house costume for " + id)
		retire(actor)


static func retire(actor: Node) -> void:
	var gown = actor.get_node_or_null("Midnight")
	if not gown:
		return
	for draw in gown.originals:
		if is_instance_valid(draw):
			draw.layers = gown.originals[draw]
	actor.remove_child(gown)
	gown.queue_free()


func fit(rig: Skeleton3D, id: String) -> bool:
	var file := FileAccess.open("res://showcase/midnight_%s.stage" % id, FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii() != "CUT2":
		return false
	var names := file.get_buffer(file.get_32()).get_string_from_utf8().split(",")
	var finishes := {}
	for index in PIECES.size():
		var source := rig.get_node_or_null(PATTERNS[index]) as MeshInstance3D
		if not source or not source.skin:
			return false
		var slots := _bindings(names, source.skin, rig)
		if slots.is_empty():
			return false
		var shape := _panel(file, slots, id, finishes)
		if not shape:
			return false
		var part := MeshInstance3D.new()
		part.name = PIECES[index]
		add_child(part)
		part.skeleton = part.get_path_to(rig)
		part.skin = source.skin
		part.layers = source.layers
		part.cast_shadow = source.cast_shadow
		part.extra_cull_margin = .75
		part.mesh = shape
		part.visible = source.visible
		source.visibility_changed.connect(_drape.bind(source, part))
	if file.get_position() != file.get_length():
		return false
	# Draw only the fitted layer. The underlying contract still checks the
	# untouched imported materials when a performer gets changed after a set.
	for draw: MeshInstance3D in rig.find_children("p_*", "MeshInstance3D", false, false):
		if not (draw.name.begins_with("p_top_") or draw.name.begins_with("p_feet_")):
			continue
		originals[draw] = draw.layers
		draw.layers = 0
	return true


func _drape(source: MeshInstance3D, part: MeshInstance3D) -> void:
	part.visible = source.visible


func _bindings(names: PackedStringArray, skin: Skin, rig: Skeleton3D) -> PackedInt32Array:
	if names.size() != 76:
		return PackedInt32Array()
	var slots := {}
	for i in skin.get_bind_count():
		var key := str(skin.get_bind_name(i))
		if key.is_empty():
			key = str(rig.get_bone_name(skin.get_bind_bone(i)))
		slots[key] = i
	var remap := PackedInt32Array()
	for key in names:
		if key not in slots:
			push_warning("Missing stage bind " + key)
			return PackedInt32Array()
		remap.append(slots[key])
	return remap


func _panel(file: FileAccess, slots: PackedInt32Array, id: String,
		finishes: Dictionary) -> ArrayMesh:
	var count := file.get_32()
	if count < 1 or count > 9:
		return null
	var ordered := true
	for j in slots.size():
		if slots[j] != j:
			ordered = false
	var shape := ArrayMesh.new()
	for s in count:
		var style := file.get_32()
		var n := file.get_32()
		var ni := file.get_32()
		if style > 8 or n < 3 or ni < 3 or ni % 3 != 0:
			return null
		if n * 72 + ni * 4 > file.get_length() - file.get_position():
			return null
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = file.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = file.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = file.get_buffer(n * 8).to_vector2_array()
		a[Mesh.ARRAY_TEX_UV2] = file.get_buffer(n * 8).to_vector2_array()
		var joints := file.get_buffer(n * 16).to_int32_array()
		if not ordered:
			for k in joints.size():
				joints[k] = slots[joints[k]]
		a[Mesh.ARRAY_BONES] = joints
		a[Mesh.ARRAY_WEIGHTS] = file.get_buffer(n * 16).to_float32_array()
		a[Mesh.ARRAY_INDEX] = file.get_buffer(ni * 4).to_int32_array()
		shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		if not finishes.has(style):
			var silk := ShaderMaterial.new()
			silk.shader = SILK
			silk.set_shader_parameter("dye", Color(PALETTES[id][style]))
			silk.set_shader_parameter("thread", Color(PALETTES[id][3]))
			silk.set_shader_parameter("finish", style)
			silk.set_shader_parameter("design", PALETTES.keys().find(id))
			finishes[style] = silk
		shape.surface_set_material(s, finishes[style])
	return shape
