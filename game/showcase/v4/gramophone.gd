extends Node3D
## The east-wall record cabinet in 4B. Positions are cabinet-local metres.
## +Z faces the rug. Only the server's selected side can turn the platter.
const Joinery = preload("res://showcase/shop_backdrops.gd")
const TITLES = ["ROOF", "STREET", "HALF BAKED", "ARCADE", "HARUKIYA", "OVERLOOK", "RAILCAR"]
const INKS = ["383672", "974339", "ad6419", "155c56", "85284c", "195b85", "47602b"]
const PAPER = Color("fff0c4")
const LEAF = Color("ffce74")
const BRASS = Color("d79444")
const ROSE = Color("a0522f")
const WOOD = Color("613123")
const EBONY = Color("251826")
const JADE = Color("115653")
const MINT = Color("70f8db")
const RUBY = Color("e94239")
const WAX = Color("11101b")
const STEP = .257
const FILE = Vector3(0, .721, .37)
const TILT = -.39
const SPINDLE = Vector3(.273, 1.178, .092)
const PIVOT = Vector3(.44, 1.268, -.078)
const HEAD = Vector3(0, -.032, .225)
const REACH = 2.45

var _kit
var _cards: Array[Node3D] = []
var _papers: Array[StandardMaterial3D] = []
var _legends: Array[Label3D] = []
var _ring: Node3D
var _side: Node3D
var _seal: MeshInstance3D
var _arm: Node3D
var _pointer: Node3D
var _dial: Label3D
var _stop: CollisionShape3D
var _rotation := 0.


func install(h):
	if _dial:
		return
	name = "ParlourGramophone"
	position = Vector3(5.43, 3 * h.H, -5.58)
	rotation.y = -PI * .5
	_casework()
	_horn()
	_deck()
	_dial = _legend(h, self, "FOUR B", Vector3(0, .977, .352), 1.08, .083)
	for i in 7:
		_jacket(h, i)
	var body = StaticBody3D.new()
	add_child(body)
	_stop = CollisionShape3D.new()
	_stop.shape = BoxShape3D.new()
	_stop.shape.size = Vector3(1.94, 1.12, .775)
	_stop.position = Vector3(0, .56, .052)
	body.add_child(_stop)
	visibility_changed.connect(_follow_room)
	_follow_room()
	animate(0., 0, -1, -1, 0, false)


func _follow_room():
	_stop.set_deferred("disabled", not is_visible_in_tree())


func _legend(h, parent, words, at, width, height):
	var label: Label3D = h.title(parent, words, at, width)
	label.outline_size = 0
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.modulate = PAPER
	_letter(label, words, width, height)
	return label


func _letter(label: Label3D, words, width, height):
	var span = label.font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	label.text = words
	label.pixel_size = minf(height / 64., width / maxf(1., span))


# Freeze each moving assembly separately with the arcade's moulding batches.
func _start(title, at):
	_kit = Joinery.new()
	add_child(_kit)
	_kit.name = title
	_kit.position = at
	_kit.add_child(_kit.guards)
	return _kit


func _finish():
	_kit._bake()
	for part in _kit.get_children():
		var finish: StandardMaterial3D = part.material_override
		finish.emission_enabled = true
		finish.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		finish.emission = Color.WHITE
		finish.emission_energy_multiplier = .39
	_kit = null


func _bar(x, y, z, w, h, depth, tint, roll = 0.):
	var wood = _kit._box(_kit, Vector3(x, y, z), Vector3(w, h, depth), _kit._tone(tint))
	wood.rotation.z = roll


func _drum(at, radius, height, tint, axis = Vector3.UP, finish = "metal"):
	var part = _kit._drum(_kit, at, radius, height, _kit._tone(tint, finish))
	part.quaternion = Quaternion(Vector3.UP, axis)
	if radius > .08:
		part.mesh.radial_segments = 56
	return part


