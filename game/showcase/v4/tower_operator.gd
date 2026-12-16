extends "res://showcase/ink_stage.gd"
## The Overlook's three relief announcers share a pair of dancing shoes.
## The tower supplies the shift and musical clock, including after a late join.

const MIC = 0
const VALVE = 1
const RADIO = 2
const NAMES = ["RibbonMic", "Valve", "HeadsetRadio"]
const CENTRES = [1.317, 1.221, 1.239]
const HIPS = [.52, .44, .385]
const DEPTHS = [.216, .261, .194]
var _body = Node3D.new()
var _shells = {}
var _duty = -1
var _hands = []
var _legs = []
var _feet = []
var _brows = []
var _eyes
var _mouth = Node3D.new()
var _needle = Node3D.new()
var _notes = []
var _calling = 0.
var _glee = 0.
var _miss = 0.
var _arrival = 0.


func build():
	if _body.get_parent():
		return
	add_child(_body)
	contact(self, Vector3.ZERO, .98, .64)
	for side in [-1, 1]:
		var shoe = Node3D.new()
		add_child(shoe)
		# Two-tone spats, raised heel, buttons and a rolled cuff.
		ball(shoe, .023 * side, .045, .042, .224, .085, .335, "Black")
		ball(shoe, .043 * side, .082, .094, .193, .109, .26)
		ball(shoe, 0, .108, -.017, .163, .134, .173, "Nickel")
		ball(shoe, 0, .166, -.015, .159, .054, .144)
		for i in 2:
			ball(shoe, .025 * side, .123 + i * .024, .068 - i * .02, .032, .026, .025, "Black")
		_batch(shoe)
		_feet.append(shoe)
		var leg = MeshInstance3D.new()
		add_child(leg)
		leg.mesh = conductor.sleeve
		leg.extra_cull_margin = .18
		_legs.append(leg)
		_hands.append(arm(_body, Vector3(.237 * side, -.163, .022), side, .415))
		_brows.append(ball(_body, 0, 0, 0, .135, .025, .037, "Black"))
		_notes.append(cast(self, "Quaver", Vector3.ZERO, .2))

	_eyes = face(_body, 0, .072, .23, 2.45)
	_body.add_child(_mouth)
	ball(_mouth, 0, 0, 0, .207, .113, .076, "Black")
	ball(_mouth, 0, -.031, .029, .098, .033, .023, "Nickel")
	ball(_mouth, 0, .028, .029, .149, .04, .022)
	_batch(_mouth)
	_body.add_child(_needle)
	box(_needle, 0, .043, 0, .011, .086, .011, "Pearl")
	ball(_needle, 0, 0, 0, .033, .033, .022)
	_needle.position = Vector3(0, -.295, .232)
	perform(0., MIC, 0., 0)


# Collapse the fixed trim into one draw per casting. Leave the face, gloves,
# tuning needle and other moving pivots on the existing ink rig.
func _batch(parent):
	var pieces = {}
	for pivot in parent.get_children():
		for draw in pivot.get_children():
			if not pieces.has(draw.mesh):
				pieces[draw.mesh] = []
			pieces[draw.mesh].append(pivot.transform * draw.transform)
		pivot.free()
	for mesh in pieces:
		var poses = pieces[mesh]
		if poses.size() == 1:
			var single = MeshInstance3D.new()
			single.mesh = mesh
			single.transform = poses[0]
			parent.add_child(single)
		else:
			var batch = MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = mesh
			batch.instance_count = poses.size()
			for i in poses.size():
				batch.set_instance_transform(i, poses[i])
			var group = MultiMeshInstance3D.new()
			group.multimesh = batch
			parent.add_child(group)


func _relieve(next):
	if _duty >= 0:
		_arrival = 1.
		_shells[_duty].hide()
	_duty = next
	if not _shells.has(next):
		var shell = Node3D.new()
		_body.add_child(shell)
		shell.name = NAMES[next]
		_shells[next] = shell
		match next:
			MIC:
				_ribbon(shell)
			VALVE:
				_tube(shell)
			RADIO:
				_receiver(shell)
		ball(shell, 0, -.017, DEPTHS[next] + .037, .072, .055, .09, "Black")
		ball(shell, -.011, -.006, DEPTHS[next] + .079, .024, .012, .008)
		_batch(shell)
		for draw in find_children("*", "GeometryInstance3D", true, false):
			draw.visibility_range_end = 31.
	_shells[next].show()
	_needle.visible = next == RADIO
	_eyes.position.z = DEPTHS[next]
	_mouth.position = Vector3(0, -.102, DEPTHS[next] + .009)


