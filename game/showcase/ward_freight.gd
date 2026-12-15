extends RefCounted
## Night Freight. A dispatch semaphore clips to the front corners of the
## called bench. One tooth of the ratchet is a cutting, two a delivered case.
## All positions are room-local. No physics, prompts or independent game clock.
const INK = Color("171d27")
const ENAMEL = Color("10463f")
const BRASS = Color("cb8944")
const GOLD = Color("ffcf78")
const IVORY = Color("ffebbc")
const AMBER = Color("ffad37")
const JADE = Color("4ceaca")

var active := false
var target := -1
var mine := false
var _room
var _garden := false
var _stand: Node3D
var _lift: Node3D
var _seal: Node3D
var _wings := []
var _tabs := []
var _buds := []
var _lamp: StandardMaterial3D
var _metal: StandardMaterial3D
var _block: BoxMesh
var _coin: CylinderMesh
var _cuts := {}
var _step := -1
var _paired := false
var _time := 0.
var _stroke := 0.
var _hinge := 0.
var _from := 0.


func mount(room):
	_room = room
	_garden = true if room.garden else false


func update(jam, delta):
	if (
		not jam
		or jam.kind != jam.DISPATCH
		or jam.working_porter() == _garden
		or not is_instance_valid(_room)
		or jam.gift_item < 0
		or jam.gift_item > 5
		or jam.decor < 0
		or jam.decor > 2
	):
		if active:
			if is_instance_valid(_stand):
				_stand.hide()
			active = false
			mine = false
			target = -1
			_step = -1
		return
	var porter = jam.gift_item % 2 == 1
	var ready = jam.shared
	var turn = ready and jam.freight_turn()
	if not active:
		if not _stand:
			_build()
		_stand.show()
		_time = 0.
	if (
		not active
		or target != jam.decor
		or _step != jam.gift_item
		or ready != _paired
		or mine != turn
	):
		target = jam.decor
		mine = turn
		_paired = ready
		var p = _room.marks[target]
		_stand.position = Vector3(p.x, 0., p.z)
		_stand.rotation.y = -signf(p.x) * PI * .5
		_step = jam.gift_item
		_stroke = 0.
		# Ratchet forwards on both handoffs. A late arrival sees the
		# actual state straight away, with no fictitious earlier deliveries.
		if not active:
			_hinge = _step * PI
			for i in 3:
				_tabs[i].rotation.x = PI if _step >= 2 * i + 2 else 0.
		_from = _hinge
		active = true
		_lamp.albedo_color = JADE if porter else AMBER
		_lamp.emission = _lamp.albedo_color
		for i in 3:
			_buds[i].visible = _step == 2 * i + 1
	if mine or _stroke < 1.:
		_animate(delta)


func _animate(delta):
	_time += delta
	_stroke = minf(1., _stroke + delta * 1.92)
	# First the dial tumbles, then the wings catch on the last detent.
	var kick = sin(_stroke * PI)
	var snap = smoothstep(.04, .71, _stroke) + .052 * sin(PI * smoothstep(.63, 1., _stroke))
	_hinge = lerpf(_from, PI * _step, snap)
	_seal.rotation.y = _hinge
	for i in 3:
		var stop = PI if _step >= 2 * i + 2 else 0.
		_tabs[i].rotation.x = move_toward(_tabs[i].rotation.x, stop, delta * 11.)
	var breath = pow(.5 + .5 * cos(4.8 * _time), 3.) if mine else 0.
	var spread = smoothstep(.17, .82, _stroke) if mine else (.36 if _paired else 0.)
	_lift.position.y = .452 + .086 * spread + .056 * kick + .017 * breath
	var pitch = 1.04 - .94 * spread - .24 * kick - .068 * breath
	_wings[0].rotation.z = -pitch
	_wings[1].rotation.z = pitch
	_lamp.emission_energy_multiplier = (
		(1.34 + breath * .77 + kick) if mine else (.51 if _paired else .09)
	)


