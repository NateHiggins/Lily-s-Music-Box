extends Node3D
## The inside of the entry wall in 4B. All the cabinetmakers' dimensions
## below are millimetres. One instance batch per shape, including the toys.
const Book = preload("res://showcase/v4/ticket_book.gd")
const PLACE := Vector3(4.84, 11.90, -1.855)
const IDS := [
	"duck",
	"bear",
	"pinwheel",
	"carousel",
	"lamp",
	"globe",
	"rocket",
	"jack",
	"crown",
	"train",
	"cat",
	"music_box"
]
const BOX := 0
const BALL := 1
const BARREL := 2
const CONE := 3
const RIM := 4
const INK := Color("22172b")
const WALNUT := Color("622937")
const RUBY := Color("e43d54")
const ORANGE := Color("ff7b2e")
const GOLD := Color("efac43")
const LIGHT := Color("ffe78b")
const IVORY := Color("fff1c7")
const JADE := Color("3addb6")
const WATER := Color("178eaa")
const BLUE := Color("33509b")
const VELVET := Color("193d53")
const PINK := Color("ff8ca4")
const COCOA := Color("bf7142")

var owned: Array = []
var honors := 0
var visiting := false
var kiosk
var _panel := Transform3D(Basis(Vector3.RIGHT, -PI / 15.), Vector3(0, -.916, .20))
var _laying := false
var _glints := {}
var _lights := {}
var _tag := ""
var _marks := {}
var _stock := {}
var _parts := {}
var _running := []
var _origin := Vector3.ZERO
var _joint := ""
var _pivot := {}
var _age := 0.


func setup(demo) -> void:
	var house: Node3D = demo.street_scene.house
	if get_parent() == null:
		house.add_child(self)
	elif get_parent() != house:
		reparent(house, false)
	name = "MidwayPrizes"
	kiosk = demo.midway_prizes
	house.prize_wall = self
	transform = Transform3D(Basis(Vector3.UP, PI), PLACE)
	visible = not owned.is_empty() or honors != 0


func set_owned(ids: Array, pins: int = 0) -> void:
	var picked := []
	for id in IDS:
		if id in ids:
			picked.append(id)
	var earned := maxi(0, pins) & 31
	if picked == owned and earned == honors:
		return
	owned = picked
	honors = earned
	_glints.clear()
	_lights.clear()
	visible = not owned.is_empty() or honors != 0
	_marks.clear()
	_running.clear()
	_pivot.clear()
	_origin = Vector3.ZERO
	_joint = ""
	if visible:
		_casework()
		if honors:
			_honor_rail()
		for index in IDS.size():
			var id: String = IDS[index]
			if id in owned:
				_origin = Vector3((index % 4 - 1.5) * 412, 241 - floori(index / 4.) * 415, 159)
				_marks[id] = (_origin + Vector3.UP * 148) * .001
				_toy(id)
	_finish(10.)


func prize_at(id: String) -> Vector3:
	return to_global(_marks[id]) if _marks.has(id) else Vector3.ZERO


# A shallow sloping ledge picks up the light from the washstand. Positions
# and hit tests use its own frame so the outer pins still work at an angle.
func honor_at(index: int) -> Vector3:
	if index < 0 or index >= 5 or not (honors & (1 << index)):
		return Vector3.ZERO
	return to_global(_panel * Vector3((index - 2) * .315, 0., .074))


func pin_focus(player) -> int:
	if not honors or not is_visible_in_tree():
		return -1
	var inverse := (global_transform * _panel).affine_inverse()
	var eye: Vector3 = inverse * player.camera.global_position
	var ray: Vector3 = inverse.basis * -player.camera.global_basis.z
	if ray.z > -.10 or eye.z <= .074:
		return -1
	var distance := (.074 - eye.z) / ray.z
	if distance > 2.65:
		return -1
	var hit := eye + distance * ray
	for index in 5:
		if not (honors & (1 << index)):
			continue
		if absf(hit.x - (index - 2) * .315) <= .125 and absf(hit.y) <= .125:
			return index
	return -1


## Called only on an acknowledged visit. Each pulse owns just its trim,
## leaving the moving toys and any other greetings running independently.
func pulse(id: String) -> void:
	if not _lights.has(id):
		return
	_glints[id] = 0.
	set_process(true)


func _gleam(delta: float) -> void:
	for id in _glints.keys():
		var t: float = minf(1., _glints[id] + delta / 1.6)
		_glints[id] = t
		var amount := smoothstep(0., .09, t) * (1. - smoothstep(.63, 1., t))
		for part in _lights[id]:
			var mesh: MultiMesh = part[0]
			var paint: Color = part[3]
			var origin: Transform3D = part[2]
			var beat := .5 + .5 * cos(t * TAU * 2. - origin.origin.x * 6.)
			var shine := IVORY.lerp(JADE, .65 * beat)
			mesh.set_instance_color(part[1], paint.lerp(shine, amount))
			if part[4] == BOX and origin.basis.x.length() < .03:
				var flare := 1. + amount * (.8 + beat)
				origin.basis = origin.basis * Basis.from_scale(Vector3(flare, flare, 1.))
				mesh.set_instance_transform(part[1], origin)
		if t >= 1.:
			_glints.erase(id)
	if _glints.is_empty() and _running.is_empty():
		set_process(false)


