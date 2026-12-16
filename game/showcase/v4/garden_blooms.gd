extends "res://showcase/ink_stage.gd"
## The same cutting goes from the hanging gardens to the sill in 4B.
## Positions are in Overlook deck metres. The order runs left to right.
const BEDS = [Vector3(14., .88, -8.8), Vector3(16.5, .88, -8.8), Vector3(19., .88, -8.8)]
const KEEPER = Vector3(21., 0., -6.67)
const LILY = 0
const POPPY = 1
const MARIGOLD = 2
var grips = []
var _roots = []
var _heads = []
var _plucked = [-1., -1., -1.]
var _beds = []
var _basket = Node3D.new()
var _keeper = Node3D.new()
var _eyes
var _smile = Node3D.new()
var _hands = []
var _legs = []
var _pins = []
var _attention = 0.
var _glee = 0.
var _shift = -1
var _change = 0.


# One draw per finish per moving bunch. The stems, petal folds and buds
# are solid geometry, with local metre charts on the cut surfaces.
class Layer:
	var surface = SurfaceTool.new()
	var empty = true

	func _init():
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	func tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color):
		var along = a.direction_to(b)
		var normal = (c - a).cross(along).normalized()
		var across = along.cross(normal)
		surface.set_normal(normal)
		surface.set_color(ca)
		surface.set_uv(Vector2(a.dot(along), a.dot(across)))
		surface.add_vertex(a)
		surface.set_color(cb)
		surface.set_uv(Vector2(b.dot(along), b.dot(across)))
		surface.add_vertex(b)
		surface.set_color(cc)
		surface.set_uv(Vector2(c.dot(along), c.dot(across)))
		surface.add_vertex(c)
		empty = false

	func quad(a, b, c, d, first, last):
		tri(a, b, c, first, first, last)
		tri(c, d, a, last, last, first)

	# A tapered ring between two points with optional turned fluting.
	func ring(a: Vector3, b: Vector3, lo, hi, shade: Color, sides = 6, rib = 0., rim = 0.):
		var frame = Basis.IDENTITY if a == b else Basis(Quaternion(Vector3.UP, a.direction_to(b)))
		var prev = frame.x
		for i in range(1, sides + 1):
			var angle = TAU * i / sides
			var ray = frame.x * cos(angle) + frame.z * sin(angle)
			var left = (i - 1) % 2
			var right = i % 2
			quad(
				a + lo * prev * (1. - rib * left),
				a + lo * ray * (1. - rib * right),
				b + hi * ray * (1. - rim * right),
				b + hi * prev * (1. - rim * left),
				shade,
				shade
			)
			prev = ray

	# A folded lamina. Pointed blades taper, poppies cup at the outer
	# rim and the marigold petals have a scalloped, double-lobed tip.
	func blade(base, axis, across, curl, shade: Color, kind = -1):
		var root = shade.darkened(.39)
		var tip = shade.lightened(.095)
		var ridge = base
		var width = across * .065
		var edge = base
		var prior = root
		for i in range(1, 5):
			var u = i * .25
			var belly = sin(PI * u)
			var w = belly * (.8 + .38 * u) + .04
			var bend = belly * .44 - u * u * .39
			var fold = -.16
			if kind == POPPY:
				w = [.46, .82, 1., .61][i - 1]
				bend = u * u
				fold = .22
			elif kind == MARIGOLD:
				w = [.54, .81, 1., .68][i - 1]
				bend = sin(1.88 * u)
				fold = -.22
			var tint = root.lerp(tip, u)
			var mid = base + axis * u + curl * bend
			var lip = mid + curl * fold * (belly + .13)
			var wing = across * w
			if i == 4 and kind in [POPPY, MARIGOLD]:
				lip += axis * (.042 if kind == MARIGOLD else -.09)
			quad(edge - width, ridge, mid, lip - wing, prior, tint)
			quad(ridge, edge + width, lip + wing, mid, prior, tint)
			edge = lip
			ridge = mid
			width = wing
			prior = tint

	func finish(parent: Node3D, key, intensity):
		if empty:
			return
		var paint := MatLib.get_mat(key).duplicate() as StandardMaterial3D
		paint.uv1_triplanar = false
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.emission_enabled = true
		paint.emission = Color.WHITE
		paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		paint.emission_energy_multiplier = intensity
		paint.normal_scale = .12
		surface.generate_tangents()
		var draw = MeshInstance3D.new()
		draw.name = key.capitalize()
		draw.mesh = surface.commit()
		draw.material_override = paint
		draw.visibility_range_end = 35.
		parent.add_child(draw)