func _node(parent, label, pos):
	var node := Node3D.new()
	node.name = label
	parent.add_child(node)
	node.position = pos
	return node


# Batch rigid pieces about their actual hinges, with separate enamel
# colours per casting. Only the signal glass changes material at runtime.
func _cut(x, y, z, w, h, d, colour, roll = 0., coin = false):
	var axes = Basis(Vector3.BACK, roll)
	var size = Vector3(w, h, d)
	if coin:
		axes = axes * Basis(Vector3.RIGHT, PI * .5)
		size = Vector3(w, d, h)
	_cuts.get_or_add(coin, []).append(
		[Transform3D(axes.scaled_local(size), Vector3(x, y, z)), colour]
	)


func _batch(parent, lit = false):
	for round_piece in _cuts:
		var pieces = _cuts[round_piece]
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		mesh.mesh = _coin if round_piece else _block
		mesh.instance_count = pieces.size()
		for i in pieces.size():
			mesh.set_instance_transform(i, pieces[i][0])
			mesh.set_instance_color(i, pieces[i][1])
		var draw := MultiMeshInstance3D.new()
		draw.multimesh = mesh
		draw.material_override = _lamp if lit else _metal
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(draw)
	_cuts.clear()


func _build():
	_stand = _node(_room, "NightFreight", Vector3.ZERO)
	_block = BoxMesh.new()
	_coin = CylinderMesh.new()
	_coin.height = 1.
	_coin.top_radius = .5
	_coin.bottom_radius = .5
	_coin.radial_segments = 24
	_coin.rings = 1
	_metal = StandardMaterial3D.new()
	_metal.vertex_color_use_as_albedo = true
	_metal.vertex_color_is_srgb = true
	_metal.metallic = .31
	_metal.roughness = .34
	_metal.emission_enabled = true
	_metal.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_metal.emission = Color.WHITE
	_metal.emission_energy_multiplier = .38
	_lamp = StandardMaterial3D.new()
	_lamp.emission_enabled = true
	_lamp.roughness = .23
	# Keep the central flower, trunk, price plate and signal bead visible.
	# Plant pots need a higher arch than the parcel-office handles.
	var height = 2.40 if _garden else 2.15
	var board = _node(_stand, "DispatchRegister", Vector3(0, height, .318))
	for s in [-1, 1]:
		var x = s * .746
		_cut(x, (1.03 + height) * .5, .317, .046, height - 1.03, .056, ENAMEL)
		_cut(x, (1.03 + height) * .5, .348, .016, height - 1.03, .01, GOLD)
		_cut(x, 1.073, .316, .137, .083, .132, BRASS)
		_cut(x, 1.152, .316, .092, .08, .095, INK)
		_cut(x, 1.204, .316, .106, .036, .114, GOLD)
		_cut(x, height, .315, .082, .243, .091, BRASS)
		_cut(x, height + .152, .315, .079, .079, .079, GOLD, PI / 4.)
	_cut(0, .969, .473, 1.54, .07, .029, INK)
	_batch(_stand)
	for i in range(-4, 5):
		_cut(i * .163, .969, .491, .139, .026, .014, Color.WHITE)
	_batch(_stand, true)
	_register(board)
	_lift = _node(board, "SignalCarriage", Vector3.ZERO)
	_cut(0, -.26, -.043, .127, .444, .045, BRASS)
	_cut(0, -.26, -.017, .069, .444, .02, INK)
	# The spindle turns in front of both vane hinges. A fixed rear
	# crosshead carries their pins, exposed when seen from the side.
	_cut(0, 0, -.04, .417, .066, .046, BRASS)
	for s in [-1, 1]:
		_cut(s * .174, 0, .008, .062, .062, .137, GOLD, 0., true)
	_cut(0, -.276, .134, .079, .048, .368, BRASS)
	_cut(0, -.242, .294, .037, .061, .038, INK)
	_batch(_lift)
	for s in [-1, 1]:
		_wing(s)
	_medallion()


