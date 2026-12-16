extends RefCounted
## A four-place payroll tram in lacquer, brass and coloured glass. Millimetres,
## facing +Z. Static trim reuses the arcade's Blender castings in small batches.
const Ink = preload("res://showcase/relevo_cast.gd")
const SEATS = [-315, -105, 105, 315]
const ENAMEL = ["rose", "mint", "lamp", "azure"]
const CONTROL_Y = .956
var sticks = []
var buttons = []
var jumps = []
var specials = []
var _batches = {}
var _works
var _box
var _paint


func build(works, box: Node3D, screen: Texture2D) -> void:
	_works = works
	_box = box
	_paint = works.finishes.duplicate()
	for i in 4:
		var mat = _paint.lamp.duplicate()
		mat.albedo_color = Ink.DYES[i]
		mat.emission = Ink.DYES[i]
		mat.emission_energy_multiplier = .68
		_paint[ENAMEL[i]] = mat
	_plinth()
	_display(screen)
	_crown()
	for i in 4:
		_console(i)
	_flush()
	_works = null
	_box = null
	_paint = null


func _flush():
	for tone in _batches:
		var instances = MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = _works.library.Tile[0][0]
		instances.instance_count = _batches[tone].size()
		for i in instances.instance_count:
			instances.set_instance_transform(i, _batches[tone][i])
		var panel = MultiMeshInstance3D.new()
		panel.name = "Veneer_" + tone
		panel.multimesh = instances
		panel.material_override = _paint[tone]
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_box.add_child(panel)
	_batches.clear()


func _panel(tone, x, y, z, w, h, d, angle = 0.):
	if not _batches.has(tone):
		_batches[tone] = []
	var frame = Basis(Vector3.BACK, angle).scaled_local(Vector3(w, h, d) * .1)
	_batches[tone].append(Transform3D(frame, Vector3(x, y, z) * .001))


func _strip(tone, a, b, z, w, d):
	var mid = (a + b) * .5
	_panel(tone, mid.x, mid.y, z, a.distance_to(b), w, d, (b - a).angle())


func _casting(key, family, pos, size, exchange = {}):
	var joint = Node3D.new()
	joint.name = key
	_box.add_child(joint)
	joint.position = pos * .001
	for part in _works.library[family]:
		var skin = MeshInstance3D.new()
		skin.mesh = part[0]
		skin.material_override = exchange.get(part[1], part[1])
		skin.scale = size
		skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		joint.add_child(skin)
	return joint


func _caption(text, x, y, z, height, width, color):
	var sign = Label3D.new()
	sign.font = Ink.FACE
	sign.font_size = 80
	sign.text = text
	sign.outline_size = 5
	sign.outline_modulate = Ink.INK
	sign.modulate = color
	var length = sign.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 80).x
	sign.pixel_size = minf(height / 80., width / length) * .001
	sign.position = Vector3(x, y, z) * .001
	_box.add_child(sign)


func _plinth():
	_panel("ink", 0, 43, 0, 916, 86, 606)
	_panel("gold", 0, 89, 0, 906, 16, 596)
	_panel("oak", 0, 498, 0, 864, 815, 546)
	_panel("plum", 0, 498, 271, 772, 753, 34)
	_panel("ink", 0, 500, 290, 657, 709, 16)
	for side in [-1, 1]:
		_panel("gold", side * 388, 500, 271, 25, 811, 59)
		_panel("jade", side * 349, 497, 292, 31, 743, 19)
		for i in 4:
			_strip("gold", Vector2(side * 18, 201 + 69 * i),
				Vector2(side * 311, 322 + 69 * i), 303, 10, 10)
		for i in 3:
			_strip("gold", Vector2(side * 71, 556 + 43 * i),
				Vector2(side * (211 + i * 44), 591 + 60 * i), 308, 18, 17)
		_casting("Wheel", "Cam", Vector3(side * 227, 451, 312), Vector3(1.6, 1.6, 1.))
		_panel("gold", side * 228, 796, 302, 119, 74, 13)
		_panel("ink", side * 228, 796, 312, 84, 12, 9)
	# Three-dimensional brass wrestling mask on the coin door.
	_casting("Medallion", "Cap", Vector3(0, 581, 308), Vector3(3., 3., 1.8),
		{_works.finishes.lamp: _paint.red})
	for side in [-1, 1]:
		_panel("ink", side * 46, 597, 341, 77, 32, 9, side * .34)
		_panel("ivory", side * 46, 593, 348, 47, 13, 8, side * .34)
	_panel("gold", 0, 549, 345, 29, 29, 8, PI * .25)
	_panel("ink", 0, 511, 342, 70, 19, 8)
	_panel("gold", 0, 905, 62, 953, 39, 778)
	_panel("ink", 0, 934, 65, 948, 37, 787)


