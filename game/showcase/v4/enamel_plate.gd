extends Node3D
## Hardware makes these to order. Each sign, including its cast figures,
## is a single opaque surface. Pattern dimensions below are millimetres.
const HUES = [
	"Oxblood", "Peacock", "Midnight", "Tangerine", "Orchid", "Juniper", "Claret", "Lagoon"
]
const MOTIFS = [
	"Crescent",
	"Night El",
	"Moonflower",
	"Gramophone",
	"Desk Bell",
	"Skyline",
	"Airship",
	"Winged Key"
]
const BORDERS = [
	"Speedlines", "Pearls", "Sunburst", "Sleepers", "Scales", "Lightning", "Marquise", "Fanlight"
]
const PAINT = [
	["90232c", "f7aa63"],
	["006470", "68e6c6"],
	["233976", "81c6ff"],
	["ad4325", "ffcb5e"],
	["743a80", "f899bc"],
	["145945", "addd84"],
	["7b1d51", "ff9d91"],
	["176291", "50e8e4"]
]
const COPPER = Color("8b4925")
const LEAF = Color("f5ba57")
const GOLD = Color("ffda80")
const IVORY = Color("fff3bc")
const FONT = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const ENAMEL = preload("res://showcase/shop_enamel.gdshader")
const MEDAL = Vector2(-254, 0)

var _stamp: MeshInstance3D
var _brush := SurfaceTool.new()
var _code := -1
var _offset := Vector2.ZERO
var _ground: Color
var _accent: Color
var _ink: Color


func fit(code: int) -> void:
	visible = code >= 1 and code <= 512
	if not visible or _code == code:
		return
	if not _stamp:
		_stamp = MeshInstance3D.new()
		_stamp.name = "HouseNumber"
		var finish := ShaderMaterial.new()
		finish.shader = ENAMEL
		_stamp.material_override = finish
		_stamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_stamp)
	_code = code
	var pick := code - 1
	var colours = PAINT[pick & 7]
	_ground = Color(colours[0])
	_accent = Color(colours[1])
	_ink = _ground.darkened(.58)
	_brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	_frame(pick >> 6)
	_address()
	_offset = MEDAL
	_device((pick >> 3) & 7)
	_offset = Vector2.ZERO
	_brush.index()
	_stamp.mesh = _brush.commit()
	_brush.clear()


func _vertex(p: Vector2, z: float):
	_brush.add_vertex(Vector3(p.x + _offset.x, p.y + _offset.y, z) * .001)


func _flat(points, z, colour):
	# Convex stamps. The face is always toward local +Z.
	_brush.set_normal(Vector3.BACK)
	_brush.set_color(colour.srgb_to_linear())
	for i in range(1, points.size() - 1):
		_vertex(points[0], z)
		_vertex(points[i + 1], z)
		_vertex(points[i], z)


func _line(a: Vector2, b: Vector2, w, z, colour):
	var d = a.direction_to(b)
	var edge = Vector2(-d.y, d.x) * (w * .5)
	_flat([a - edge, b - edge, b + edge, a + edge], z, colour)


func _bar(x, y, w, h, z, colour):
	_line(Vector2(x - w * .5, y), Vector2(x + w * .5, y), h, z, colour)


func _disc(x, y, rx, ry, z, colour, count = 24):
	var rim = []
	for i in count:
		var t = TAU * i / count
		rim.append(Vector2(x + rx * cos(t), y + ry * sin(t)))
	_flat(rim, z, colour)


func _spark(x, y, size, z, colour):
	var centre = Vector2(x, y)
	for i in 4:
		var ray = Vector2.from_angle(i * PI * .5) * size
		_flat([centre, centre + ray, centre + ray.rotated(PI * .25) * .29], z, colour)
		_flat([centre, centre + ray.rotated(-PI * .25) * .29, centre + ray], z, colour)