func _shelf_point(player) -> Vector3:
	if not is_visible_in_tree():
		return Vector3.INF
	# Intersect the eye ray with the front of the shelves in cabinet space.
	var eye := to_local(player.camera.global_position)
	var ray: Vector3 = global_basis.inverse() * -player.camera.global_basis.z
	if ray.z > -.1 or eye.z < .15:
		return Vector3.INF
	var distance := (.159 - eye.z) / ray.z
	if distance < 0. or distance > 2.65:
		return Vector3.INF
	return eye + ray * distance


func facing_case(player) -> bool:
	var hit := _shelf_point(player)
	return absf(hit.x) <= .88 and absf(hit.y) <= .68


func focus(player) -> String:
	if owned.is_empty():
		return ""
	var hit := _shelf_point(player)
	if not hit.is_finite():
		return ""
	for key in owned:
		var offset: Vector3 = hit - _marks[key]
		if absf(offset.x) <= .206 and absf(offset.y) <= .2075:
			return key
	return ""


func title_for(player) -> String:
	return Book.LIST[focus(player)][0]


func open_toy(player) -> void:
	var key := focus(player)
	if key:
		if visiting:
			kiosk.admire(key)
			return
		kiosk.tab = 0 if key in Book.STALLS[0] else 1
		kiosk.picked = Book.STALLS[kiosk.tab].find(key)
		kiosk.browse(false, true)


## A matching counter sample, origin on the counter top, face toward +Z.
static func miniature(id: String, parent: Node3D) -> Node3D:
	if id not in IDS:
		return null
	var sample = load("res://showcase/v4/prize_display.gd").new()
	parent.add_child(sample)
	sample.name = "Sample_" + id
	sample._toy(id)
	sample._finish(18.)
	return sample


func _p(shape, paint, x, y, z, width, height, depth, angles = Vector3.ZERO):
	var turn = angles if angles is Basis else Basis.from_euler(angles * (PI / 180.))
	var at = (_origin + Vector3(x, y, z)) * .001
	var frame = Transform3D(turn * Basis.from_scale(Vector3(width, height, depth) * .001), at)
	if not _parts.has(shape):
		_parts[shape] = []
	if _laying:
		frame = _panel * frame
	_parts[shape].append([frame, paint, _joint, _tag])


func _drive(id: String, centre: Vector3):
	_joint = id
	_pivot[id] = (_origin + centre) * .001


func _shape(index: int) -> PrimitiveMesh:
	if index == BOX:
		return BoxMesh.new()
	if index == BALL:
		var oval := SphereMesh.new()
		oval.radial_segments = 16
		oval.rings = 8
		return oval
	if index == RIM:
		var bead := TorusMesh.new()
		bead.inner_radius = .408
		bead.outer_radius = .5
		bead.rings = 24
		bead.ring_segments = 8
		return bead
	var drum := CylinderMesh.new()
	drum.radial_segments = 24
	drum.rings = 0
	drum.height = 1.
	drum.top_radius = 0. if index == CONE else .5
	drum.bottom_radius = .5
	return drum


func _finish(reach: float) -> void:
	for shape in _stock:
		_stock[shape].visible = _parts.has(shape)
	for shape in _parts:
		if not _stock.has(shape):
			var paint := StandardMaterial3D.new()
			paint.vertex_color_use_as_albedo = true
			paint.vertex_color_is_srgb = true
			paint.roughness = .36
			paint.metallic = .18
			paint.emission_enabled = true
			paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			paint.emission = Color.WHITE
			paint.emission_energy_multiplier = .30
			var batch := MultiMesh.new()
			batch.mesh = _shape(shape)
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.use_colors = true
			var draw := MultiMeshInstance3D.new()
			draw.multimesh = batch
			draw.material_override = paint
			draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			draw.visibility_range_end = reach
			add_child(draw)
			_stock[shape] = draw
		var mesh: MultiMesh = _stock[shape].multimesh
		mesh.instance_count = _parts[shape].size()
		for i in mesh.instance_count:
			var bit: Array = _parts[shape][i]
			mesh.set_instance_transform(i, bit[0])
			mesh.set_instance_color(i, bit[1])
			if bit[3] != "":
				if not _lights.has(bit[3]):
					_lights[bit[3]] = []
				_lights[bit[3]].append([mesh, i, bit[0], bit[1], shape])
			if bit[2] != "":
				_running.append([mesh, i, bit[0], bit[2]])
	_parts.clear()
	set_process(not _running.is_empty())


func _process(delta: float) -> void:
	if not _glints.is_empty():
		_gleam(delta)
	if not is_visible_in_tree():
		return
	var eye := get_viewport().get_camera_3d()
	if not eye or eye.global_position.distance_squared_to(global_position) > 64.:
		return
	_age += delta
	var motions := {}
	for key in _pivot:
		var twist := Basis.IDENTITY
		var move := Vector3.ZERO
		match key:
			"wheel":
				twist = Basis(Vector3.BACK, _age * 2.2 + sin(_age) * .5)
			"ride":
				twist = Basis(Vector3.UP, _age * .82)
			"snow":
				twist = Basis(Vector3.UP, _age * .45)
				move.y = .009 * sin(_age * 1.4)
			"jack":
				var bounce := pow(maxf(sin(_age * 2.6), 0.), 4.)
				move.y = .027 * bounce
				twist = Basis(Vector3.BACK, .12 * sin(_age * 2.6))
			"paw":
				twist = Basis(Vector3.RIGHT, .45 * sin(_age * 3.7))
			"song":
				twist = Basis(Vector3.UP, _age * 1.56)
		var pin: Vector3 = _pivot[key]
		motions[key] = Transform3D(twist, pin + move - twist * pin)
	for bit in _running:
		bit[0].set_instance_transform(bit[1], motions[bit[3]] * bit[2])


