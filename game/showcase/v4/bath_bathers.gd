extends "res://showcase/ink_stage.gd"
## A bathing-cap duck at the cold tap and a cake of soap at the hot tap.
## Metres from the surface, with the ledge and fountain controls towards +Z.
## The bath clock supplies the finale, so late arrivals see the same figure.

const SUDS = 12
var _duck = Node3D.new()
var _soap = Node3D.new()
var _head = Node3D.new()
var _bill = Node3D.new()
var _mouth = Node3D.new()
var _wings = []
var _gloves = []
var _eyes = []
var _wakes = []
var _rings
var _lights
var _look = [0., 0.]
var _cold = 0.
var _hot = 0.


func build():
	if _duck.get_parent() or not conductor:
		return
	_duck.name = "BathingCap"
	_soap.name = "CakeOfSoap"
	for swimmer in [_duck, _soap]:
		add_child(swimmer)
		_wakes.append(cast(self, "Hoop", Vector3.ZERO))
	_make_duck()
	_make_soap()
	_rings = _spray("Hoop")
	_lights = _spray("BallPearl")
	for draw in find_children("*", "GeometryInstance3D", true, false):
		draw.visibility_range_end = 25.
	advance(0., 0, 0., 0., 0.)


# Collapse the rigid ink strokes before adding the moving pivots.
func _bake(parent):
	var pieces = {}
	for pivot in parent.get_children():
		for draw in pivot.get_children():
			if not pieces.has(draw.mesh):
				pieces[draw.mesh] = []
			pieces[draw.mesh].append(pivot.transform * draw.transform)
		pivot.free()
	for mesh in pieces:
		var poses = pieces[mesh]
		var batch = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = poses.size()
		for i in poses.size():
			batch.set_instance_transform(i, poses[i])
		var line = MultiMeshInstance3D.new()
		line.multimesh = batch
		parent.add_child(line)


func _make_duck():
	# Buoyant hull, little upturned tail, dark neck ribbon and a bow.
	ball(_duck, 0., .106, -.016, .638, .444, .751)
	for i in 3:
		ball(_duck, .082 * (i - 1), .251, -.346, .131, .322, .122).rotation.x = -.57
	ball(_duck, 0., .279, .053, .43, .098, .429, "Black")
	for side in [-1, 1]:
		ball(_duck, side * .082, .262, .253, .172, .096, .08, "Black").rotation.z = .41 * side
	ball(_duck, 0., .255, .291, .09, .078, .061, "Nickel")
	_bake(_duck)
	for side in [-1, 1]:
		var wing = Node3D.new()
		_duck.add_child(wing)
		wing.position = Vector3(.252 * side, .204, .061)
		ball(wing, .075 * side, 0., -.074, .212, .218, .386, "Nickel")
		for j in 3:
			var y = .052 * (j - 1)
			ball(wing, .132 * side, y, -.149, .122, .093, .302 - .048 * j).rotation.x = y * 3.
		_bake(wing)
		_wings.append(wing)
	_duck.add_child(_head)
	ball(_head, 0., 0., 0., .535, .496, .495)
	for side in [-1, 1]:
		ball(_head, side * .159, -.032, .187, .147, .123, .106)
		ball(_head, side * .085, .12, .206, .109, .024, .027, "Black").rotation.z = .19 * side
	# Concentric stripes follow the crown all the way round to the nape.
	ball(_head, 0., .135, -.025, .563, .339, .539, "Black")
	ball(_head, 0., .135, -.013, .588, .066, .56)
	ball(_head, 0., .204, -.02, .531, .057, .501)
	ball(_head, 0., .258, -.021, .397, .042, .379)
	for i in 7:
		var a = TAU * i / 7.
		ball(_head, .045 * cos(a), .333 + .038 * sin(a), -.032, .098, .091, .116)
	# The two halves of the bill meet at a hinge, leaving a black smile.
	ball(_head, 0., -.061, .289, .345, .099, .276, "Nickel")
	ball(_head, 0., -.086, .291, .349, .063, .274, "Black")
	for side in [-1, 1]:
		ball(_head, .048 * side, -.02, .321, .027, .014, .043, "Black")
	_bake(_head)
	_eyes.append(face(_head, 0., .046, .227, 2.32))
	_head.add_child(_bill)
	_bill.position = Vector3(0., -.087, .208)
	ball(_bill, 0., -.022, .079, .309, .088, .23, "Nickel")
	ball(_bill, 0., .001, .078, .269, .057, .205, "Black")
	ball(_bill, 0., .019, .109, .157, .043, .115)
	_bake(_bill)


