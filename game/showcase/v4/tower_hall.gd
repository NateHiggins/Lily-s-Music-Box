extends Node3D
## WORN's high studio. The open lintel faces the local and the brass inlay
## runs across the threshold to the operating desk. All dimensions use deck
## metres. The controls and the shift operator are owned by the live station.
enum { IRON, GOLD, LACQUER, WOOD, STONE, PANE, WARM, COOL, RED }
const LETTERS = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
# Registered surface, finish tint, projected lamp spill, emission and range.
const FINISHES = [
	["cast_iron", "544753", "483746", .24, 190.],
	["brass", "ffdaa1", "f19848", .31, 115.],
	["porcelain", "195353", "1b6d67", .39, 85.],
	["wood_dark", "f1a97f", "a2442a", .19, 49.],
	["arcade_terrazzo_dark", "757684", "403743", .3, 190.],
	["glass_drawn_expressive", "6ccacb", "47c0bd", .14, 75.],
	["milk_glass", "ffd793", "ffb450", 2.1, 130.],
	["milk_glass", "71f9ed", "38eadf", 1.6, 105.],
	["milk_glass", "ff6660", "ff263e", 4.7, 190.]
]
const CENTRE := -9.25

var _box := BoxMesh.new().surface_get_arrays(0)
var _drum: Array
var _batches := {}


func build(rail):
	name = "BroadcastTower"
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 18
	cylinder.rings = 0
	cylinder.top_radius = .5
	cylinder.bottom_radius = .5
	cylinder.height = 1.
	_drum = cylinder.surface_get_arrays(0)
	_boundaries(rail)
	_floor()
	_shell()
	_panels()
	_transmitter()
	_studio()
	_aerial()
	_bake()


# Index a single unit box or vertical cylinder per solid. Generate UV charts
# in the local grain of the piece before orienting it in the building.
class Batch:
	var vertex := PackedVector3Array()
	var normal := PackedVector3Array()
	var tangent := PackedFloat32Array()
	var tex := PackedVector2Array()
	var index := PackedInt32Array()

	func put(shape: Array, origin: Vector3, scale: Vector3, axis: Basis, round_side: bool):
		var points: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = shape[Mesh.ARRAY_NORMAL]
		var directions: PackedFloat32Array = shape[Mesh.ARRAY_TANGENT]
		var charts: PackedVector2Array = shape[Mesh.ARRAY_TEX_UV]
		var offset := vertex.size()
		for i in points.size():
			var p := points[i] * scale
			var n := normals[i]
			var j := i * 4
			var u := Vector3(directions[j], directions[j + 1], directions[j + 2])
			var v := n.cross(u) * directions[j + 3]
			var uv := Vector2(p.dot(u), p.dot(v))
			if round_side and absf(n.y) < .5:
				uv.x = charts[i].x * PI * scale.x
			tex.append(uv)
			vertex.append(origin + axis * p)
			normal.append(axis * n)
			var t := axis * u
			tangent.append(t.x)
			tangent.append(t.y)
			tangent.append(t.z)
			tangent.append(directions[j + 3])
		for idx in shape[Mesh.ARRAY_INDEX]:
			index.append(offset + idx)

	func bake() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertex
		arrays[Mesh.ARRAY_NORMAL] = normal
		arrays[Mesh.ARRAY_TANGENT] = tangent
		arrays[Mesh.ARRAY_TEX_UV] = tex
		arrays[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


func _batch(id: int) -> Batch:
	if not _batches.has(id):
		_batches[id] = Batch.new()
	return _batches[id]


func _bar(x, y, z, w, h, d, id, axis := Basis.IDENTITY):
	_batch(id).put(_box, Vector3(x, y, z), Vector3(w, h, d), axis, false)


func _tube(x, y, z, radius, height, id, axis := Basis.IDENTITY):
	_batch(id).put(_drum, Vector3(x, y, z), Vector3(radius * 2, height, radius * 2), axis, true)


func _tie(a: Vector3, b: Vector3, width: float, id: int):
	var up := a.direction_to(b)
	var frame := Basis(Quaternion(Vector3.UP, up))
	var size := Vector3(width, a.distance_to(b), width)
	_batch(id).put(_box, (a + b) * .5, size, frame, false)


func _bake():
	for id in _batches:
		var spec = FINISHES[id]
		var mat := MatLib.get_mat(spec[0], Color(spec[1])).duplicate() as StandardMaterial3D
		mat.uv1_triplanar = false
		mat.normal_scale = .15
		mat.emission_enabled = true
		mat.emission = Color(spec[2])
		mat.emission_energy_multiplier = spec[3]
		if id == PANE:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color.a = .17
			mat.roughness = .12
		var draw := MeshInstance3D.new()
		draw.name = "WornTrim%d" % id
		draw.mesh = _batches[id].bake()
		draw.material_override = mat
		draw.visibility_range_end = spec[4]
		if id not in [IRON, STONE, WOOD]:
			draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(draw)
	_batches.clear()
	_drum.clear()
	_box.clear()


func _words(txt: String, at: Vector3, width: float, tint: Color, rear := false):
	var label := Label3D.new()
	label.position = at
	label.font = LETTERS
	label.font_size = 88
	label.pixel_size = width / LETTERS.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 88).x
	label.outline_size = 0
	label.double_sided = false
	label.modulate = tint
	label.visibility_range_end = 42.
	label.text = txt
	if rear:
		label.rotation.y = PI
	add_child(label)