func _casework():
	# Fluted millwork, gilt shelf edges and shell-shaped brass crown.
	_p(BOX, WALNUT, 0, 0, 18, 1760, 1360, 34)
	for x in [-860, 860]:
		_p(BOX, INK, x, 0, 155, 70, 1350, 274)
		_p(BOX, GOLD, x, 0, 294, 48, 1320, 8)
		_p(BOX, WALNUT, x, 0, 301, 30, 1316, 9)
		for y in [-578, -207, 207, 578]:
			_p(BOX, LIGHT, x, y, 309, 25, 25, 8, Vector3(0, 0, 45))
	for i in 4:
		var y = 633 - i * 415
		_p(BOX, WALNUT, 0, y, 153, 1710, 20, 268)
		_p(BOX, GOLD, 0, y, 288, 1680, 15, 8)
		_p(BOX, LIGHT, 0, y + 5, 293, 1680, 3, 3)
		if i < 3:
			for j in 4:
				var x = (j - 1.5) * 412
				_p(
					BOX,
					VELVET if (i + j) % 2 == 0 else Color("492245"),
					x,
					y - 208,
					38,
					401,
					390,
					12
				)
				_p(BARREL, INK, x, y - 195, 47, 314, 6, 314, Vector3(90, 0, 0))
				var id: String = IDS[i * 4 + j]
				_tag = id if id in owned else ""
				_p(RIM, GOLD, x, y - 195, 53, 315, 72, 315, Vector3(90, 0, 0))
				for s in [-1, 1]:
					_p(BOX, GOLD, x + s * 166, y - 52, 48, 18, 18, 7, Vector3(0, 0, 45))
					_p(BOX, LIGHT, x + s * 166, y - 52, 54, 6, 6, 6, Vector3(0, 0, 45))
				_p(BARREL, INK, x, y - 401, 159, 286, 8, 249)
				_p(BARREL, GOLD, x, y - 395, 159, 276, 5, 237)
				_tag = ""
	for s in [-1, 1]:
		_p(BOX, INK, 0, s * 667, 155, 1810, 45, 282)
		_p(BOX, GOLD, 0, s * 674, 298, 1810, 11, 8)
		for j in 3:
			_p(BOX, WALNUT, 0, s * (704 + 22 * j), 243, 1040 - 170 * j, 25, 80)
			_p(BOX, GOLD, 0, s * (704 + 22 * j), 286, 1025 - 170 * j, 5, 7)
	for i in range(-4, 5):
		_p(
			BALL,
			LIGHT if i % 2 else GOLD,
			i * 19,
			702 - abs(i) * 8,
			302,
			22,
			148 - abs(i) * 13,
			22,
			Vector3(0, 0, -i * 15)
		)
	_p(BARREL, JADE, 0, 664, 314, 45, 12, 45, Vector3(90, 0, 0))


func _honor_rail():
	# Two deep corbels tie the walnut backing into the case and the wall.
	for s in [-1, 1]:
		_p(BOX, WALNUT, s * 812, -838, 92, 81, 403, 221)
		_p(BOX, INK, s * 812, -842, 198, 69, 386, 51)
		_p(BOX, GOLD, s * 812, -786, 226, 41, 198, 11)
	_laying = true
	_p(BOX, INK, 0, 0, -40, 1726, 296, 120)
	_p(BOX, WALNUT, 0, 0, 22, 1690, 270, 10)
	_p(BOX, VELVET, 0, 0, 28, 1572, 241, 6)
	for s in [-1, 1]:
		_p(BOX, GOLD, 0, s * 135, 26, 1700, 14, 15)
		_p(BOX, LIGHT, 0, s * 133, 35, 1700, 3, 4)
		for k in 3:
			_p(BOX, GOLD, s * (802 + 18 * k), 0, 34, 9, 194 - 45 * k, 15)
		for y in [-105, 105]:
			_disc(s * 824, y, 39, 18, LIGHT)
			_p(BOX, WALNUT, s * 824, y, 43, 13, 3, 4, Vector3(0, 0, 23 * s))
	for i in 5:
		_origin = Vector3((i - 2) * 315, 0, 0)
		_disc(0, 0, 33, 225, INK)
		_p(RIM, COCOA, 0, 0, 37, 220, 61, 220, Vector3(90, 0, 0))
		if not (honors & (1 << i)):
			# A recessed catch and brass ferrule are all an empty socket shows.
			_disc(0, 0, 39, 32, COCOA)
			_disc(0, 0, 43, 19, INK)
			continue
		_tag = "pin" + str(i)
		_p(RIM, LIGHT, 0, 0, 42, 230, 70, 230, Vector3(90, 0, 0))
		for s in [-1, 1]:
			_p(BOX, GOLD, s * 130, 0, 40, 16, 16, 19, Vector3(0, 0, 45))
		_tag = ""
		_disc(0, 0, 39, 188, GOLD)
		match i:
			0:
				_wyrm()
			1:
				_paper()
			2:
				_midway()
			3:
				_relevo()
			4:
				_orbit()
	_origin = Vector3.ZERO
	_laying = false


