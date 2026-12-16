extends Node3D
## The customer's side of Radio Service. Buttons, contacts and the moving
## needle live here. Programme, ownership and timing belong to the operator.
const Joinery = preload("res://showcase/shop_backdrops.gd")
const LETTERS = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const POS = Vector3(18.96, 0., 53.68)
const LEGENDS = ["LISTEN", "CUE", "CANCEL"]
const KEY_COLORS = [Color("ffe2a9"), Color("3ac4af"), Color("bd424a")]
const HONEY = Color("ffb34f")
const MINT = Color("75ffe4")
const STROKE = .036

var targets: Array[Vector3] = []
var keys: Array[MeshInstance3D] = []
var needle := Node3D.new()
var title_label: Label3D
var detail_label: Label3D
var beat := -1
var pressed := -1
var highlight := -1
var lit := false
var pilot: StandardMaterial3D
var valves: StandardMaterial3D
var _swing: Tween
var _kit
var _paint := {}


func install(shops, _demo) -> void:
	if title_label:
		return
	name = "WornStudio"
	shops.add_child(self)
	position = POS
	rotation.y = PI
	_kit = Joinery.new()
	add_child(_kit)
	_casework()
	_dial()
	_keyboard()
	# Merge the fixed parts by finish, keeping only the three switches,
	# moving coil and printed legends separate.
	_kit._bake()
	for draw: MeshInstance3D in _kit.get_children():
		var finish := str(draw.name).trim_prefix("Backdrops_")
		var mat := _stock(finish)
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		draw.material_override = mat
		draw.visibility_range_end = 13.
		if finish == "pilot":
			pilot = mat
		elif finish == "valve":
			valves = mat
	_kit.add_child(_kit.guards)
	var guard := CollisionShape3D.new()
	guard.shape = BoxShape3D.new()
	guard.shape.size = Vector3(1.30, 2.20, .327)
	guard.position = Vector3(0, 1.10, .165)
	_kit.guards.add_child(guard)
	_paint.clear()
	needle.rotation.z = .94
	display("WORN", "RADIO SERVICE", -1, -1, false)


func _stock(finish: String) -> StandardMaterial3D:
	var glow := finish in ["valve", "pilot", "dial"]
	var key := "milk_glass" if glow else finish
	var mat := MatLib.get_mat(key).duplicate() as StandardMaterial3D
	mat.uv1_triplanar = false
	mat.normal_scale = .15
	mat.emission_enabled = true
	if glow:
		mat.emission = MINT if finish == "pilot" else HONEY
		mat.emission_energy_multiplier = .55 if finish == "dial" else .13
	else:
		# A little reflected spill from the station lamps in the dark shop.
		mat.emission = Color("fd9557") if key == "brass" else Color("914434")
		mat.emission_energy_multiplier = .18 if key == "brass" else .054
	return mat