func _casework():
	_start("Walnut", Vector3.ZERO)
	_bar(0, .62, -.041, 1.84, .92, .569, WOOD)
	for w in [
		[.166, 1.91, .06, .699, EBONY],
		[.21, 1.89, .03, .68, BRASS],
		[.484, 1.87, .063, .846, EBONY],
		[.521, 1.892, .019, .883, LEAF],
		[.902, 1.89, .027, .673, BRASS],
		[.978, 1.89, .135, .656, ROSE],
		[1.049, 1.92, .028, .697, EBONY],
		[1.068, 1.944, .012, .712, LEAF],
		[1.091, 1.948, .036, .716, WOOD]
	]:
		_bar(0, w[0], 0, w[1], w[2], w[3], w[4])
	_bar(0, .974, .334, 1.18, .119, .012, LEAF)
	_bar(0, .974, .342, 1.15, .106, .011, EBONY)
	_bar(0, .33, .251, 1.78, .206, .018, EBONY)
	for i in range(-18, 19):
		var k := absf(sin(PI * i / 9.))
		_bar(i * .047, .331, .269, .015, .066 + k * .109, .022, BRASS)
	for s in [-1, 1]:
		for z in [-.233, .233]:
			_drum(Vector3(s * .81, .079, z), .063, .156, EBONY)
			_drum(Vector3(s * .81, .04, z), .071, .022, LEAF)
			_drum(Vector3(s * .81, .12, z), .074, .034, BRASS)
		_bar(s * .916, .694, .306, .035, .374, .111, EBONY)
		for j in 3:
			_bar(s * (.708 - .014 * j), .938 + .034 * j, .335, .176 - .05 * j, .011, .009, LEAF)
		_bar(s * .85, .974, .34, .063, .063, .014, BRASS, PI * .25)
		_bar(s * .85, .974, .349, .039, .039, .007, JADE, PI * .25)
		for k in 5:
			_bar(.909 * s, .64, -.15 + k * .081, .044, .541 - .057 * absi(2 - k), .029, ROSE)
	# Ebonised motor plinth, speed governor and parked needle support.
	_bar(.32, 1.122, .063, .765, .033, .5, EBONY)
	_bar(.32, 1.141, .063, .746, .009, .485, BRASS)
	_bar(.32, 1.15, .063, .734, .013, .475, JADE)
	for i in 6:
		_bar(.027, 1.159, -.05 + .043 * i, .073, .006, .016, EBONY)
	_drum(Vector3(.593, 1.166, .189), .061, .018, BRASS)
	_drum(Vector3(.593, 1.187, .189), .046, .036, EBONY)
	_bar(.593, 1.207, .201, .009, .006, .053, LEAF, 0.)
	_drum(Vector3(.478, 1.2, .111), .013, .097, BRASS)
	_drum(Vector3(.478, 1.249, .111), .029, .009, WAX)
	_drum(PIVOT - Vector3.UP * .058, .024, .118, LEAF)
	_drum(PIVOT - Vector3.UP * .097, .046, .029, BRASS)
	_drum(SPINDLE - Vector3.UP * .013, .148, .018, BRASS)
	_drum(SPINDLE - Vector3.UP * .005, .138, .009, EBONY)
	_drum(SPINDLE, .007, .052, LEAF)
	# Brass throat rises from the left foot, bends, then flares into a lily.
	for ring in [
		[1.131, .113, .046, EBONY],
		[1.168, .086, .032, BRASS],
		[1.27, .052, .203, BRASS],
		[1.373, .065, .027, LEAF]
	]:
		_drum(Vector3(-.49, ring[0], -.191), ring[1], ring[2], ring[3])
	_finish()