func _disc(x, y, z, diameter, paint):
	# Seat the raised enamel in the back plate, including the small rivets.
	var rear = minf(z - 3, 44)
	_p(
		BARREL,
		paint,
		x,
		y,
		(rear + z + 3) * .5,
		diameter,
		z + 3 - rear,
		diameter,
		Vector3(90, 0, 0)
	)


func _wyrm():
	# A jade serpent climbing a staircase of rose tiles to the gold morsel.
	_disc(0, 0, 44, 184, Color("073848"))
	for j in 3:
		for k in 3 - j:
			var x = 46 - 30 * k
			var y = -54 + 30 * j
			_p(BOX, GOLD, x, y, 51, 29, 29, 10)
			_p(BOX, RUBY, x, y, 57, 22, 22, 6)
			_p(BOX, PINK, x, y + 7, 61, 18, 4, 3)
	var beads = [
		Vector2(-56, -49),
		Vector2(-66, -28),
		Vector2(-51, -10),
		Vector2(-27, -5),
		Vector2(-15, 13),
		Vector2(-35, 30),
		Vector2(-36, 49)
	]
	for i in beads.size():
		var centre: Vector2 = beads[i]
		_disc(centre.x, centre.y, 57 + i, 22 + i * 2, GOLD)
		_disc(centre.x, centre.y, 64 + i, 15 + i * 2, JADE)
	_p(BALL, JADE, -11, 54, 70, 61, 42, 26)
	_p(BALL, IVORY, -6, 63, 79, 19, 20, 12)
	_p(BALL, INK, -2, 63, 85, 10, 11, 5)
	_p(BOX, PINK, 26, 48, 74, 22, 6, 6)
	_disc(52, 48, 62, 30, GOLD)
	_disc(48, 53, 66, 12, LIGHT)


func _paper():
	# Letterpress red bumpers, dropped flippers and a bright steel ball.
	_p(BOX, GOLD, 0, 0, 48, 147, 191, 16)
	_p(BOX, IVORY, 0, 0, 57, 135, 180, 8)
	_p(BOX, INK, 0, -5, 62, 113, 146, 5)
	_p(BOX, RUBY, 0, 79, 64, 94, 8, 6)
	for dot in [Vector2(-30, 37), Vector2(30, 37), Vector2(0, 0)]:
		_disc(dot.x, dot.y, 68, 42, GOLD)
		_disc(dot.x, dot.y, 73, 34, RUBY)
		_disc(dot.x - 3, dot.y + 5, 77, 19, PINK)
	for side in [-1, 1]:
		_p(BALL, ORANGE, side * 31, -52, 74, 56, 16, 13, Vector3(0, 0, side * 26))
		_disc(side * 50, -42, 78, 13, LIGHT)
	_p(BALL, Color("bcd5ed"), -23, -29, 82, 31, 31, 27)
	_p(BALL, IVORY, -29, -21, 92, 11, 11, 9)


func _midway():
	# A winged scarlet shoe over a striped hurdle. The note comes from
	# the high part of a jump, just as on Lily's running belt.
	_disc(0, 0, 44, 185, BLUE)
	for s in [-1, 1]:
		_p(BOX, GOLD, s * 50, -59, 54, 13, 39, 17)
		_p(BOX, LIGHT, s * 50, -79, 56, 35, 8, 14)
	_p(BOX, IVORY, 0, -40, 56, 144, 17, 14)
	for i in range(-2, 3):
		_p(BOX, RUBY, i * 26, -40, 65, 12, 17, 5, Vector3(0, 0, -18))
	for j in 3:
		_p(
			BALL,
			IVORY,
			-58 + j * 6,
			38 - j * 13,
			57 + j * 4,
			78 - j * 9,
			19,
			18,
			Vector3(0, 0, -34)
		)
	_p(BOX, RUBY, -11, 18, 66, 46, 62, 17, Vector3(0, 0, 16))
	_p(BALL, RUBY, 14, 2, 72, 111, 41, 19)
	_p(BOX, LIGHT, 12, -13, 79, 106, 10, 10)
	_p(BOX, IVORY, -14, 43, 79, 49, 11, 9, Vector3(0, 0, 16))
	_p(BALL, GOLD, 38, 44, 65, 27, 19, 12, Vector3(0, 0, 22))
	_p(BOX, LIGHT, 49, 61, 65, 6, 38, 10)
	_p(BOX, GOLD, 59, 75, 65, 24, 10, 8, Vector3(0, 0, -19))


func _relevo():
	# Two runners linked at the hands. The little sun and crescent are
	# heraldic marks for the club's Sol and Luna seats.
	_disc(0, 0, 44, 185, Color("672764"))
	_disc(0, 66, 52, 36, GOLD)
	_disc(4, 69, 56, 32, IVORY)
	_disc(10, 73, 60, 26, Color("672764"))
	for s in [-1, 1]:
		var ink = PINK if s < 0 else JADE
		_p(BALL, ink, 34 * s, 0, 59, 28, 58, 21, Vector3(0, 0, -s * 23))
		_disc(43 * s, 40, 58, 36, LIGHT)
		_disc(43 * s, 40, 64, 26, ink)
		_p(BALL, ink, s * 17, 19, 61, 48, 13, 13, Vector3(0, 0, -s * 34))
		_p(BALL, ink, s * 61, 6, 61, 53, 13, 13, Vector3(0, 0, -s * 21))
		_p(BALL, ink, s * 47, -32, 61, 63, 15, 13, Vector3(0, 0, -s * 24))
		_p(BALL, ink, s * 16, -47, 61, 60, 15, 13, Vector3(0, 0, s * 71))
		_p(BALL, IVORY, s * 13, -73, 66, 24, 11, 12)
	_disc(0, 31, 70, 17, IVORY)