func _boundaries(rail):
	# Threshold overlaps the existing platform by 4 cm underneath the planks.
	rail.solid(self, Vector3(0, -.14, CENTRE), Vector3(9.4, .28, 6.10))
	rail.solid(self, Vector3(0, 1.7, -12.23), Vector3(9.4, 3.4, .14))
	for side in [-1., 1.]:
		rail.solid(self, Vector3(3.57 * side, 1.34, -12.02), Vector3(1.38, 2.68, .42))
		rail.solid(self, Vector3(4.6 * side, 1.7, CENTRE), Vector3(.20, 3.4, 6.1))
		rail.solid(self, Vector3(3.05 * side, 1.7, -6.25), Vector3(3.3, 3.4, .14))
	rail.solid(self, Vector3(0, .5, -10.53), Vector3(4.25, 1., .82))
	rail.solid(self, Vector3(0, 1.60, -10.31), Vector3(4.25, 1.20, .38))


func _floor():
	_bar(0, -.153, CENTRE, 9.4, .30, 6.10, STONE)
	_bar(0, .005, -6.229, 2.79, .012, .108, GOLD)
	for side in [-1., 1.]:
		for i in 2:
			var inset = .13 * i
			_bar(side * (4.16 - inset), .004, CENTRE, .042, .009, 5.18, GOLD)
			_bar(side * 2.72, .005, -6.66 - inset, 2.88, .011, .035, GOLD)
			_bar(side * (1.29 - inset), .005, -8.12, .039, .011, 3.82, GOLD)
		_bar(side * 3.04, -.79, CENTRE, .35, 1.00, 6.08, IRON)
		# Cantilever struts return to the promenade beam, leaving the city below clear.
		var mount = Vector3(side * 3.04, -.56, -4.72)
		var heel = Vector3(side * 3.04, -2.85, -5.38)
		_tie(mount, heel, .31, IRON)
		for z in [-11.88, -9.58, -6.21]:
			_tie(heel, Vector3(side * 3.04, -.75, z), .22, IRON)
		_bar(side * 3.04, -2.85, -5.38, .45, .30, .47, GOLD)
	for i in range(-4, 5):
		# Brass inlay spells out a series of alternating signal peaks.
		var length = [1.30, .46, .84, .31, .16][absi(i)]
		_bar(.163 * i, .008, -8.15, .074, .012, length, GOLD)
		_bar(.163 * i, .008, -8.27 - length * .5, .074, .012, .076, COOL)
	_bar(0, .004, -11.80, 8.32, .009, .05, GOLD)