# Sweep twelve pressed ribs around the elbow. The last rings turn back over
# the edge to give the bell a rolled lip even when seen from the doorway.
func _horn():
	var rows = [
		# centre height and depth, angle from vertical, radius, tint
		[1.36, -.191, 0., .05, BRASS],
		[1.46, -.19, .21, .052, ROSE],
		[1.53, -.154, .67, .057, EBONY],
		[1.578, -.099, 1.04, .071, WOOD],
		[1.618, -.019, 1.19, .091, ROSE],
		[1.642, .056, 1.28, .138, BRASS],
		[1.665, .133, 1.33, .222, BRASS],
		[1.683, .194, 1.33, .324, LEAF],
		[1.69, .222, 1.33, .382, ROSE],
		[1.694, .238, 1.33, .395, LEAF],
		[1.692, .232, 1.33, .407, PAPER],
		[1.689, .219, 1.33, .411, BRASS],
		[1.686, .211, 1.33, .404, ROSE]
	]
	var mesh = SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROUND = 120
	for i in rows.size():
		var row = rows[i]
		var axis := Vector3(0, cos(row[2]), sin(row[2]))
		var turn := axis.cross(Vector3.RIGHT)
		var bloom := smoothstep(2., 9., i)
		for j in ROUND + 1:
			var a = TAU * j / ROUND
			var petal = sin(a * 6.) ** 2
			var ray = cos(a) * Vector3.RIGHT + sin(a) * turn
			var p = Vector3(-.49, row[0], row[1]) + ray * row[3] * (1. + .071 * bloom * petal)
			var colour: Color = row[4].darkened(.15 * (1. - petal))
			if j % 10 == 0 and i >= 3 and i < 9:
				colour = LEAF
			mesh.set_color(colour)
			mesh.set_uv(Vector2(float(j) / ROUND, float(i) / (rows.size() - 1)))
			mesh.add_vertex(p + axis * (.046 * bloom * petal))
			if i and j:
				var k: int = i * (ROUND + 1) + j
				for corner in [k - ROUND - 2, k - 1, k, k, k - ROUND - 1, k - ROUND - 2]:
					mesh.add_index(corner)
	mesh.generate_normals()
	mesh.generate_tangents()
	var horn = MeshInstance3D.new()
	horn.name = "MarigoldBell"
	horn.mesh = mesh.commit()
	var brass = StandardMaterial3D.new()
	brass.cull_mode = BaseMaterial3D.CULL_DISABLED
	brass.vertex_color_use_as_albedo = true
	brass.vertex_color_is_srgb = true
	brass.metallic = .48
	brass.roughness = .29
	brass.emission_enabled = true
	brass.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	brass.emission = Color.WHITE
	brass.emission_energy_multiplier = .52
	horn.material_override = brass
	add_child(horn)


func _deck():
	_side = _start("Shellac", SPINDLE)
	_drum(Vector3.ZERO, .124, .006, WAX, Vector3.UP, "gloss")
	for r in [.116, .091, .088, .069, .055, .043]:
		var groove = _kit._ring(
			_kit, Vector3(0, .003, 0), r, .0008, _kit._tone(Color("4e4953"), "gloss")
		)
		groove.mesh.rings = 52
	_drum(Vector3(0, .003, 0), .041, .003, LEAF)
	_bar(0, .007, -.019, .031, .002, .004, PAPER)
	_bar(0, .007, -.024, .019, .002, .003, PAPER)
	_bar(.102, .004, 0, .023, .001, .002, ROSE)
	_finish()
	_seal = MeshInstance3D.new()
	_seal.mesh = CylinderMesh.new()
	_seal.mesh.top_radius = .036
	_seal.mesh.bottom_radius = .036
	_seal.mesh.height = .002
	_seal.position.y = .005
	_seal.material_override = StandardMaterial3D.new()
	_side.add_child(_seal)
	_arm = _start("Pickup", PIVOT)
	_drum(Vector3.ZERO, .034, .063, BRASS)
	_drum(Vector3(0, .034, 0), .024, .007, PAPER)
	_drum(Vector3(0, 0, .089), .016, .27, LEAF, Vector3.BACK)
	_drum(Vector3(0, 0, -.047), .027, .055, EBONY, Vector3.BACK)
	for z in [.042, .066, .178]:
		_drum(Vector3(0, 0, z), .019, .013, BRASS, Vector3.BACK)
	_drum(HEAD, .043, .033, LEAF, Vector3.BACK)
	_drum(HEAD + Vector3.BACK * .017, .034, .006, EBONY, Vector3.BACK)
	_drum(HEAD + Vector3.BACK * .022, .025, .005, ROSE, Vector3.BACK)
	_drum(HEAD + Vector3.BACK * .026, .009, .005, PAPER, Vector3.BACK)
	_drum(HEAD - Vector3.UP * .055, .003, .027, BRASS)
	_finish()
	_ring = _start("Cue", Vector3.ZERO)
	_drum(Vector3.ZERO, .05, .01, MINT, Vector3.BACK)
	_finish()
	_ring.reparent(_arm, false)
	_ring.position = HEAD - Vector3.BACK * .014
	_pointer = _start("Cursor", Vector3.ZERO)
	for s in [-1, 1]:
		_bar(s * .122, 0, .003, .008, .238, .008, MINT)
		_bar(0, s * .119, .003, .244, .008, .008, MINT)
	_finish()
	_pointer.rotation.x = TILT