func _make_soap():
	# Stepped moulded rim, recessed panel and a crown of froth.
	box(_soap, 0., 0., 0., .708, .598, .308, "Nickel")
	for side in [-1, 1]:
		box(_soap, 0., 0., side * .036, .679, .566, .298, "Pearl")
		box(_soap, 0., 0., side * .18, .584, .459, .026)
		box(_soap, 0., 0., side * .192, .565, .44, .023, "Pearl")
		ball(_soap, side * .228, -.031, .205, .058, .024, .019, "Nickel")
		ball(_soap, side * .081, .162, .205, .131, .029, .027, "Black").rotation.z = -.24 * side
		for i in 3:
			var x = side * (.156 + .086 * i)
			var y = .272 + .041 * (i % 2)
			ball(_soap, x, y, -.049, .149, .128, .186)
	for i in 6:
		var x = (i - 2.5) * .091
		var radius = .053 + .055 * float(i % 2)
		var y = .32 + .086 * sin(i * .86)
		ball(_soap, x, y, .041, radius * 2., radius * 2., radius * 2., "Nickel")
		ball(_soap, x - radius * .25, y + radius * .34, .041 + radius * .86, .041, .038, .029)
	ball(_soap, 0., -.013, .227, .107, .074, .103, "Black")
	ball(_soap, -.018, -.003, .274, .031, .013, .014)
	_bake(_soap)
	_eyes.append(face(_soap, 0., .072, .219, 2.59))
	_soap.add_child(_mouth)
	_mouth.position = Vector3(0., -.116, .211)
	ball(_mouth, 0., 0., 0., .236, .146, .061, "Black")
	ball(_mouth, 0., .038, .023, .174, .041, .014)
	ball(_mouth, 0., -.042, .019, .107, .042, .018, "Nickel")
	_bake(_mouth)
	for side in [-1, 1]:
		_gloves.append(arm(_soap, Vector3(side * .344, -.032, 0.), side, .415))


func _spray(kind):
	var bubbles = MultiMesh.new()
	bubbles.transform_format = MultiMesh.TRANSFORM_3D
	bubbles.mesh = conductor.parts[kind][0]
	bubbles.instance_count = SUDS
	var cloud = MultiMeshInstance3D.new()
	cloud.multimesh = bubbles
	add_child(cloud)
	return bubbles


func advance(delta, shift, blue, red, party):
	if not _rings:
		return
	age += delta
	_cold = maxf(clampf(blue, 0., 1.), _cold - delta * 2.8)
	_hot = maxf(clampf(red, 0., 1.), _hot - delta * 2.8)
	var camera = get_viewport().get_camera_3d()
	eye = to_local(camera.global_position) if camera else Vector3(0., 1., 3.)
	var elapsed = 4. * (1. - clampf(party, 0., 1.))
	var dance = smoothstep(0., .22, elapsed) * (1. - smoothstep(3.43, 4., elapsed))
	var sweep = smoothstep(.075, 2., elapsed) * TAU
	var twirl = smoothstep(2.19, 3.37, elapsed)
	var leap = sin(twirl * PI)
	var tempo = [3.1, 3.76, 2.14][posmod(shift, 3)]
	# Blend the two motions rather than their phase. Idle time can be hours long.
	var sway = lerpf(sin(age * tempo), sin(elapsed * TAU), dance)
	var flutter = lerpf(cos(age * tempo * 2.), cos(elapsed * TAU * 2.), dance)
	var gain = 1. - exp(-8. * delta)
	snap = maxf(maxf(_cold, _hot), dance)
	for i in 2:
		var swimmer = _duck if i == 0 else _soap
		var side = i * 2 - 1
		var tap = .001 * (Time.get_ticks_msec() - int(_eyes[i].get_meta("visit_tap", -5000)))
		var surprise = 1. - smoothstep(.04, .55, tap)
		var hit = maxf(_cold if i == 0 else _hot, surprise)
		var other = _hot if i == 0 else _cold
		var position_x = side * (1.42 - .39 * dance + .073 * sway) * cos(sweep)
		var position_z = -.266 - side * .612 * sin(sweep) + .072 * (1. - dance) * flutter
		var base = .0 if i == 0 else .314
		var bob = .027 * side * sway + .019 * flutter + .062 * hit + .048 * dance * absf(sway)
		swimmer.position = Vector3(position_x, base + bob + .178 * leap, position_z)
		var glance = atan2(eye.x - position_x, maxf(.12, eye.z - position_z))
		var look = clampf(glance, -.71, .71) * .83 - side * .185
		look = lerpf(look, -.73 * side, .84 * other * (1. - hit))
		_look[i] = lerpf(_look[i], look, gain if delta > 0. else 1.)
		var yaw = lerpf(_look[i], -.25 * side * cos(sweep), dance)
		var lean = side * (.074 * sway + .147 * hit + .181 * leap)
		swimmer.rotation = Vector3(.044 * flutter - .087 * hit, yaw + TAU * twirl * side, lean)
		var height = 1. + .046 * flutter + .122 * hit + .07 * leap
		swimmer.scale = Vector3(1. / sqrt(height), height, 1.)
		var wake = _wakes[i]
		wake.position = Vector3(position_x, .013, position_z)
		wake.rotation.x = -PI * .5
		var size = 1. + .044 * sway + .12 * hit + .27 * leap
		wake.scale = Vector3(.872 * size, .701 * size, .069)
		if i == 0:
			_quack(sway, flutter, hit, dance)
		else:
			_lather(sway, flutter, hit, dance, shift)
	for cue in cues:
		cue.call()
	_bubbles(camera, dance)