func _ribbon(shell):
	# Fluted capsule held in a U-shaped stand with two adjustment wheels.
	ball(shell, 0, 0, 0, .59, .94, .394, "Black")
	ball(shell, 0, 0, .033, .55, .895, .362)
	for s in [-1, 1]:
		for i in 5:
			var h = .222 + i * .045
			var fraction = sqrt(1. - pow(h / .45, 2.))
			ball(shell, 0, h * s, .028 + .174 * fraction, .434 * fraction, .034, .074, "Black")
		box(shell, 0, s * .298, .176, .034, .228, .037, "Nickel").rotation.x = -.45 * s
		box(shell, s * .33, -.158, 0, .047, .441, .09, "Nickel")
		bar(shell, Vector3(s * .33, -.37, 0), Vector3(s * .21, -.487, 0), .056)
		ball(shell, s * .328, .015, 0, .104, .13, .14, "Black")
		ball(shell, s * .345, .026, .043, .072, .087, .102)
		ball(shell, s * .091, -.467, .112, .19, .13, .095, "Black").rotation.z = s * .29
	box(shell, 0, -.495, 0, .469, .08, .11, "Nickel")
	ball(shell, 0, -.47, .137, .084, .084, .065)


func _tube(shell):
	# Porcelain pin base, mirror-silver bulb and the curled heater up top.
	ball(shell, 0, .037, 0, .669, .81, .51, "Nickel")
	ball(shell, 0, .023, .03, .611, .738, .462)
	ball(shell, 0, .372, 0, .398, .3, .366, "Black")
	ball(shell, 0, .535, 0, .086, .139, .084, "Nickel")
	ball(shell, 0, .59, 0, .052, .072, .051)
	for j in 6:
		bar(
			shell,
			Vector3((j - 3) * .042, .343 + (j % 2) * .091, .193),
			Vector3((j - 2) * .042, .343 + ((j + 1) % 2) * .091, .193),
			.021,
			"Pearl"
		)
	for s in [-1, 1]:
		ball(shell, s * .29, .137, .086, .031, .227, .069).rotation.z = s * .286
		ball(shell, s * .248, .266, .104, .033, .061, .041)
	for j in 4:
		ball(shell, 0, -.26 - j * .055, 0, .576 - j * .023, .126, .425, "Black")
		ball(shell, 0, -.273 - j * .055, 0, .588 - j * .023, .033, .442, "Nickel")
	for i in 3:
		box(shell, .077 * (i - 1), -.472, .034, .037, .139, .038, "Pearl")


func _receiver(shell):
	# The band of the headphones flexes visually against the straight case.
	box(shell, 0, -.04, 0, .674, .68, .307)
	box(shell, 0, -.054, .029, .63, .612, .277, "Nickel")
	box(shell, 0, .022, .065, .55, .436, .25, "Pearl")
	for i in 12:
		var a = PI * i / 12.
		var q = a + PI / 12.
		bar(
			shell,
			Vector3(cos(a) * .374, .07 + sin(a) * .453, 0),
			Vector3(cos(q) * .374, .07 + sin(q) * .453, 0),
			.044
		)
	for s in [-1, 1]:
		ball(shell, s * .343, .063, 0, .149, .327, .378, "Black")
		ball(shell, s * .404, .063, 0, .083, .251, .29)
		ball(shell, s * .437, .063, 0, .072, .149, .184, "Nickel")
		ball(shell, s * .225, -.273, .176, .11, .11, .09, "Black")
		ball(shell, s * .225, -.273, .209, .069, .069, .034)
		for j in 3:
			box(shell, .22 * s, .247 - j * .047, -.153, .173, .016, .024, "Nickel")
	ball(shell, 0, -.259, .184, .297, .14, .08, "Black")
	for j in 9:
		var a = (j - 4) * .269
		box(shell, .112 * sin(a), -.291 + .086 * cos(a), .214, .009, .023, .015).rotation.z = -a


func perform(delta: float, shift: int, beat: float, mood: int):
	var next = posmod(shift, 3)
	if _duty != next:
		_relieve(next)
	age += delta
	var camera = get_viewport().get_camera_3d()
	eye = to_local(camera.global_position) if camera else Vector3(1., 1.63, 3.)
	var gain = 1. - exp(-17. * delta)
	_calling = lerpf(_calling, float(mood == 1), gain)
	_glee = lerpf(_glee, float(mood == 2), gain)
	_miss = lerpf(_miss, float(mood == 3), gain)
	var stride = sin(PI * beat)
	var beat_hit = pow(maxf(0., cos(TAU * beat)), 3.)
	var swing = sin(PI * (beat - .185))
	var tap_age = (Time.get_ticks_msec() - int(_eyes.get_meta("visit_tap", -5000))) * .001
	var surprise = 1. - smoothstep(.08, .52, tap_age)
	var nod = beat_hit * (.02 + .035 * _calling + .035 * _glee + .018 * int(next == VALVE))
	_arrival = maxf(0., _arrival - delta * 3.25)
	var flourish = _arrival * cos(_arrival * 1.21 * PI)
	var bounce = .128 * flourish + absf(stride) * .074 * _glee - .105 * _miss + .045 * surprise
	_body.position = Vector3(.019 * swing, CENTRES[next] - nod + bounce, 0.)
	var turn = clampf(atan2(eye.x, maxf(.1, eye.z)), -.27, .35)
	_body.rotation = Vector3(
		.025 + nod * .54 + .205 * _miss - .09 * surprise,
		lerpf(.215, turn, .48) + .059 * cos(PI * .5 * beat),
		.046 * swing + .148 * _miss + .057 * stride * _glee
	)
	var height = 1. + .105 * flourish - .7 * nod - .063 * _miss + .035 * surprise
	_body.scale = Vector3(1. / sqrt(height), height, 1.)
	_expression(beat, surprise, swing)
	for i in 2:
		_step(i, stride)
		_gesture(i, beat, stride, surprise, gain)
	# The existing stage solves the hoses from the finished wrists. Its face
	# cue supplies the standard glove-tap reaction and watches nearby visitors.
	snap = beat_hit * (_calling + _glee)
	for cue in cues:
		cue.call()