func _orbit():
	# A broad foreshortened hoop sits over the post. Its gold line
	# crosses the blue ball, vanishing and returning at the far shoulder.
	_disc(0, 0, 44, 184, Color("132563"))
	for star in [Vector2(-48, 48), Vector2(37, -56), Vector2(-17, -71), Vector2(67, 21)]:
		_p(BOX, IVORY, star.x, star.y, 52, 12, 12, 8, Vector3(0, 0, 45))
	_p(BALL, WATER, 0, 0, 55, 97, 98, 39)
	_p(BALL, JADE, -14, 23, 70, 37, 17, 8, Vector3(0, 0, 34))
	_p(BOX, RUBY, 0, 13, 80, 23, 101, 14)
	_p(BALL, IVORY, 0, 64, 80, 25, 18, 14)
	var hoop := Basis(Vector3.BACK, .38) * Basis(Vector3.RIGHT, 1.17)
	_p(RIM, GOLD, 0, -6, 85, 206, 178, 69, hoop)
	_p(RIM, LIGHT, 0, -6, 91, 195, 96, 58, hoop)
	_p(BALL, LIGHT, 82, 27, 92, 26, 26, 18)


func _toy(id: String):
	_joint = ""
	match id:
		"duck":
			_duck()
		"bear":
			_bear()
		"pinwheel":
			_pinwheel()
		"carousel":
			_carousel()
		"lamp":
			_lamp()
		"globe":
			_globe()
		"rocket":
			_rocket()
		"jack":
			_jack()
		"crown":
			_crown()
		"train":
			_train()
		"cat":
			_cat()
		"music_box":
			_music_box()
	_joint = ""


func _eyes(dx, y, z, size):
	for s in [-1, 1]:
		_p(BALL, INK, s * dx, y, z, size, size * 1.37, size * .59)
		_p(BALL, IVORY, s * dx - 2, y + size * .22, z + size * .24, size * .29, size * .35, 3)


func _bow(y, z, hue):
	for s in [-1, 1]:
		_p(BALL, hue, s * 22, y, z, 43, 28, 20, Vector3(0, 0, s * 14))
	_p(BALL, LIGHT, 0, y, z + 8, 18, 20, 16)


func _duck():
	_p(BALL, GOLD, 0, 98, -15, 189, 144, 179)
	_p(BALL, LIGHT, 0, 113, -81, 96, 42, 105, Vector3(28, 0, 0))
	for s in [-1, 1]:
		_p(BALL, ORANGE, s * 46, 15, 21, 76, 30, 118, Vector3(0, 0, s * 5))
		_p(BALL, LIGHT, s * 80, 111, -23, 54, 90, 134, Vector3(-17, 0, 0))
	_p(BALL, LIGHT, 0, 193, 26, 156, 145, 141)
	_eyes(31, 206, 91, 16)
	_p(BALL, ORANGE, 0, 182, 96, 112, 27, 64)
	_p(BALL, RUBY, 0, 170, 94, 93, 15, 51)
	_bow(130, 85, BLUE)
	_p(BARREL, BLUE, 0, 254, 26, 155, 12, 112, Vector3(0, 0, 7))
	_p(BARREL, WATER, -5, 266, 26, 101, 34, 92, Vector3(0, 0, 7))
	_p(BOX, LIGHT, -5, 266, 74, 17, 17, 4, Vector3(0, 0, 45))


func _bear():
	_p(BALL, COCOA, 0, 111, 0, 161, 163, 132)
	_p(BALL, GOLD, 0, 96, 32, 109, 114, 85)
	for s in [-1, 1]:
		_p(BALL, COCOA, s * 74, 43, 46, 89, 86, 112)
		_p(BALL, GOLD, s * 74, 42, 96, 52, 51, 21)
		_p(BALL, COCOA, s * 93, 119, 2, 49, 111, 61, Vector3(0, 0, s * 25))
		_p(BALL, COCOA, s * 66, 264, -9, 75, 79, 49)
		_p(BALL, PINK, s * 66, 264, 12, 43, 45, 16)
	_p(BALL, COCOA, 0, 214, 0, 189, 150, 150)
	_eyes(35, 228, 69, 16)
	_p(BALL, IVORY, 0, 194, 70, 83, 58, 39)
	_p(BALL, INK, 0, 204, 92, 32, 21, 14)
	_p(BOX, INK, 0, 190, 90, 3, 16, 4)
	_bow(149, 81, RUBY)
	for j in 3:
		_p(BALL, WALNUT, 0, 67 + j * 22, 75, 12, 12, 8)