func _jacket(h, i):
	var card = _start("Sleeve%d" % i, Vector3((i - 3) * STEP, 0, 0) + FILE)
	card.rotation.x = TILT
	_cards.append(card)
	var dye = Color(INKS[i])
	_bar(0, 0, -.018, .25, .25, .028, LEAF)
	_bar(0, 0, -.004, .24, .24, .006, dye)
	for s in [-1., 1.]:
		_bar(0, s * .111, 0, .198, .004, .003, PAPER)
		for k in 3:
			_bar(s * .083, .059 - k * .022, 0, .036, .007, .003, LEAF)
	_drum(Vector3(0, .023, .001), .078, .004, WAX, Vector3.BACK, "matte")
	_drum(Vector3(0, .023, .004), .061, .004, LEAF, Vector3.BACK, "matte")
	_drum(Vector3(0, .023, .007), .054, .004, dye.darkened(.28), Vector3.BACK, "matte")
	_badge(i, dye.darkened(.28))
	_finish()
	_papers.append(card.get_child(0).material_override)
	_legends.append(_legend(h, card, TITLES[i], Vector3(0, -.081, .006), .221, .046))


func _spot(x, y, radius, colour):
	_drum(Vector3(x, y, .015), radius, .005, colour, Vector3.BACK, "matte")


func _badge(i, ink):
	match i:
		0:  # Rooftop crescent
			_spot(-.004, .024, .036, PAPER)
			_drum(Vector3(.01, .032, .019), .03, .002, ink, Vector3.BACK, "matte")
			_bar(.022, .031, .024, .017, .017, .002, LEAF, PI / 4.)
		1:  # Streetlight
			_bar(0, .009, .013, .008, .055, .003, PAPER)
			_bar(0, .046, .013, .029, .029, .003, LEAF, PI / 4.)
			_bar(0, -.014, .013, .033, .008, .003, PAPER)
			for s in [-1., 1.]:
				_bar(s * .032, .044, .013, .012, .004, .003, PAPER)
		2:  # Half Baked wheat
			_bar(0, .02, .012, .005, .073, .002, PAPER)
			for s in [-1., 1.]:
				for j in 3:
					_bar(s * .011, .007 + j * .02, .013, .011, .029, .003, LEAF, -.84 * s)
		3:  # Arcade marquee
			for s in [-1., 1.]:
				_bar(s * .025, .023, .013, .006, .045, .003, PAPER)
				_bar(s * .014, .05, .013, .037, .009, .003, PAPER, -.57 * s)
			_bar(0, .025, .012, .018, .018, .004, LEAF, PI / 4.)
		4:  # Cocktail glass
			_bar(0, .008, .013, .007, .035, .003, PAPER)
			_bar(0, -.012, .013, .043, .006, .003, PAPER)
			for s in [-1., 1.]:
				_bar(s * .017, .04, .013, .008, .049, .003, PAPER, -.81 * s)
			_spot(-.01, .055, .009, RUBY)
		5:  # Overlook ridges
			_spot(.013, .04, .018, LEAF)
			for s in [-1., 1.]:
				_bar(s * .019, .019, .019, .007, .061, .002, PAPER, .69 * s)
			_bar(0, -.007, .012, .058, .005, .003, PAPER)
		6:  # Headlamp and windscreen
			_bar(0, .029, .012, .052, .059, .004, PAPER)
			_bar(0, .041, .015, .041, .018, .003, ink)
			_spot(0, .012, .009, ROSE)
			for s in [-1., 1.]:
				_bar(s * .02, -.005, .012, .008, .029, .003, LEAF, .55 * s)