func _display(screen):
	_panel("oak", 0, 1303, -11, 929, 702, 577)
	_panel("ink", 0, 1300, 274, 903, 611, 71)
	for side in [-1, 1]:
		_panel("gold", side * 438, 1303, 287, 55, 632, 84)
		_panel("jade", side * 438, 1303, 331, 32, 574, 19)
		_panel("gold", side * 405, 1300, 317, 9, 468, 11)
		for i in 7:
			_panel("lamp", side * 438, 1080 + i * 74, 343, 13, 13, 9, PI * .25)
	for side in [-1, 1]:
		_panel("gold", 0, 1300 + side * 230, 317, 817, 8, 12)
	var picture = MeshInstance3D.new()
	picture.name = "RelevoGlass"
	var plate = QuadMesh.new()
	plate.size = Vector2(.8, .45)
	var surface = StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.albedo_texture = screen
	surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	picture.mesh = plate
	picture.material_override = surface
	picture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	picture.position = Vector3(0, 1.30, .320)
	_box.add_child(picture)


func _crown():
	_panel("gold", 0, 1656, 25, 956, 199, 626)
	_panel("plum", 0, 1656, 341, 935, 166, 22)
	_panel("ink", 0, 1656, 351, 876, 138, 17)
	for i in 21:
		for y in [1571, 1742]:
			_panel("lamp", (i - 10) * 43, y, 351, 12, 12, 10, PI * .25)
	_caption("¡RELEVO!", 0, 1658, 365, 135, 577, Ink.PAPER)
	for side in [-1, 1]:
		for i in 3:
			_strip("gold", Vector2(side * 316, 1632 + i * 22),
				Vector2(side * (374 + i * 19), 1632 + i * 32), 365, 9, 7)
		for i in 4:
			var x = 56 + i * 94
			var h = 180 - 38 * i
			_panel("jade", side * x, 1740 + h * .5, 17, 102, h, 531)
			_panel("gold", side * x, 1738 + h, 22, 106, 13, 543)
			_panel("blue", side * x, 1740 + h * .5, 288, 71, h - 14, 19)
			_panel(ENAMEL[i], side * x, 1738 + h * .5, 302, 9, h - 28, 14)
	_casting("Escapement", "Cam", Vector3(0, 1877, 306), Vector3(2.48, 2.48, 2.))
	_casting("Payroll", "Tram", Vector3(0, 1798, 345), Vector3.ONE * 1.63)


func _button(name, x, z, radius, tint):
	var key = _casting(name, "Cap", Vector3(x, 956, z), Vector3(radius, radius, .90),
		{_works.finishes.lamp: tint, _works.finishes.jade: _paint.ink})
	key.rotation.x = -PI * .5
	return key


func _console(i):
	var x = SEATS[i]
	var tone = ENAMEL[i]
	var material = _paint[tone]
	_panel(tone, x, 928, 458, 196, 17, 10)
	_panel("gold", x, 952, 397, 196, 6, 122)
	_panel("ink", x, 955, 397, 189, 5, 114)
	_caption("%d  %s" % [i + 1, Ink.TITLES[i]], x + 10, 1048, 317, 25, 163, Ink.DYES[i])
	var stick = _casting("Stick%d" % i, "Valve", Vector3(x - 52, 956, 403),
		Vector3(2.6, 2.8, 2.6), {_works.finishes.lamp: material})
	var collar = _button("Grommet", x - 52, 403, .57, _paint.ink)
	collar.position.y -= .003
	sticks.append(stick)
	buttons.append(_button("Hit%d" % i, x + 45, 403, .52, material))
	jumps.append(_button("Jump%d" % i, x + 13, 359, .33, _paint.ivory))
	specials.append(_button("Star%d" % i, x + 76, 359, .33, material))


func drive(slot: int, bits: int, delta: float) -> void:
	var axis = Vector2(int(bool(bits & 2)) - int(bool(bits & 1)),
		int(bool(bits & 8)) - int(bool(bits & 4))).limit_length()
	var lean = Vector3(axis.y, 0, -axis.x) * .27
	sticks[slot].rotation = sticks[slot].rotation.lerp(lean, 1. - exp(-delta * 38.))
	var controls = [buttons, jumps, specials]
	for i in controls.size():
		var key = controls[i][slot]
		var y = CONTROL_Y - (.007 if bits & (16 << i) else 0.)
		key.position.y = move_toward(key.position.y, y, delta * .16)