func _quack(sway, flutter, hit, dance):
	_head.position = Vector3(.019 * sway, .473 + .026 * flutter, .088)
	_head.rotation = Vector3(-.19 * hit, .105 * sway, -.105 * flutter)
	_bill.rotation.x = .027 + (.085 + .31 * hit + .194 * dance) * (.5 + .5 * flutter)
	for j in 2:
		var side = 2 * j - 1
		var beat = .5 + .5 * flutter * side
		var wing = _wings[j]
		wing.rotation.y = -side * (.328 + .16 * sway + .53 * hit)
		wing.rotation.z = side * (-.34 + .155 * sway + beat * (.34 + hit + .97 * dance))


func _lather(sway, flutter, hit, dance, shift):
	_mouth.scale = Vector3(1. - .56 * hit, .51 + .139 * sway + .49 * hit + .364 * dance, 1.)
	for j in 2:
		var side = 2 * j - 1
		var wave = .5 + .5 * sway * side
		var reach = maxf(dance, hit)
		if j == posmod(shift, 3):
			reach = maxf(.67 * wave, reach)
		var hand = _gloves[j]
		var y = lerpf(-.163 + .051 * flutter, .234 + .148 * wave, reach)
		hand.position = Vector3(side * (.541 - .069 * reach), y, .123 + .063 * flutter)
		hand.rotation.z = side * lerpf(-.72, 1.29 + .53 * sway, reach)


# Two batches for the entire spray. Each bubble has an inked rim and a
# glint offset towards the skylight. They pop in staggered pairs.
func _bubbles(camera, dance):
	var axes = global_basis.inverse() * camera.global_basis if camera else Basis.IDENTITY
	for j in SUDS:
		var cold = j % 2 == 0
		var energy = maxf(_cold if cold else _hot, dance)
		var swimmer = _duck if cold else _soap
		var period = 1.48 + .091 * (j % 3)
		var life = fposmod(age / period + j * .287, 1.)
		var pop = smoothstep(0., .2, life) * (1. - smoothstep(.84, .93, life))
		var size = (.084 + .039 * (j % 3)) * pop * (.34 + .77 * energy)
		var side = -1. if j % 4 < 2 else 1.
		var x = side * (.361 + .19 * life) + sin(j + life * 5.) * .106
		var y = .12 + life * (.94 + .553 * energy)
		var at = Vector3(swimmer.position.x + x, y, swimmer.position.z - .11)
		var frame = axes.scaled(Vector3.ONE * maxf(.0001, size))
		_rings.set_instance_transform(j, Transform3D(frame, at))
		_lights.set_instance_transform(
			j, Transform3D(frame.scaled(Vector3.ONE * .18), at + frame * Vector3(-.22, .21, .0))
		)