class Posy:
	var leaves = Layer.new()
	var petals = Layer.new()

	func finish(parent):
		leaves.finish(parent, "plant", 1.57)
		petals.finish(parent, "porcelain", .82)

	func stem(start: Vector3, centre: Vector3, kind: int, radius: float, turn: float):
		var bend = Vector3(sin(turn), 0., cos(turn)) * radius * .37
		var width = radius * .066
		var previous = start
		var green = Color("88cf69") if kind != POPPY else Color("69ee85")
		for j in range(1, 6):
			var u = j * .2
			var joint = start.lerp(centre, u) + bend * sin(u * PI)
			leaves.ring(previous, joint, width, width, green)
			previous = joint
			if j == 5:
				continue
			var direction = Vector3.RIGHT.rotated(Vector3.UP, turn + j * 2.49)
			var axis = (direction * (1.3 - u) + Vector3.UP * .74) * radius
			var transverse = direction.cross(Vector3.UP) * radius
			var tint = green.lerp(Color("a1e990"), u)
			leaves.blade(joint, axis, transverse * .29, Vector3.UP * radius * .72, tint)
		var normal = Vector3(.35 * sin(turn), .31 + .32 * cos(turn), 1.).normalized()
		var frame = Basis(Quaternion(Vector3.BACK, normal)).rotated(normal, turn)
		match kind:
			LILY:
				_wreath(centre, frame, radius, 6, .30, .56, Color("fff6df"), kind)
				_stamens(centre, frame, radius)
			POPPY:
				_wreath(centre, frame, radius, 5, .76, .43, Color("ff283a"), kind)
				_disc(centre, normal, radius, Color("2a1323"))
				_pollen(centre, frame, radius, 10, Color("ffda86"))
			MARIGOLD:
				_wreath(centre, frame, radius, 10, .34, .23, Color("ff9a17"), kind)
				_wreath(
					centre,
					frame.rotated(normal, .3),
					radius * .76,
					8,
					.44,
					.54,
					Color("ffbe26"),
					kind
				)
				_wreath(centre, frame, radius * .48, 6, .52, 1.17, Color("ffeb69"), kind)
				_disc(centre, normal, radius, Color("d66716"))
				_pollen(centre, frame, radius, 8, Color("ffca23"))

	func _wreath(centre, frame, size, count, width, curl, colour, kind):
		for j in count:
			var angle = j * TAU / count
			var axis = frame.x * cos(angle) + frame.y * sin(angle)
			var side = frame.z.cross(axis)
			var length = size * (1. if j % 2 == 0 else .89)
			var arch = frame.z * size * curl
			var shade = colour.darkened(.093 * (j % 2))
			petals.blade(centre, axis * length, side * size * width, arch, shade, kind)

	func _stamens(p, frame, size):
		for j in 6:
			var ray = frame.x.rotated(frame.z, j * TAU / 6.)
			var top = p + size * (ray * .27 + frame.z * .47)
			petals.ring(p, top, size * .021, size * .017, Color("ffd165"), 4)
			petals.ring(top, top + ray * size * .14, size * .048, size * .035, Color("ba5016"), 5)

	func _disc(p, n, size, shade):
		var top = p + n * size * .24
		petals.ring(p, top, size * .26, size * .30, shade, 12)
		petals.ring(top, top + n * size * .12, size * .30, size * .008, shade, 12)

	func _pollen(p, frame, size, count, colour):
		for i in count:
			var at = p + size * (.24 * frame.z + frame.x.rotated(frame.z, TAU * i / count) * .22)
			petals.ring(at, at + frame.z * size * .14, size * .055, size * .028, colour, 4)


# Three fluted strata of celadon under a turned brass rim. Stems begin
# inside the neck and retain the same sockets as the order grows.
static func bouquet(parent, order: Array) -> Node3D:
	var vessel = Node3D.new()
	vessel.name = "FlowerOrder"
	parent.add_child(vessel)
	var cut = Posy.new()
	var brass = Layer.new()
	var teal = Color("1d9284")
	var ivory = Color("fff1cb")
	var gold = Color("ffcd72")
	var up = Vector3.UP
	brass.ring(Vector3.ZERO, up * .014, .075, .076, gold, 28)
	cut.petals.ring(up * .014, up * .043, .076, .052, teal, 28)
	cut.petals.ring(up * .043, up * .133, .052, .096, teal, 28, 0., .14)
	cut.petals.ring(up * .133, up * .167, .096, .082, teal, 28, .14)
	brass.ring(up * .167, up * .177, .082, .08, gold, 28)
	cut.petals.ring(up * .177, up * .208, .08, .046, ivory, 28)
	cut.petals.ring(up * .208, up * .237, .046, .064, teal, 28)
	brass.ring(up * .237, up * .25, .064, .065, gold, 28)
	brass.ring(up * .25, up * .25, .065, .047, gold, 28)
	cut.petals.ring(up * .235, up * .25, .045, .047, Color("192c33"), 28)
	cut.petals.ring(up * .235, up * .235, .045, .001, Color("192c33"), 28)
	brass.finish(vessel, "brass", .28)
	for i in mini(3, order.size()):
		var kind = order[i]
		if kind not in [LILY, POPPY, MARIGOLD]:
			continue
		var socket = i - 1
		var point = Vector3(socket * .137, .462 - absf(socket) * .066, .021 * socket)
		cut.stem(Vector3(socket * .022, .234, 0.), point, kind, .076, .56 + 2.23 * i)
	cut.finish(vessel)
	return vessel