func _octagon(w, h, cut):
	return [
		Vector2(-w + cut, -h),
		Vector2(w - cut, -h),
		Vector2(w, -h + cut),
		Vector2(w, h - cut),
		Vector2(w - cut, h),
		Vector2(-w + cut, h),
		Vector2(-w, h - cut),
		Vector2(-w, -h + cut)
	]


func _bevel(a, b, z0, z1, tint):
	for i in a.size():
		var j = (i + 1) % a.size()
		var run = a[j] - a[i]
		var rise = b[i] - a[i]
		var normal = Vector3(run.x, run.y, 0).cross(Vector3(rise.x, rise.y, z1 - z0)).normalized()
		_brush.set_normal(normal)
		_brush.set_color(tint.lerp(IVORY, maxf(0., normal.y * .46)).srgb_to_linear())
		_vertex(a[i], z0)
		_vertex(b[j], z1)
		_vertex(a[j], z0)
		_vertex(a[i], z0)
		_vertex(b[i], z1)
		_vertex(b[j], z1)


func _frame(style):
	var cut = [43, 28, 67, 22, 54, 31, 61, 76][style]
	var base = _octagon(500, 280, cut)
	var lip = _octagon(490, 270, cut - 6)
	_flat(base, -20, COPPER)
	_bevel(base, base, -20, 2, COPPER)
	_bevel(base, lip, 2, 9, LEAF)
	_flat(lip, 9, GOLD)
	_flat(_octagon(483, 263, cut - 8), 10, _ink)
	_flat(_octagon(451, 231, cut - 12), 11, LEAF)
	_flat(_octagon(446, 226, cut - 13), 12, _ground)
	# Four rolled edges. Repeat around the corners with a constant pitch,
	# so the short edges have the same ornament as the longer pair.
	for i in 4:
		var x_axis = Vector2.from_angle(i * PI * .5)
		var y_axis = x_axis.rotated(PI * .5)
		var run = 384 if i % 2 == 0 else 160
		var centre = y_axis * (247 if i % 2 == 0 else 467)
		_border(style, centre, x_axis, y_axis, run)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var x = 415 * sx
			var y = 185 * sy
			_disc(x, y, 14, 14, 13, _ink, 12)
			_disc(x, y, 10, 10, 14, GOLD, 12)
			_line(Vector2(x - 6, y - 3 * sx), Vector2(x + 6, y + 3 * sx), 3, 15, COPPER)


func _border(style, centre, u, v, run):
	if style == 0:
		for i in range(-1, 2):
			var p = centre + v * i * 8
			var d = u * (run - absi(i) * 36)
			_line(p - d, p + d, 4, 13, GOLD if i == 0 else _accent)
		return
	var pitch = [0, 26, 64, 32, 42, 48, 54, 60][style]
	var count = maxi(1, floori(2. * run / pitch))
	for j in count:
		var p = centre + u * (j - (count - 1) * .5) * pitch
		match style:
			1:
				_disc(p.x, p.y, 7, 7, 13, IVORY if j % 3 else _accent, 10)
			2:
				for k in range(-2, 3):
					_line(p - v * 11 + u * k * 2, p + v * 10 + u * k * 13, 4, 13, LEAF)
			3:
				_line(p - u * 16 - v * 7, p + u * 16 - v * 7, 4, 13, GOLD)
				_line(p - u * 16 + v * 7, p + u * 16 + v * 7, 4, 13, GOLD)
				_line(p - v * 11, p + v * 11, 9, 14, _accent)
			4:
				for k in 6:
					var a = PI * k / 6.
					var b = a + PI / 6.
					_line(
						p + u * cos(a) * 21 + v * (sin(a) * 17 - 8),
						p + u * cos(b) * 21 + v * (sin(b) * 17 - 8),
						5,
						13,
						IVORY
					)
			5:
				_line(p - u * 24 - v * 9, p + v * 9, 6, 13, IVORY)
				_line(p + v * 9, p + u * 24 - v * 9, 6, 13, _accent)
			6:
				_flat([p - u * 24, p - v * 11, p + u * 24, p + v * 11], 13, LEAF)
				_flat([p - u * 12, p - v * 6, p + u * 12, p + v * 6], 14, _ground)
			7:
				for k in range(-2, 3):
					_line(
						p - v * 10 + u * k * 10,
						p + v * (12 - k * k * 4) + u * k * 10,
						7,
						13,
						IVORY if k == 0 else _accent
					)