# Reuse the arcade joinery batcher. The ordinary primitive atlas stretches
# across long trim. Retile the generated face charts in metres before baking.
func _metric(mesh: PrimitiveMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normal: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	for i in points.size():
		var p := points[i]
		var t := Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
		var v := normal[i].cross(t) * tangents[i * 4 + 3]
		if mesh is CylinderMesh and absf(normal[i].y) < .5:
			uv[i] = Vector2(uv[i].x * TAU * (mesh as CylinderMesh).top_radius, p.dot(v))
		else:
			uv[i] = Vector2(p.dot(t), p.dot(v))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


func _finish(id: String) -> Material:
	if not _paint.has(id):
		_paint[id] = _kit._tone(Color.WHITE, id)
	return _paint[id]


func _bar(x, y, z, w, h, d, id, turn := 0.):
	var piece = _kit._box(_kit, Vector3(x, y, z), Vector3(w, h, d), _finish(id))
	piece.mesh = _metric(piece.mesh)
	piece.rotation.z = turn


func _round(x, y, z, radius, height, id, front := false):
	var piece = _kit._drum(_kit, Vector3(x, y, z), radius, height, _finish(id))
	piece.mesh = _metric(piece.mesh)
	if front:
		piece.rotation.x = PI * .5


func _casework():
	# Stepped cornice, raised plinth, quartered stiles and louvred grille.
	_bar(0, 1.08, .112, 1.253, 2.09, .22, "wood_dark")
	for edge in [
		[.052, 1.32, .104, .33, "bakelite_black"],
		[.12, 1.30, .03, .317, "brass"],
		[.168, 1.27, .064, .302, "wood_dark"],
		[1.049, 1.308, .082, .34, "wood_dark"],
		[1.092, 1.313, .011, .346, "brass"],
		[1.561, 1.27, .016, .31, "brass"],
		[2.114, 1.31, .059, .31, "wood_dark"],
		[2.154, 1.27, .021, .294, "brass"],
		[2.181, 1.188, .035, .278, "bakelite_black"],
		[2.211, 1.073, .029, .256, "wood_dark"]
	]:
		_bar(0, edge[0], edge[3] * .5, edge[1], edge[2], edge[3], edge[4])
	_bar(0, .604, .23, 1.002, .793, .025, "brass")
	_bar(0, .604, .248, .985, .771, .018, "brass_mesh")
	for i in range(-8, 9):
		var h := .648 - .046 * absf(i)
		_bar(i * .052, .592, .267, .028, .732, .026, "bakelite_black")
		_bar(i * .052, .597, .283, .009, h, .01, "brass")
	for s in [-1., 1.]:
		_bar(s * .561, .61, .253, .096, .814, .077, "wood_dark")
		for i in 3:
			_bar(s * (.536 + .025 * i), .608, .294, .008, .72, .009, "brass")
		# Twin octal valves behind the two fluted brass guards.
		for j in 2:
			var x: float = s * (.361 + .12 * j)
			_round(x, 1.606, .254, .056, .071, "bakelite_black")
			_round(x, 1.65, .254, .05, .022, "brass")
			_round(x, 1.749, .254, .041, .178, "valve")
			for k in 3:
				_round(x, 1.698 + k * .043, .254, .042, .007, "brass")
			_round(x, 1.852, .254, .044, .028, "brass")
			_round(x, 1.882, .254, .018, .034, "bakelite_black")
		for k in 3:
			_bar(s * .423, 1.957 + k * .041, .257, .196 + .059 * k, .018, .04, "brass")
		_bar(s * .584, 1.825, .253, .033, .5, .052, "brass")
	_bar(0, 1.992, .246, .576, .179, .05, "brass")
	_bar(0, 1.992, .276, .553, .154, .018, "bakelite_black")
	_print(self, "W O R N", Vector3(0, 1.992, .289), .481, .13, Color("ffe4a4"))


func _dial():
	# A moving coil with twenty-four engraved divisions. Two sectors light
	# independently of the warm dial face when the operator takes the air.
	_bar(0, 1.732, .238, .562, .322, .039, "brass")
	_bar(0, 1.732, .267, .544, .304, .021, "bakelite_black")
	_bar(0, 1.732, .282, .517, .274, .018, "dial")
	for i in range(-12, 13):
		var a := i * .085
		var key := i % 3 == 0
		var radius := .228 if key else .239
		_bar(
			-sin(a) * radius,
			1.615 + cos(a) * radius,
			.295,
			.007 if key else .004,
			.041 if key else .018,
			.005,
			"bakelite_black",
			a
		)
	for i in [-1, 1]:
		_bar(i * .176, 1.642, .296, .113, .028, .006, "pilot")
	add_child(needle)
	needle.position = Vector3(0, 1.615, .30)
	var ink := _stock("porcelain")
	ink.albedo_color = Color("8d1227")
	var pin = _kit._box(needle, Vector3.UP * .126, Vector3(.011, .243, .008), ink)
	pin.mesh = _metric(pin.mesh)
	pin.visibility_range_end = 10.
	_round(0, 1.615, .306, .029, .026, "brass", true)
	_round(0, 1.615, .321, .017, .008, "bakelite_black", true)


func _keyboard():
	_bar(0, 1.317, .264, 1.24, .452, .097, "wood_dark")
	_bar(0, 1.451, .317, 1.123, .189, .015, "brass")
	_bar(0, 1.451, .328, 1.107, .17, .011, "bakelite_black")
	title_label = _print(self, "", Vector3(0, 1.49, .337), 1., .078, MINT)
	detail_label = _print(self, "", Vector3(0, 1.410, .337), 1., .056, Color("ffe0a5"))
	for i in 3:
		var x := (i - 1) * .375
		var at := Vector3(x, 1.22, .38)
		targets.append(at)
		_bar(x, 1.22, .318, .344, .182, .018, "brass")
		_bar(x, 1.22, .327, .328, .166, .014, "bakelite_black")
		var mat := _stock("porcelain")
		mat.albedo_color = KEY_COLORS[i]
		mat.emission = KEY_COLORS[i]
		mat.emission_energy_multiplier = .26
		var button = _kit._box(self, at, Vector3(.299, .134, .06), mat)
		button.name = LEGENDS[i].capitalize()
		button.mesh = _metric(button.mesh)
		button.position.z -= .03
		button.visibility_range_end = 12.
		keys.append(button)
		var color := Color("301d24") if i != 2 else Color("fff6d5")
		_print(button, LEGENDS[i], Vector3(0, 0, .032), .253, .062, color)


func _fit(label: Label3D, words: String, width: float, height: float):
	if label.text == words:
		return
	label.text = words
	var size := LETTERS.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size)
	label.pixel_size = minf(width / maxf(1., size.x), height / label.font_size)


func _print(parent, words, at, width, height, tint) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.font = LETTERS
	label.font_size = 72
	label.outline_size = 0
	label.modulate = tint
	label.visibility_range_end = 11.
	parent.add_child(label)
	_fit(label, words, width, height)
	return label


func focus_key(index: int):
	if index == highlight:
		return
	highlight = index
	for i in keys.size():
		keys[i].material_override.emission_energy_multiplier = .93 if i == index else .26


func display(title: String, detail: String, step: int, down: int, on_air: bool) -> void:
	_fit(title_label, title, 1.034, .073)
	_fit(detail_label, detail, 1.026, .052)
	if down != pressed:
		for i in keys.size():
			keys[i].position.z = targets[i].z - .03 - (STROKE if down == i else 0.)
		pressed = down
	if step == beat and lit == on_air:
		return
	lit = on_air
	beat = step
	var pulse: float = 0. if beat < 0 else [1., .46, .74, .34, .91, .54, .81, .31][beat % 8]
	pilot.emission_energy_multiplier = 1.65 if lit else .05
	valves.emission_energy_multiplier = (.61 if lit else .15) + float(pulse) * .57
	if _swing:
		_swing.kill()
	_swing = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_swing.tween_property(needle, "rotation:z", .94 - 1.86 * float(pulse), .11)