func _shell():
	# A stepped cap shelters the open street side. Each ribbon of glass is
	# trapped between a walnut dado and a strip of jade enamel.
	_bar(0, 3.52, CENTRE, 9.4, .20, 6.10, IRON)
	_bar(0, 3.67, CENTRE, 9.14, .12, 5.86, LACQUER)
	_bar(0, 3.76, CENTRE, 8.74, .08, 5.55, GOLD)
	_bar(0, 3.86, CENTRE, 8.15, .14, 5.05, IRON)
	for side in [-1., 1.]:
		var z = CENTRE + side * 2.985
		for trim in [[3.34, .15, .15, LACQUER], [3.21, .11, .18, GOLD], [3.12, .055, .13, COOL]]:
			_bar(0, trim[0], z, 9.36, trim[1], trim[2], trim[3])
			_bar(side * 4.59, trim[0], CENTRE, trim[2], trim[1], 5.86, trim[3])
		for corner in [-12.17, -6.33]:
			_post(4.53 * side, corner)
		_post(side * 1.54, -6.29)
		_panel(side * 3.06, -6.28, 2.86, Basis.IDENTITY)
		for span in [-1., 1.]:
			_panel(side * 4.60, CENTRE + span * 1.45, 2.90, Basis(Vector3.UP, PI * .5))
		_panel(side * 3.03, -12.2, 2.98, Basis.IDENTITY)
		_post(1.47 * side, -12.13)
	_panel(0, -12.2, 2.91, Basis.IDENTITY)
	# Leave the existing station tablet and return legend visible at the canopy.
	for side in [-1., 1.]:
		for i in range(-2, 3):
			var x = side * 3.68 + i * .146
			var h := .71 - .198 * absf(i)
			_bar(x, 2.57, -6.184, .084, h, .055, COOL)
		_bar(side * 3.68, 1.94, -6.17, 1.28, .413, .072, GOLD)
		_bar(side * 3.68, 1.94, -6.121, 1.23, .366, .04, LACQUER)
		_words("W O R N", Vector3(side * 3.68, 1.94, -6.095), 1.002, Color("fff1b6"))
	_bar(0, 2.73, -12.03, 5.26, .597, .17, GOLD)
	_bar(0, 2.73, -11.932, 5.18, .54, .043, LACQUER)
	_words("WORN   •   BROADCAST TOWER", Vector3(0, 2.73, -11.899), 4.85, Color("fff0bd"))
	_bar(0, 2.77, -6.28, 2.90, .658, .181, WOOD)
	_bar(0, 2.455, -6.28, 2.9, .043, .22, GOLD)
	_words("THE LOCAL", Vector3(0, 2.80, -6.384), 1.93, Color("a5fff6"), true)


func _post(x, z):
	_bar(x, 1.7, z, .233, 3.4, .211, LACQUER)
	for y in [.19, 2.96]:
		_bar(x, y, z, .271, .26, .25, GOLD)
		_bar(x, y, z, .29, .167, .26, WOOD)
	for dx in [-.063, 0., .063]:
		_bar(x + dx, 1.55, z + .108, .019, 2.47, .019, GOLD)
		_bar(x + dx, 1.55, z - .108, .019, 2.47, .019, GOLD)


func _panel(x, z, width, frame: Basis):
	_bar(x, .397, z, width, .794, .105, WOOD, frame)
	_bar(x, 1.943, z, width, 2.282, .026, PANE, frame)
	for y in [.098, .65, .791, 2.45, 3.057]:
		_bar(x, y, z, width, .049, .138, GOLD, frame)
	for i in range(-2, 3):
		var at = Vector3(x, 0, z) + frame.x * i * width / 4.
		_bar(at.x, 1.928, at.z, .051, 2.247, .087, IRON, frame)
		_bar(at.x, .374, at.z, .037, .507, .122, GOLD, frame)
		if i == 2:
			continue
		var crown = at + frame.x * width * .125 + Vector3.UP * 2.993
		_tie(at + Vector3.UP * 2.47, crown, .022, GOLD)
		_tie(crown, at + frame.x * width * .25 + Vector3.UP * 2.47, .022, GOLD)
		_bar(crown.x, 2.638, crown.z, .13, .13, .082, WARM, frame * Basis(Vector3.BACK, .785))