func _pinwheel():
	_p(BARREL, BLUE, 0, 16, 0, 149, 32, 140)
	_p(RIM, GOLD, 0, 31, 0, 144, 65, 139)
	_p(BARREL, LIGHT, 0, 115, 0, 18, 188, 18)
	_drive("wheel", Vector3(0, 189, 30))
	for i in 6:
		var a = i * TAU / 6
		var paint = [RUBY, ORANGE, LIGHT, JADE, WATER, PINK][i]
		_p(
			BALL,
			paint,
			62 * cos(a),
			189 + 62 * sin(a),
			33,
			137,
			55,
			21,
			Vector3(0, 0, i * 60 - 18)
		)
		_p(
			BALL,
			IVORY,
			52 * cos(a),
			189 + 52 * sin(a),
			43,
			73,
			11,
			8,
			Vector3(0, 0, i * 60 - 18)
		)
	_p(BARREL, GOLD, 0, 189, 25, 53, 86, 53, Vector3(90, 0, 0))
	_p(BALL, LIGHT, 0, 189, 68, 32, 32, 20)


func _carousel():
	_p(BARREL, RUBY, 0, 16, 0, 260, 32, 260)
	_p(BARREL, GOLD, 0, 33, 0, 250, 9, 250)
	_p(BARREL, WALNUT, 0, 145, 0, 31, 230, 31)
	_p(CONE, RUBY, 0, 260, 0, 258, 86, 258)
	_p(RIM, LIGHT, 0, 218, 0, 260, 101, 260)
	_p(BALL, LIGHT, 0, 306, 0, 30, 30, 30)
	_drive("ride", Vector3.ZERO)
	for j in 4:
		var a = TAU * j / 4
		var x = 82 * cos(a)
		var z = 82 * sin(a)
		_p(BARREL, LIGHT, x, 129, z, 6, 183, 6)
		var y = 108 + (j % 2) * 24
		_p(BALL, IVORY, x, y, z, 74, 34, 34, Vector3(0, -j * 90, 0))
		_p(BALL, IVORY, x + 25 * cos(a), y + 17, z + 25 * sin(a), 23, 47, 23)
		_p(
			BALL,
			IVORY,
			x + 33 * cos(a),
			y + 40,
			z + 33 * sin(a),
			35,
			23,
			22,
			Vector3(0, -j * 90, 0)
		)
		_p(BALL, JADE if j % 2 else BLUE, x, y + 12, z, 32, 21, 39)
		for s in [-1, 1]:
			_p(BARREL, IVORY, x + 22 * s * cos(a), y - 21, z + 22 * s * sin(a), 9, 35, 9)
	for i in 12:
		var a = i * TAU / 12
		_p(BALL, LIGHT if i % 2 else RUBY, 115 * cos(a), 210, 115 * sin(a), 38, 33, 38)


func _lamp():
	# Ruby lantern with a loop handle, pleated silk and chased brass feet.
	_p(BARREL, INK, 0, 11, 0, 159, 22, 159)
	_p(BARREL, GOLD, 0, 25, 0, 154, 9, 154)
	_p(BALL, WALNUT, 0, 42, 0, 142, 47, 142)
	_p(BALL, RUBY, 0, 148, 0, 213, 213, 213)
	for i in 12:
		var a = TAU * i / 12
		_p(BALL, ORANGE if i % 2 else RUBY, 97 * cos(a), 148, 97 * sin(a), 27, 120, 27)
	for i in range(-3, 4):
		var r = 224 - 6 * i * i
		_p(RIM, WALNUT if i % 2 else GOLD, 0, 148 + 21 * i, 0, r, 45, r)
	for y in [64, 232]:
		_p(BARREL, GOLD, 0, y, 0, 151, 18, 151)
		_p(RIM, LIGHT, 0, y + 6, 0, 154, 57, 154)
	_p(BALL, WALNUT, 0, 247, 0, 133, 37, 133)
	_p(RIM, GOLD, 0, 282, 0, 85, 103, 85, Vector3(90, 0, 0))
	_p(BOX, LIGHT, 0, 148, 115, 52, 52, 7, Vector3(0, 0, 45))
	_p(BOX, RUBY, 0, 148, 120, 32, 32, 5, Vector3(0, 0, 45))


func _globe():
	# Winter in 4B. An open glass rim leaves the miniature street in focus.
	_p(BARREL, WALNUT, 0, 26, 0, 211, 52, 186)
	for y in [8, 48]:
		_p(BARREL, GOLD, 0, y, 0, 216, 8, 192)
	_p(BOX, LIGHT, 0, 27, 94, 58, 18, 6)
	_p(BALL, BLUE, 0, 165, -55, 208, 223, 71)
	_p(RIM, JADE, 0, 165, 0, 255, 95, 255, Vector3(90, 0, 0))
	_p(RIM, IVORY, 0, 165, 4, 237, 57, 237, Vector3(90, 0, 0))
	_p(BALL, IVORY, 0, 78, 0, 170, 54, 142)
	_p(BOX, RUBY, -18, 126, 0, 65, 78, 45)
	_p(CONE, WALNUT, -18, 184, 0, 101, 61, 73)
	_p(CONE, IVORY, -18, 191, 0, 94, 55, 71)
	_p(BOX, GOLD, -18, 123, 23, 19, 34, 5)
	for s in [-1, 1]:
		_p(BOX, LIGHT, -18 + s * 18, 150, 23, 13, 13, 6)
	for j in 3:
		_p(CONE, JADE, 48, 123 + 25 * j, 7, 66 - 10 * j, 61, 55 - 8 * j)
		_p(CONE, IVORY, 48, 133 + 25 * j, 7, 63 - 10 * j, 56, 55 - 8 * j)
	_p(BALL, IVORY, -68, 231, 29, 12, 43, 12, Vector3(0, 0, -44))
	_drive("snow", Vector3(0, 165, 0))
	for i in 24:
		var y = -71 + fmod(i * 61., 159.)
		var r = sqrt(99 * 99 - y * y)
		_p(BALL, IVORY, r * sin(i * 2.4), 165 + y, r * cos(i * 2.4), 7, 7, 7)