func build():
	if not _beds.is_empty():
		return
	for kind in BEDS.size():
		var bed = Node3D.new()
		add_child(bed)
		bed.name = ["StarLily", "Poppy", "Marigold"][kind]
		bed.position = BEDS[kind]
		_beds.append(bed)
		for row in 2:
			var sprays = Node3D.new()
			bed.add_child(sprays)
			var bunch = Posy.new()
			var count = 4 - row
			for i in count:
				var x = (i - (count - 1) * .5) * .52
				var seed_angle = 1.27 + i * 2.21 + row * .86 + kind * .23
				var h = .694 + .087 * sin(seed_angle * .68) - .243 * row
				var at = Vector3(x * .93, -.022, -.154 + .325 * row)
				var head = Vector3(x, h, at.z + .07 * sin(seed_angle))
				var size = .19 + .019 * cos(seed_angle) - .027 * row
				if row == 1 and i == 1:
					# The glove and the separate cutting share this moving pivot.
					var grip = Node3D.new()
					grip.name = "Cutting"
					sprays.add_child(grip)
					grip.position = head
					grips.append(grip)
					_roots.append(at)
					_heads.append(head)
					var cutting = Posy.new()
					cutting.stem(at - head, Vector3.ZERO, kind, size, seed_angle)
					cutting.finish(grip)
				else:
					bunch.stem(at, head, kind, size, seed_angle)
			bunch.finish(sprays)
	if conductor:
		add_child(_keeper)
		_keeper.name = "MarketBasket"
		_keeper.position = KEEPER
		_keeper.rotation.y = -.24
		_keeper.add_child(_basket)
		contact(_keeper, Vector3.ZERO, .79, .54)
		_body()
		_accessories()
		_face_and_limbs()
		for part in _keeper.find_children("*", "GeometryInstance3D", true, false):
			part.visibility_range_end = 32.
		advance(0., 0, -1, 0.)


# Bake each set of fixed strokes separately so the trim can be swapped
# without rebuilding the body or sharing poses with another character.
func _ink(group):
	var strokes = {}
	for pivot in group.get_children():
		for draw in pivot.get_children():
			if not strokes.has(draw.mesh):
				strokes[draw.mesh] = []
			strokes[draw.mesh].append(pivot.transform * draw.transform)
		pivot.free()
	for mesh in strokes:
		var instances = MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = mesh
		instances.instance_count = strokes[mesh].size()
		for j in instances.instance_count:
			instances.set_instance_transform(j, strokes[mesh][j])
		var drawing = MultiMeshInstance3D.new()
		drawing.multimesh = instances
		group.add_child(drawing)


func _body():
	# Split cane sides, narrow foot, alternating coils at the rim, and a
	# porcelain oval on the front that gives the eyes a quiet background.
	ball(_basket, 0., -.018, 0., .771, .67, .499, "Black")
	for i in 8:
		var y = i * .078 - .282
		var w = .574 + i * .034
		ball(_basket, 0., y, 0., w, .14, w * .69, "Black")
		ball(_basket, 0., y + .006, 0., w + .012, .075, w * .698, "Nickel")
		for side in [-1, 1]:
			var turn = .80 + (i % 2) * .09
			var x = side * w * .49 * turn
			var depth = .344 * w * sqrt(1. - turn * turn)
			ball(_basket, x, y, depth, .059, .104, .053, "Pearl").rotation.z = -.27 * side
	ball(_basket, 0., .283, 0., .873, .14, .588, "Black")
	ball(_basket, 0., .288, 0., .885, .056, .61)
	ball(_basket, 0., .317, 0., .77, .086, .505, "Black")
	ball(_basket, 0., -.31, 0., .597, .082, .419, "Black")
	ball(_basket, 0., -.309, 0., .62, .04, .433)
	ball(_basket, 0., .0, .226, .598, .548, .207, "Black")
	ball(_basket, 0., .001, .24, .569, .515, .2)
	ball(_basket, 0., -.024, .362, .097, .065, .093, "Black")
	ball(_basket, -.018, -.013, .404, .027, .012, .013)
	for side in [-1, 1]:
		ball(_basket, .181 * side, -.071, .316, .074, .028, .016, "Nickel")
		ball(_basket, .082 * side, .188, .317, .136, .026, .021, "Black").rotation.z = -.13 * side
	var prev = Vector3(.348, .254, -.07)
	for i in range(1, 17):
		var a = PI * i / 16.
		var end = Vector3(.348 * cos(a), .254 + .483 * sin(a), -.07)
		bar(_basket, prev, end, .064)
		bar(_basket, prev + Vector3.BACK * .026, end + Vector3.BACK * .026, .027, "Pearl")
		prev = end
	_ink(_basket)