func _panels():
	# Suspended double-rimmed opal bowls, matched in the brass ceiling coffers.
	for side in [-1., 1.]:
		for k in [-1., 1.]:
			var z = CENTRE + k * 1.43
			var x = side * 2.21
			_bar(x, 3.395, z, 4.29, .046, 2.77, LACQUER)
			_bar(x, 3.368, z, 3.97, .03, 2.50, GOLD)
			_bar(x, 3.341, z, 3.89, .041, 2.41, WOOD)
			_tube(x, 3.259, z, .09, .129, GOLD)
			for ring in [
				[3.173, .381, .05, GOLD],
				[3.114, .36, .074, WARM],
				[3.052, .307, .052, IRON],
				[2.999, .245, .06, WARM],
				[2.949, .085, .049, GOLD]
			]:
				_tube(x, ring[0], z, ring[1], ring[2], ring[3])
		_bar(side * 1.09, 3.33, CENTRE, .081, .07, 5.61, COOL)
		_bar(side * 1.235, 3.342, CENTRE, .046, .068, 5.61, GOLD)
	_spill(Vector3(-1.62, 2.74, -9.17), Color("ffc883"), 3.2, 5.7)
	_spill(Vector3(1.71, 2.67, -9.26), Color("ffc889"), 2.94, 5.6)
	_spill(Vector3(.04, 2.26, -7.05), Color("4dffee"), 1.2, 3.3)


func _spill(at: Vector3, tint: Color, power: float, radius: float):
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_energy = power
	lamp.light_color = tint
	lamp.light_specular = .36
	lamp.omni_range = radius
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 18.
	lamp.distance_fade_length = 8.
	add_child(lamp)


func _transmitter():
	# A plinth carries the entire console. The front 36 cm above the desk
	# remain clear for live controls. Valves and shield cages sit aft.
	_bar(0, .452, -10.53, 4.14, .904, .747, WOOD)
	for row in [
		[.054, 4.16, .108, .793, IRON],
		[.13, 4.21, .048, .817, GOLD],
		[.816, 4.21, .05, .81, GOLD],
		[.883, 4.24, .092, .82, LACQUER],
		[.943, 4.25, .027, .82, GOLD],
		[.978, 4.25, .044, .82, WOOD]
	]:
		_bar(0, row[0], -10.53, row[1], row[2], row[3], row[4])
	for edge in [-1., 1.]:
		for j in 3:
			_bar(edge * (1.889 + j * .057), .48, -10.143, .029, .632, .041, GOLD)
			_bar(edge * 2.079, .48, -10.47 - j * .094, .035, .557, .028, GOLD)
		for j in 4:
			var x = edge * (.89 + j * .343)
			_valve(x, 1.0, -10.733, .92 + (3 - j) * .092)
		# Counter fins carry the grille rhythm onto the exposed end cheeks.
		_bar(edge * 2.048, 1.221, -10.713, .115, .441, .366, LACQUER)
		_bar(edge * 2.048, 1.468, -10.713, .133, .056, .38, GOLD)
	for bay in [-1., 0., 1.]:
		var x = bay * 1.191
		_bar(x, .48, -10.143, 1.153, .586, .039, GOLD)
		_bar(x, .48, -10.118, 1.13, .556, .014, IRON)
		for i in range(-8, 9):
			var length = .496 - absf(i) * .039
			_bar(x + i * .0615, .48, -10.095, .024, length, .021, GOLD)
		_bar(x, .48, -10.077, .993, .033, .024, LACQUER)
		_bar(x, .48, -10.053, .108, .108, .032, GOLD, Basis(Vector3.BACK, PI * .25))
		_bar(x, .48, -10.032, .073, .073, .018, COOL, Basis(Vector3.BACK, PI * .25))
	# The cabinet back can also be approached on foot.
	_bar(0, 1.41, -10.724, 1.29, .82, .366, IRON)
	for i in 9:
		_bar(0, 1.13 + i * .071, -10.93, 1.12, .023, .047, GOLD)
	for i in range(-9, 10):
		_bar(i * .2, .51, -10.915, .022, .493, .051, IRON)


func _valve(x: float, y: float, z: float, h: float):
	for band in [
		[.061, .129, .122, IRON],
		[.145, .13, .047, GOLD],
		[.366, .089, .393, WARM],
		[.585, .098, .049, GOLD],
		[.628, .053, .042, IRON],
		[.662, .035, .033, WARM]
	]:
		_tube(x, y + band[0] * h, z, band[1], band[2] * h, band[3])
	for i in 4:
		_tube(x, y + (.23 + .091 * i) * h, z, .103, .014, GOLD)
	for side in [-1., 1.]:
		_bar(x + side * .091, y + .376 * h, z, .013, .439 * h, .028, IRON)