func _rocket():
	# Tin moon rocket. Three landing fins end in turned brass feet.
	for i in 3:
		var a = TAU * i / 3 + PI
		_p(
			BALL,
			RUBY,
			80 * sin(a),
			70,
			80 * cos(a),
			28,
			151,
			60,
			Vector3(-24, rad_to_deg(a), 0)
		)
		_p(BALL, GOLD, 104 * sin(a), 12, 104 * cos(a), 30, 24, 30)
	_p(BARREL, INK, 0, 63, 0, 85, 49, 85)
	_p(BALL, IVORY, 0, 158, 0, 151, 238, 151)
	_p(CONE, RUBY, 0, 268, 0, 122, 105, 122)
	_p(RIM, GOLD, 0, 217, 0, 142, 82, 142)
	_p(RIM, GOLD, 0, 87, 0, 132, 80, 132)
	_p(BARREL, INK, 0, 161, 75, 69, 22, 69, Vector3(90, 0, 0))
	_p(RIM, GOLD, 0, 161, 87, 77, 121, 77, Vector3(90, 0, 0))
	_p(BALL, WATER, 0, 161, 85, 51, 51, 12)
	_p(BALL, IVORY, -11, 171, 91, 10, 15, 4, Vector3(0, 0, -32))
	for s in [-1, 1]:
		for i in 3:
			_p(BALL, COCOA, s * 47, 126 + i * 21, 57, 8, 8, 8)


func _jack():
	# Spring toy with a hinged lid, a pleated collar and a two-point cap.
	_p(BOX, RUBY, 0, 60, 0, 167, 120, 138)
	_p(BOX, WALNUT, 0, 157, -80, 163, 113, 17, Vector3(-13, 0, 0))
	for y in [9, 113]:
		_p(BOX, GOLD, 0, y, 0, 180, 15, 148)
	_p(BOX, LIGHT, 0, 61, 71, 55, 55, 7, Vector3(0, 0, 45))
	_p(BOX, BLUE, 0, 61, 76, 38, 38, 6, Vector3(0, 0, 45))
	_p(BARREL, GOLD, 99, 60, 0, 17, 51, 17, Vector3(0, 0, -90))
	_p(BOX, LIGHT, 127, 80, 0, 11, 49, 12)
	_p(BALL, WATER, 137, 104, 0, 39, 27, 27)
	for i in 6:
		_p(RIM, LIGHT, 0, 124 + 11 * i, 0, 63, 44, 63, Vector3(0, 0, 12))
	_drive("jack", Vector3(0, 151, 0))
	for s in [-1, 1]:
		_p(BALL, IVORY, s * 37, 169, 0, 85, 29, 110, Vector3(0, 0, s * 11))
		_p(BALL, JADE if s == 1 else RUBY, s * 30, 260, 0, 55, 87, 63, Vector3(0, 0, -s * 51))
		_p(BALL, LIGHT, s * 65, 282, 0, 24, 24, 24)
	_p(BALL, IVORY, 0, 216, 7, 125, 102, 103)
	_eyes(21, 222, 54, 13)
	_p(BALL, RUBY, 0, 206, 58, 27, 26, 27)
	_p(BALL, INK, 0, 191, 52, 23, 12, 9)


func _crown():
	_p(BALL, WALNUT, 0, 23, 0, 305, 46, 207)
	_p(BALL, RUBY, 0, 42, 0, 298, 52, 208)
	_p(BALL, RUBY, 0, 131, 0, 188, 154, 183)
	for i in 8:
		var a = TAU * i / 8
		var yaw = rad_to_deg(a)
		_p(BALL, GOLD, 99 * sin(a), 122, 99 * cos(a), 41, 111, 29, Vector3(17, yaw, 0))
		_p(BALL, LIGHT, 114 * sin(a), 177, 114 * cos(a), 33, 33, 33)
		_p(BALL, GOLD, 56 * sin(a), 188, 56 * cos(a), 25, 24, 142, Vector3(25, yaw, 0))
		_p(BALL, IVORY, 86 * sin(a), 96, 86 * cos(a), 17, 21, 17)
	_p(BARREL, GOLD, 0, 84, 0, 186, 50, 186)
	_p(RIM, LIGHT, 0, 67, 0, 205, 62, 205)
	_p(BOX, INK, 0, 109, 112, 46, 46, 14, Vector3(0, 0, 45))
	_p(BOX, JADE, 0, 109, 122, 33, 33, 15, Vector3(0, 0, 45))
	_p(BALL, GOLD, 0, 224, 0, 61, 38, 61)
	_p(BOX, LIGHT, 0, 260, 0, 49, 49, 21, Vector3(0, 0, 45))
	_p(BOX, JADE, 0, 260, 14, 32, 32, 14, Vector3(0, 0, 45))