func _accessories():
	# A flower at breakfast, a striped bow for the market rush, and a
	# little moon on the handle for the night rounds.
	for i in 3:
		var pin = Node3D.new()
		_basket.add_child(pin)
		pin.position = Vector3(-.292 + .292 * i, .381 + .012 * (i % 2), .151)
		_pins.append(pin)
	var bud = _pins[0]
	for i in 7:
		var angle = i * TAU / 7.
		var x = .083 * sin(angle)
		var y = .083 * cos(angle)
		ball(bud, x, y, 0., .105, .162, .065, "Black").rotation.z = -angle
		ball(bud, x, y, .014, .079, .144, .064).rotation.z = -angle
	ball(bud, 0., 0., .028, .144, .144, .069, "Black")
	ball(bud, -.012, .016, .058, .057, .042, .011)
	var bow = _pins[1]
	for side in [-1, 1]:
		ball(bow, .14 * side, 0., 0., .328, .195, .099, "Black").rotation.z = .34 * side
		for j in 3:
			ball(bow, (.09 + .065 * j) * side, .02 * j, .048, .034, .092 + .018 * j, .019)
	ball(bow, 0., 0., .043, .145, .134, .084, "Black")
	ball(bow, 0., 0., .069, .119, .105, .085)
	var moon = _pins[2]
	ball(moon, 0., 0., 0., .316, .333, .056, "Black")
	ball(moon, 0., 0., .022, .272, .283, .06)
	ball(moon, -.032, .035, .046, .216, .214, .058, "Black")
	for i in 2:
		ball(moon, -.074, .068, .082, .096, .018, .018).rotation.z = i * PI * .5
	for pin in _pins:
		_ink(pin)


func _face_and_limbs():
	_eyes = face(_basket, 0., .083, .347, 2.73)
	_basket.add_child(_smile)
	_smile.position = Vector3(0., -.122, .329)
	ball(_smile, 0., 0., 0., .221, .13, .049, "Black")
	ball(_smile, 0., .027, .019, .163, .043, .015)
	ball(_smile, 0., -.033, .016, .119, .033, .018, "Nickel")
	_ink(_smile)
	for side in [-1, 1]:
		var boot = Node3D.new()
		_keeper.add_child(boot)
		boot.position.x = .147 * side
		boot.rotation.y = .225 * side
		ball(boot, 0., .069, .043, .234, .136, .377, "Black")
		ball(boot, 0., .079, .071, .21, .124, .336)
		ball(boot, 0., .145, -.033, .193, .076, .182, "Black")
		ball(boot, 0., .168, -.033, .161, .06, .174)
		_ink(boot)
		var leg = MeshInstance3D.new()
		_keeper.add_child(leg)
		leg.mesh = conductor.sleeve
		leg.extra_cull_margin = .13
		_legs.append(leg)
		_hands.append(arm(_basket, Vector3(side * .321, .016, .04), side, .455))


func ripe(index):
	return index >= 0 and index < grips.size() and _plucked[index] < 0.


func pluck(index):
	if ripe(index):
		_plucked[index] = 0.


func _regrow(index, delta):
	var t = _plucked[index] + delta
	var grip = grips[index]
	if t >= .78:
		_plucked[index] = -1.
		grip.position = _heads[index]
		grip.scale = Vector3.ONE
		grip.show()
		return
	_plucked[index] = t
	# The wrist reaches the centre at .2 seconds. Lift the cutting out
	# towards the glove before a new stem springs up from the soil.
	var pull = smoothstep(.195, .35, t)
	var growth = smoothstep(.43, .73, t)
	var reach = 1. - smoothstep(.24, .38, t)
	var size = reach + growth + .086 * sin(PI * smoothstep(.61, .78, t))
	var bob = .035 * sin(TAU * smoothstep(.1, .285, t))
	var lift = Vector3(0., bob + .111 * pull, .135 * pull)
	grip.position = _roots[index].lerp(_heads[index], growth) if t >= .38 else _heads[index] + lift
	grip.scale = Vector3.ONE * maxf(.002, size)
	grip.visible = size > .025