func _register(board):
	_cut(0, 0, 0, 1.34, .277, .113, BRASS)
	_cut(0, 0, .047, 1.294, .24, .057, ENAMEL)
	_cut(0, 0, .074, .986, .216, .013, INK)
	for s in [-1, 1]:
		_cut(0, s * .133, .058, 1.342, .019, .029, GOLD)
		for j in 3:
			_cut(s * (.598 + j * .053), .058 - j * .058, .037, .303 - j * .093, .036, .068, BRASS)
		_cut(s * .574, 0, .085, .089, .089, .026, GOLD, PI / 4.)
		_cut(s * .574, 0, .104, .054, .054, .014, INK, PI / 4.)
	for s in [-1, 1]:
		_cut(s * .489, 0, .137, .029, .053, .156, GOLD)
	_cut(0, 0, .192, 1.01, .023, .023, BRASS)
	_batch(board)
	# A brass eye receives the cutting, then physically turns over to
	# reveal a jade tile with an ivory check after the matching delivery.
	for i in 3:
		var tab = _node(board, "Receipt%d" % (i + 1), Vector3((i - 1) * .32, 0, .192))
		_tabs.append(tab)
		_cut(0, 0, 0, .278, .188, .029, INK)
		_cut(0, 0, .019, .108, .108, .012, BRASS, PI / 4.)
		_cut(0, 0, .028, .078, .078, .01, ENAMEL, PI / 4.)
		_cut(0, 0, -.019, .261, .173, .014, ENAMEL)
		_cut(-.043, .014, -.034, .074, .028, .016, IVORY, .78)
		_cut(.021, -.006, -.034, .145, .028, .016, JADE, -.78)
		_batch(tab)
		var bud = _node(tab, "Accepted", Vector3.ZERO)
		_buds.append(bud)
		_cut(0, 0, .039, .073, .073, .014, AMBER, PI / 4.)
		_batch(bud)


func _wing(side):
	var wing = _node(_lift, "VaneLeft" if side < 0 else "VaneRight", Vector3(.174 * side, 0, .018))
	_wings.append(wing)
	for i in 4:
		var span = .499 - i * .078
		var y = .11 - .063 * i
		_cut(side * span * .5, y, 0, span, .062, .067, BRASS)
		_cut(side * (span * .5 + .008), y, .037, span - .032, .044, .017, ENAMEL)
		_cut(side * (span - .02), y, .046, .042, .054, .026, GOLD)
	_batch(wing)
	for i in 4:
		var span = .499 - i * .078
		_cut(side * span * .5, .11 - .063 * i, .05, span - .109, .019, .018, Color.WHITE)
	_batch(wing, true)


func _medallion():
	_seal = _node(_lift, "ExchangeSeal", Vector3(0, 0, .294))
	_cut(0, 0, 0, .477, .477, .084, BRASS, 0., true)
	for s in [-1, 1]:
		_cut(0, 0, .045 * s, .451, .451, .029, INK, 0., true)
		_cut(0, 0, .063 * s, .387, .387, .018, ENAMEL, 0., true)
	# A stamped daisy on one face, a miniature strapped trunk on the reverse.
	for i in 8:
		var theta = TAU * i / 8.
		_cut(-.103 * sin(theta), .103 * cos(theta), .086, .067, .125, .039, IVORY, theta, true)
	_cut(0, 0, .11, .111, .111, .046, AMBER, 0., true)
	_cut(0, -.016, -.091, .277, .177, .049, IVORY)
	_cut(0, .018, -.119, .279, .012, .015, INK)
	_cut(0, .113, -.087, .115, .024, .032, GOLD)
	for s in [-1, 1]:
		_cut(s * .05, .088, -.087, .021, .059, .026, GOLD)
		_cut(s * .082, -.016, -.127, .026, .181, .024, INK)
	_cut(0, .013, -.133, .037, .043, .023, BRASS)
	_batch(_seal)
	for s in [-1, 1]:
		_cut(0, 0, .06 * s, .427, .427, .014, Color.WHITE, 0., true)
	_batch(_seal, true)