func _address():
	for side in [-1, 1]:
		for j in 3:
			_bar(166, side * (151 + j * 12), 380 - j * 65, 5, 13, LEAF if j != 1 else _accent)
		_disc(166, side * 164, 25, 25, 14, _ground)
		_spark(166, side * 164, 22, 15, IVORY)
	_bar(-75, 0, 4, 297, 13, GOLD)
	_disc(-75, 0, 10, 10, 14, LEAF, 4)
	# Fit the outline itself, independent of the font's ascenders and side
	# bearings. Cast with real returns and a dark, offset second impression.
	var letters = TextMesh.new()
	letters.font = FONT
	letters.font_size = 128
	letters.pixel_size = .001
	letters.depth = .005
	letters.text = "4B"
	var arrays = letters.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bounds = letters.get_aabb()
	var scale_xy = minf(452. / bounds.size.x, 244. / bounds.size.y)
	var indices = arrays[Mesh.ARRAY_INDEX]
	if indices == null or indices.is_empty():
		indices = range(vertices.size())
	for shade in [true, false]:
		for i in indices:
			var p = vertices[i] - bounds.get_center()
			var at = Vector2(p.x, p.y) * scale_xy + Vector2(166, 0)
			var z = 17. + 5. * p.z / bounds.size.z
			var tint = IVORY.lerp(LEAF, clampf(.46 - at.y / 205., 0., 1.))
			if shade:
				at += Vector2(8, -10)
				tint = _ink
				z = 13.4 + p.z * 180.
			elif normals[i].z < .5:
				tint = COPPER
			_brush.set_normal(normals[i])
			_brush.set_color(tint.srgb_to_linear())
			_vertex(at, z)


func _device(index):
	_disc(0, -6, 161, 161, 13, _ink, 56)
	_disc(0, 0, 158, 158, 14, LEAF, 56)
	_disc(0, 0, 149, 149, 15, _ground, 56)
	_disc(0, 0, 135, 135, 16, _ink, 56)
	for i in 24:
		var p = Vector2.from_angle(TAU * i / 24.) * 142.
		_disc(p.x, p.y, 4, 4, 16, IVORY if i % 3 else _accent, 6)
	for side in [-1, 1]:
		_spark(0, side * 186, 19, 14, GOLD)
	match index:
		0:
			_moon()
		1:
			_local()
		2:
			_flower()
		3:
			_gramophone()
		4:
			_bell()
		5:
			_skyline()
		6:
			_airship()
		7:
			_key()


func _moon():
	_disc(-16, -7, 97, 97, 17, IVORY, 40)
	_disc(16, 20, 85, 85, 18, _ink, 40)
	_spark(38, 34, 51, 19, _accent)
	_spark(74, -30, 21, 19, GOLD)
	_spark(-9, 1, 16, 19, GOLD)


func _local():
	for side in [-1, 1]:
		_line(Vector2(side * 28, -34), Vector2(side * 73, -93), 10, 16.6, LEAF)
	_disc(0, 66, 72, 31, 17, IVORY)
	_bar(0, 11, 144, 111, 17, IVORY)
	_bar(0, -28, 146, 39, 18, _accent)
	for x in [-33, 33]:
		_bar(x, 30, 54, 52, 18, _ink)
		_bar(x, 45, 54, 12, 19, LEAF)
		_disc(x * 1.49, -26, 10, 10, 19, _ink, 12)
	_bar(0, -54, 156, 14, 18, GOLD)
	_disc(0, 78, 17, 17, 18, _ink)
	_disc(0, 78, 10, 10, 19, _accent)
	_bar(0, -27, 41, 13, 19, IVORY)