func _train():
	_p(BOX, WALNUT, 0, 64, 0, 278, 37, 141)
	_p(BOX, RUBY, 0, 85, 0, 295, 19, 149)
	_p(BOX, WATER, -88, 146, 0, 97, 121, 119)
	_p(BOX, BLUE, -88, 216, 0, 119, 23, 139)
	_p(BOX, LIGHT, -88, 156, 62, 63, 67, 8)
	_p(BOX, INK, -88, 156, 69, 49, 52, 8)
	_p(BOX, LIGHT, -88, 156, 74, 4, 52, 5)
	_p(BARREL, JADE, 46, 129, 0, 102, 171, 102, Vector3(0, 0, 90))
	for x in [1, 47, 102]:
		_p(RIM, GOLD, x, 129, 0, 112, 86, 112, Vector3(0, 0, 90))
	_p(BARREL, INK, 87, 193, 0, 45, 60, 45)
	_p(BARREL, GOLD, 87, 222, 0, 63, 22, 63)
	_p(BALL, LIGHT, 139, 137, 0, 35, 51, 51)
	for x in [-90, 0, 90]:
		for s in [-1, 1]:
			_p(BARREL, INK, x, 46, 65 * s, 92, 22, 92, Vector3(90, 0, 0))
			_p(BARREL, RUBY, x, 46, 77 * s, 77, 9, 77, Vector3(90, 0, 0))
			_p(RIM, LIGHT, x, 46, 82 * s, 70, 42, 70, Vector3(90, 0, 0))
			_p(BALL, GOLD, x, 46, 87 * s, 25, 25, 15)
	_p(BOX, IVORY, 0, 41, 96, 187, 8, 8)
	for i in 3:
		_p(BALL, IVORY, 87 - 17 * i, 240 + 23 * i, 0, 25 + i * 11, 23 + i * 9, 24 + i * 10)


func _cat():
	_p(BALL, IVORY, 0, 110, 0, 144, 194, 134)
	for s in [-1, 1]:
		_p(BALL, IVORY, s * 40, 22, 34, 74, 44, 124)
		_p(CONE, RUBY, s * 57, 260, 0, 69, 78, 71, Vector3(0, 0, -s * 15))
	_p(BALL, IVORY, 0, 212, 0, 189, 151, 145)
	for s in [-1, 1]:
		_p(BALL, INK, s * 34, 223, 67, 31, 8, 7, Vector3(0, 0, s * 8))
		_p(BALL, PINK, s * 50, 204, 62, 26, 15, 8)
		_p(BALL, INK, s * 9, 191, 70, 23, 5, 5, Vector3(0, 0, s * 24))
		for i in 3:
			_p(BOX, WALNUT, s * 77, 200 + i * 10, 55, 42, 3, 4, Vector3(0, 0, s * (i - 1) * 9))
	_p(BALL, RUBY, 0, 204, 74, 18, 13, 8)
	_p(BALL, RUBY, 0, 145, 0, 161, 31, 141)
	_p(BALL, GOLD, 0, 131, 79, 34, 34, 29)
	_p(BARREL, GOLD, 29, 83, 68, 104, 22, 104, Vector3(90, 0, 0))
	_p(BOX, RUBY, 29, 83, 82, 36, 36, 5, Vector3(0, 0, 45))
	_p(BALL, IVORY, 60, 90, 81, 52, 69, 41, Vector3(0, 0, -28))
	_drive("paw", Vector3(-61, 94, 26))
	_p(BALL, IVORY, -93, 134, 34, 48, 138, 56, Vector3(0, 0, 22))
	_p(BALL, IVORY, -114, 201, 34, 57, 62, 54)
	_p(BALL, PINK, -114, 201, 58, 25, 25, 10)


func _music_box():
	_p(BOX, BLUE, 0, 39, 0, 222, 78, 172)
	for y in [11, 77]:
		_p(BOX, GOLD, 0, y, 0, 231, 16, 177)
	for s in [-1, 1]:
		_p(BALL, LIGHT, s * 82, 40, 86, 16, 16, 12)
		_p(BOX, GOLD, s * 88, 140, -97, 11, 128, 14, Vector3(-14, 0, 0))
	_p(BOX, WALNUT, 0, 141, -96, 198, 132, 18, Vector3(-14, 0, 0))
	_p(BOX, WATER, 0, 141, -85, 162, 109, 8, Vector3(-14, 0, 0))
	_p(BOX, LIGHT, 0, 42, 89, 35, 35, 8, Vector3(0, 0, 45))
	_p(BOX, JADE, 0, 42, 94, 19, 19, 7, Vector3(0, 0, 45))
	_drive("song", Vector3.ZERO)
	_p(BARREL, INK, 0, 92, 0, 134, 14, 134)
	_p(RIM, LIGHT, 0, 98, 0, 129, 48, 129)
	# A little spinning swan, with raised foil wings.
	_p(BALL, IVORY, 0, 147, 0, 125, 79, 84)
	for s in [-1, 1]:
		_p(BALL, LIGHT, 27, 173, s * 32, 117, 43, 22, Vector3(0, 0, 34))
		_p(BALL, IVORY, 22, 154, s * 40, 97, 29, 19, Vector3(0, 0, 19))
	_p(BALL, IVORY, -44, 191, 0, 33, 106, 34, Vector3(0, 0, -9))
	_p(BALL, IVORY, -50, 239, 0, 57, 46, 42)
	_p(BALL, ORANGE, -83, 235, 0, 35, 16, 24)
	for s in [-1, 1]:
		_p(BALL, INK, -53, 243, s * 18, 9, 10, 8)