func advance(delta, shift, focus, cheer):
	age += delta
	var gain = 1. - exp(-10. * delta) if delta > 0. else 1.
	_attention = lerpf(_attention, float(focus in [0, 1, 2]), gain)
	_glee = lerpf(_glee, clampf(cheer, 0., 1.), gain)
	for i in _beds.size():
		if _plucked[i] >= 0.:
			_regrow(i, delta)
		var bed = _beds[i]
		var pick = float(focus == i)
		var size = 1. + .086 * pick + .105 * _glee
		bed.scale.y = lerpf(bed.scale.y, size, gain)
		for j in 2:
			var spray = bed.get_child(j)
			var sway = sin(1.83 * age + i * 1.2 + 2.33 * j)
			spray.rotation.z = sway * (.025 + .037 * _glee)
			spray.rotation.x = lerpf(spray.rotation.x, .036 * sway + .16 * pick, gain)
	if not _eyes:
		return
	var next = posmod(shift, 3)
	if _shift != next:
		if _shift >= 0:
			_change = 1.
		_shift = next
		for i in 3:
			_pins[i].visible = i == next
	_change = maxf(0., _change - delta * 2.2)
	var cam = get_viewport().get_camera_3d()
	eye = to_local(cam.global_position) if cam else KEEPER + Vector3.BACK
	var glance = _keeper.to_local(to_global(eye))
	var tap = .001 * (Time.get_ticks_msec() - int(_eyes.get_meta("visit_tap", -5000)))
	var surprise = 1. - smoothstep(.075, .52, tap)
	var swing = sin(age * 3.17)
	var wave = sin(age * 7.42)
	var sway = swing * (.018 + .038 * _glee)
	var turn = clampf(atan2(glance.x, maxf(.1, glance.z)), -.73, .58)
	_basket.position = Vector3(sway, 1.372 + sway + maxf(.108 * _glee, .078 * surprise), 0.)
	_basket.rotation.y = lerpf(_basket.rotation.y, turn * .87 - .214 * _attention, gain)
	_basket.rotation.z = .04 * swing + .077 * wave * _glee - .105 * _change
	var height = 1. + .024 * wave + .083 * surprise + .145 * _change * cos(PI * _change)
	_basket.scale = Vector3(1. / sqrt(height), height, 1.)
	_smile.scale.y = .46 + .18 * swing + .5 * _glee + .58 * surprise
	_smile.scale.x = 1. - .55 * surprise
	_pins[next].rotation.z = .098 * swing + .17 * _glee * wave
	for i in 2:
		_gesture(i, wave, gain, surprise)
	snap = maxf(_glee, surprise)
	for cue in cues:
		cue.call()


func _gesture(i, wave, gain, surprise):
	var side = 2 * i - 1
	var foot = Vector3(.147 * side, .166, -.033)
	var hip = _basket.transform * Vector3(.139 * side, -.284, 0.)
	var axis = Basis(Quaternion(Vector3.UP, foot.direction_to(hip)))
	var leg = _legs[i]
	leg.transform = Transform3D(
		axis * Basis.from_scale(Vector3(.075, foot.distance_to(hip), .075)), foot.lerp(hip, .5)
	)
	var bow = axis.transposed() * Vector3(side * .08, 0., .091)
	leg.set_instance_shader_parameter("arc", Vector2(bow.x, bow.z) / .075)
	var reach = maxf(_glee, surprise)
	var wrist = Vector3(side * .479, -.052 + .044 * wave * side, .225)
	var angle = -.98
	if i == 0:
		wrist = wrist.lerp(Vector3(-.618, .056, .128), _attention)
		angle += 1.12 * _attention
	elif _shift == 0:
		wrist.y += .174 + .101 * wave
		angle = 1.13 + .63 * wave
	elif _shift == 1:
		wrist.y += .044 * sin(age * 11.)
		wrist.x += .111
	else:
		wrist = Vector3(.433, .184, .289)
		angle = 1.89
	wrist = wrist.lerp(Vector3(side * .506, .23 + .075 * wave * side, .215), reach)
	_hands[i].position = _hands[i].position.lerp(wrist, gain)
	_hands[i].rotation.z = side * lerpf(angle, 1.34 + .52 * wave, reach)