func _expression(beat, surprise, swing):
	var vowel = .5 + .5 * sin(beat * TAU + .4)
	_mouth.scale = Vector3(
		1. - .31 * _miss - .47 * surprise + .139 * _glee,
		.39 + vowel * .128 + (_calling + _glee) * (.35 + .49 * vowel) + .51 * surprise,
		1.
	)
	_mouth.rotation.z = .25 * _miss
	_needle.rotation.z = swing * (.24 + .74 * _calling + .57 * _glee) + 1.05 * _miss
	for i in 2:
		var side = 2 * i - 1
		var arch = maxf(0., side * swing)
		_brows[i].position = Vector3(
			.084 * side,
			.185 + .038 * surprise + .02 * _glee + .021 * arch,
			DEPTHS[_duty] - (.002 if _duty == RADIO else .018)
		)
		_brows[i].rotation.z = side * (.12 + .18 * _calling * arch - .67 * _miss)
		var note = _notes[i]
		note.visible = _glee > .02
		if note.visible:
			var u = fposmod(beat * .66 + .5 * i, 1.)
			note.position = Vector3(side * (.338 + .055 * u), 1.36 + .482 * u, .154)
			note.rotation.z = -.361 * side + .257 * swing
			note.scale = Vector3.ONE * maxf(.002, .231 * _glee * sin(PI * u))


func _step(i, stride):
	var side = 2 * i - 1
	var toe = maxf(0., side * stride) * (.034 + .043 * _calling + .132 * _glee)
	var shoe = _feet[i]
	shoe.position = Vector3(side * (.138 + toe * .3), toe * .69, .012 + toe)
	shoe.rotation = Vector3(-1.22 * toe, side * .243, side * toe * 1.08)
	var from = shoe.transform * Vector3(0, .164, -.017)
	var to = _body.transform * Vector3(.129 * side, -HIPS[_duty] + .039, 0.)
	var span = to - from
	var frame = Basis(Quaternion(Vector3.UP, span.normalized()))
	var width = .069 + .066 * toe
	var bow = frame.transposed() * Vector3(side * (.044 + .14 * toe), 0., .067 + .35 * toe)
	var leg = _legs[i]
	leg.transform = Transform3D(
		frame * Basis.from_scale(Vector3(width, span.length(), width)), (from + to) * .5
	)
	leg.set_instance_shader_parameter("arc", Vector2(bow.x, bow.z) / width)


func _gesture(i, beat, stride, surprise, gain):
	var side = 2 * i - 1
	var hand = _hands[i]
	var measure = maxf(0., stride * side)
	var angle = -.75
	var target = Vector3(.357, -.287 + .042 * stride * side, .16)
	# The ribbon microphone counts in. The valve conducts double time.
	# The radio cups its left earpiece and points the other glove at the desk.
	match _duty:
		MIC:
			if i == 1:
				target = Vector3(.327, -.093 + .106 * stride, .277)
				angle = .54 + .72 * stride
		VALVE:
			target = Vector3(.308, -.229 + .085 * cos(TAU * beat), .264)
			angle = -.76 + .43 * sin(TAU * beat)
			measure = .5 + .5 * cos(TAU * beat * side - 1.28)
		RADIO:
			if i == 0:
				target = Vector3(.37, .024, .233)
				angle = 1.47
			else:
				target.y += .04
				angle = -.21
	if _duty != RADIO or i == 1:
		target = target.lerp(Vector3(.306, -.072 + .291 * measure, .308), _calling)
		angle = lerpf(angle, .437 + 1.14 * measure, _calling)
	var reach = maxf(_glee, surprise)
	target = target.lerp(Vector3(.345, .163 + .122 * measure, .234), reach)
	angle = lerpf(angle, 1.44 + .35 * stride, reach)
	if i == 0:
		target = target.lerp(Vector3(.259, .183, .257), _miss)
		angle = lerpf(angle, 2.12, _miss)
	else:
		target = target.lerp(Vector3(.328, -.421, .081), _miss)
		angle = lerpf(angle, -1.24, _miss)
	target.x *= side
	hand.position = hand.position.lerp(target, gain) if gain > 0. else target
	hand.rotation.z = side * angle