# Aim on the inclined sleeve faces and circular platter in physical space.
# Aimed positions do not shift underneath a player while hovering.
func target(index: int) -> Vector3:
	if index == 7:
		return _arm.to_global(HEAD + .025 * Vector3.BACK)
	if index == 8:
		return to_global(SPINDLE)
	return to_global(FILE + Vector3.RIGHT * (index - 3) * STEP)


# Sight extends to the opposite wall, but pulling a side still requires REACH.
func aim(camera: Camera3D, limit = REACH) -> int:
	if not is_visible_in_tree() or not camera or not _dial:
		return -1
	var view := camera.get_camera_transform()
	var eye := to_local(view.origin)
	var ray := global_basis.inverse() * -view.basis.z
	if eye.z < .45 or ray.z > -.15:
		return -1
	var tip := to_local(target(7)) - eye
	if tip.length() <= limit and tip.dot(ray) > 0. and tip.cross(ray).length() <= .08:
		return 7
	var top = Plane(Vector3.UP, SPINDLE.y).intersects_ray(eye, ray)
	if top != null and eye.distance_to(top) <= limit and SPINDLE.distance_to(top) < .155:
		return 7
	var plane := Basis(Vector3.RIGHT, TILT)
	var point = Plane(plane.z, FILE).intersects_ray(eye, ray)
	if point == null or eye.distance_to(point) > limit:
		return -1
	var at: Vector3 = plane.inverse() * (point - FILE)
	var index := 3 + roundi(at.x / STEP)
	return index if index >= 0 and index < 7 and absf(at.y) <= .125 else -1


func animate(clock: float, mask: int, active: int, hover: int, serial: int, muted: bool):
	for i in 7:
		var owned := bool(mask & (1 << i))
		var level := 1. if owned else .15
		_papers[i].albedo_color = Color(level, level, level)
		_papers[i].emission_energy_multiplier = 1.1 if hover == i or active == i else .45
		_legends[i].modulate = PAPER if owned else Color("bd956f")
		_cards[i].position = FILE + Vector3((i - 3) * STEP, 0., .026 if hover == i else 0.)
	_pointer.visible = hover >= 0 and hover < 7
	if _pointer.visible:
		_pointer.position = _cards[hover].position
	_ring.visible = hover == 7
	_side.visible = active >= 0
	var caption = "FOUR  B    •    78"
	if active >= 0:
		caption = "%s   •   %04d" % [TITLES[active], serial]
		if muted:
			caption += "   •   QUIET"
		_seal.material_override.albedo_color = Color(INKS[active]).lightened(.16)
		_side.position = SPINDLE
		# 78 rpm over a sixteen-second run-in and locked return groove.
		_side.rotation = Vector3(0, -TAU * fposmod(clock * 1.3, 1.), 0)
		_rotation = -.36 - .224 * fposmod(clock / 16., 1.)
	else:
		_rotation = .17
	_arm.rotation = Vector3(0. if active >= 0 else -.14, _rotation, 0.)
	if _dial.text != caption:
		_letter(_dial, caption, 1.08, .083)


func drag(index: int, progress: float):
	if index < 0 or progress <= 0.:
		return
	var t := smoothstep(0., 1., progress)
	var lift := smoothstep(0., .32, progress)
	_arm.rotation = Vector3(-.19 * lift, lerpf(_rotation, .17, t), 0.)
	if index == 7:
		return
	# Pull the shellac free vertically, tip it flat above the lip, then
	# centre it on the spindle. Nothing here sends a playback command.
	_side.visible = true
	_seal.material_override.albedo_color = Color(INKS[index]).lightened(.16)
	var origin := _cards[index].position + Vector3.BACK * .052
	var crest := Vector3(origin.x, 1.39, .56)
	var path := smoothstep(.43, .87, progress)
	var centre := SPINDLE + Vector3.UP * .212
	var pos := origin.lerp(crest, smoothstep(0., .57, progress))
	_side.position = pos.lerp(centre, path * path).lerp(SPINDLE, smoothstep(.87, 1., progress))
	_side.position.x = lerpf(origin.x, SPINDLE.x, smoothstep(.39, .72, progress))
	_side.rotation = Vector3((PI * .5 + TILT) * (1. - path), 0, 0)
	_pointer.position = _cards[index].position