func _flower():
	for i in 8:
		var a = Vector2.from_angle(TAU * i / 8.)
		var b = a.rotated(PI * .5)
		_flat([a * 14, a * 74 - b * 25, a * 117, a * 74 + b * 25], 17, IVORY if i % 2 else _accent)
		_line(a * 28, a * 83, 5, 18, _ground)
	_disc(0, 0, 36, 36, 18.5, _ink)
	_disc(0, 0, 26, 26, 19, LEAF)
	_spark(0, 0, 19, 20, IVORY)


func _gramophone():
	_bar(0, -67, 141, 39, 17, LEAF)
	_bar(0, -66, 104, 19, 18, _ground)
	_disc(-12, -37, 83, 10, 17.5, IVORY)
	_line(Vector2(55, -41), Vector2(55, 17), 15, 17, LEAF)
	_flat([Vector2(-76, 9), Vector2(65, 6), Vector2(59, 27), Vector2(-32, 107)], 18, LEAF)
	var a = Vector2(-51, 56)
	var d = Vector2(24, 48)
	_line(a - d, a + d, 44, 19, IVORY)
	_line(a - d * .83, a + d * .83, 27, 20, _ground)
	_spark(74, 61, 19, 19, _accent)


func _bell():
	_disc(0, 71, 19, 19, 16.6, GOLD)
	_disc(0, -19, 82, 81, 17, IVORY, 32)
	_bar(0, -52, 177, 69, 18, _ink)
	_bar(0, -25, 182, 15, 19, _accent)
	_bar(0, -54, 193, 18, 19, LEAF)
	_disc(-32, 24, 22, 8, 18, _accent)
	for s in [-1, 1]:
		_line(Vector2(s * 57, 58), Vector2(s * 78, 82), 8, 17, GOLD)
		_line(Vector2(s * 82, 28), Vector2(s * 110, 38), 8, 17, GOLD)


func _skyline():
	for i in 5:
		var x = (i - 2) * 39
		var h = [64, 118, 141, 86, 105][i]
		_bar(x, -66 + h * .5, 32, h, 17, IVORY if i % 2 == 0 else _accent)
		for j in floori((h - 10) / 22.):
			_bar(x, -51 + j * 22, 14, 10, 18, _ink)
	_bar(0, 83, 18, 20, 18, GOLD)
	_bar(0, 101, 6, 30, 17, GOLD)
	_bar(0, -78, 171, 8, 18, GOLD)
	_spark(-76, 59, 21, 18, LEAF)


func _airship():
	_flat([Vector2(-103, 5), Vector2(-48, 12), Vector2(-93, 76)], 17, _accent)
	_flat([Vector2(-103, -33), Vector2(-48, 20), Vector2(-103, 17)], 17, _accent)
	_bar(18, -32, 69, 25, 17, LEAF)
	_disc(7, 16, 104, 51, 18, IVORY, 36)
	_disc(7, 12, 104, 28, 19, LEAF, 36)
	_bar(7, 11, 208, 7, 20, _ground)
	for i in 3:
		_bar(-21 + i * 7, -77 - i * 11, 117 - i * 35, 5, 18, _accent)
	_spark(39, 89, 17, 18, GOLD)


func _key():
	for s in [-1, 1]:
		for i in 4:
			var width = 66 - i * 11
			_bar((43 + width * .5) * s, 62 - i * 16, width, 11, 17, _accent if i % 2 else IVORY)
	_bar(0, -45, 21, 130, 17, GOLD)
	_bar(21, -96, 47, 18, 17, GOLD)
	_bar(17, -63, 40, 17, 17, GOLD)
	_disc(0, 50, 51, 51, 18, LEAF)
	_disc(0, 50, 32, 32, 19, _ink)
	_spark(0, 50, 21, 20, IVORY)