func _studio():
	# A rack of reserve valves with fan gauges beside the return window.
	# All of it is fixed to the back wall to keep the return aisle clear.
	for side in [-1., 1.]:
		var x = side * 3.57
		_bar(x, 1.343, -12.11, 1.38, 2.686, .194, IRON)
		for angle in [-1., 1.]:
			_bar(x + angle * .646, 1.347, -11.985, .041, 2.628, .073, GOLD)
		for y in [.256, .949, 1.64, 2.56]:
			_bar(x, y, -11.947, 1.313, .063, .169, GOLD)
		for y in [.288, .981]:
			for j in range(-1, 2):
				_valve(x + j * .36, y, -11.914, .865)
		for j in [-1., 1.]:
			_gauge(x + j * .294, 2.13, side * j * .71)
			_tube(x + j * .29, 1.794, -11.932, .036, .1, COOL, Basis(Vector3.RIGHT, PI * .5))


func _gauge(x: float, y: float, needle: float):
	var upright := Basis(Vector3.RIGHT, PI * .5)
	_tube(x, y, -11.969, .256, .121, GOLD, upright)
	_tube(x, y, -11.897, .225, .033, WARM, upright)
	for i in range(-4, 5):
		var a = i * .326
		var offset := .171
		_bar(
			x - sin(a) * offset,
			y + cos(a) * offset,
			-11.868,
			.013,
			.057 if i % 2 == 0 else .034,
			.012,
			IRON,
			Basis(Vector3.BACK, a)
		)
	_bar(
		x - .09 * sin(needle),
		y - .056 + .09 * cos(needle),
		-11.854,
		.015,
		.22,
		.018,
		IRON,
		Basis(Vector3.BACK, needle)
	)
	_tube(x, y - .056, -11.828, .044, .063, IRON, upright)


func _aerial():
	# Four-sided tapered Warren lattice. Needle, lightning bands and
	# aircraft beacon remain legible after the gallery windows cull.
	_tube(0, 4.11, CENTRE, 2.036, .366, LACQUER)
	_tube(0, 4.318, CENTRE, 2.072, .053, COOL)
	_tube(0, 4.48, CENTRE, 1.89, .284, IRON)
	_tube(0, 4.656, CENTRE, 1.949, .071, GOLD)
	var sides := [Vector3(-1, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]
	var width := [1.29, 1.044, .835, .661, .506, .379, .277, .214, .184]
	var height := [4.65, 6.81, 8.89, 10.87, 12.73, 14.45, 16.03, 17.47, 18.77]
	for i in 8:
		var foot := Vector3(0, height[i], CENTRE)
		var tip := Vector3(0, height[i + 1], CENTRE)
		var gauge = .144 - .011 * i
		for j in 4:
			var a: Vector3 = sides[j]
			var b: Vector3 = sides[(j + 1) % 4]
			_tie(foot + a * width[i], tip + a * width[i + 1], gauge, IRON)
			_tie(foot + a * width[i], foot + b * width[i], gauge, IRON)
			_tie(foot + a * width[i], tip + b * width[i + 1], gauge * .56, IRON)
			_tie(foot + b * width[i], tip + a * width[i + 1], gauge * .49, GOLD)
		if i in [1, 4, 6]:
			_tube(0, height[i], CENTRE, width[i] * 1.56, .18, IRON)
			_tube(0, height[i] + .113, CENTRE, width[i] * 1.59, .082, COOL)
	_tube(0, 11.765, CENTRE, .076, 14.21, WARM)
	_tube(0, 18.836, CENTRE, .476, .172, IRON)
	_tube(0, 19.39, CENTRE, .257, .96, RED)
	_tube(0, 19.941, CENTRE, .319, .149, IRON)
	_tube(0, 20.839, CENTRE, .048, 1.65, GOLD)
	_tube(0, 21.686, CENTRE, .119, .18, RED)
