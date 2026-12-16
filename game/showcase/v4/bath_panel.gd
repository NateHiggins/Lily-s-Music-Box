extends "res://showcase/v4/tower_panel.gd"
## Relative to the centre of the pool lip. Rotating porcelain crank handles
## carry the hand marker. The dial has an arrow and a fixed numbered scale.
const COLD = Color("70edff")
const HOT = Color("ff8061")
const INK = Color("091634")
const NAMES = ["COLD", "HOT"]
const ANGLE = .34
var rims = []
var needle = Node3D.new()
var flags = []
var numbers = []
var goals = []
var words
var turn = 0.
var focus = -1
var travelled = [0., 0.]
var start = [0., 0.]
var progress = [1., 1.]
var shown_ticket = 0
var shown_role = 0


func build():
	part(self, Vector3(0, .648, -.114), Vector3(2.84, .79, .117), GOLD)
	part(self, Vector3(0, .648, -.047), Vector3(2.78, .732, .036), INK)
	for i in 2:
		wheel(i)
	var gauge = Vector3(0, .878, 0)
	part(self, gauge, Vector3(.986, .986, .145), GOLD, true)
	part(self, gauge + Vector3.BACK * .078, Vector3(.933, .933, .03), INK, true)
	add_child(needle)
	needle.position = gauge + Vector3.BACK * .121
	part(needle, Vector3(0, .136, 0), Vector3(.026, .289, .022), GOLD)
	part(needle, Vector3(0, .277, 0), Vector3(.047, .047, .026), GOLD, true)
	part(needle, Vector3.ZERO, Vector3(.105, .105, .043), GOLD, true)
	for i in 9:
		var angle = (i - 4) * ANGLE
		var tip = Vector3(sin(angle), cos(angle), 0)
		var n = sign_at(self, str(i), gauge + tip * .39 + Vector3.BACK * .124, .105)
		n.modulate = Color("fdf4cc")
		numbers.append(n)
		flags.append(
			part(
				self, gauge + tip * .39 + Vector3.BACK * .101, Vector3(.124, .124, .022), INK, true
			)
		)
	for i in 3:
		var p = Vector3((i - 1) * .166, .75, .115)
		part(self, p, Vector3(.145, .148, .031), GOLD)
		part(self, p + Vector3.BACK * .016, Vector3(.128, .131, .025), INK)
		goals.append(sign_at(self, "", p + Vector3.BACK * .039, .112))
	var bell = Node3D.new()
	add_child(bell)
	bell.position = Vector3(0, .483, .161)
	part(bell, Vector3.ZERO, Vector3(.512, .163, .069), GOLD)
	part(bell, Vector3(0, 0, .032), Vector3(.484, .141, .045), DARK)
	words = sign_at(bell, "TIP", Vector3.BACK * .063, .10)
	keys.append(words)


func wheel(side):
	var colour = HOT if side else COLD
	var x = (side * 2 - 1) * .914
	var ring = Node3D.new()
	add_child(ring)
	ring.position = Vector3(x, .712, .084)
	rims.append(ring)
	part(self, ring.position - Vector3.BACK * .072, Vector3(.544, .544, .12), GOLD, true)
	part(self, ring.position - Vector3.BACK * .004, Vector3(.52, .52, .04), INK, true)
	var rim = MeshInstance3D.new()
	ring.add_child(rim)
	var tube = TorusMesh.new()
	tube.inner_radius = .185
	tube.outer_radius = .241
	tube.rings = 32
	tube.ring_segments = 8
	rim.mesh = tube
	rim.rotation.x = PI / 2
	rim.position.z = .05
	rim.material_override = enamel(colour, true)
	for j in 3:
		var spoke = part(ring, Vector3(0, 0, .043), Vector3(.036, .417, .031), GOLD)
		spoke.rotation.z = j * PI / 3
	part(ring, Vector3(0, 0, .058), Vector3(.14, .14, .075), GOLD, true)
	part(ring, Vector3(0, 0, .101), Vector3(.097, .097, .024), colour, true)
	part(ring, Vector3(0, .21, .114), Vector3(.064, .064, .132), GOLD, true)
	var handle = part(ring, Vector3(0, .21, .18), Vector3(.11, .11, .09), Color("fffbdb"), true)
	keys.append(handle)
	var label = sign_at(
		self, NAMES[side] + (" +3" if side else " -2"), Vector3(x, .362, .014), .106
	)
	label.modulate = colour
	labels.append(label)


func aim(eye):
	var at = to_local(eye.global_position)
	var ray = global_basis.inverse() * (-eye.global_basis.z)
	if at.z < .41 or at.z > 2.65 or absf(at.x) > 2.18 or ray.z >= -.21:
		return -1
	# The bell is the only way to opt in. The surrounding dial is inert.
	var bell = to_local(words.global_position)
	var across = at + ray * ((bell.z - at.z) / ray.z)
	if absf(across.x) < .274 and absf(across.y - bell.y) < .098:
		return 2
	var hit = at + ray * ((.15 - at.z) / ray.z)
	if absf(hit.x) > 1.38 or hit.y < .225 or hit.y > 1.37:
		return -1
	if absf(hit.x) <= .49:
		return -1
	return 1 if hit.x > 0 else 0


func engage(side):
	if side < 2:
		start[side] = rims[side].rotation.z
		travelled[side] = start[side] + (-1. if side else 1.) * PI * .62
		progress[side] = 0.


func display_board(delta, board, club, highlight, pressed, age):
	focus = highlight
	shown_ticket = board.nonce
	shown_role = board.role
	var hot = board.role != 0
	words.text = ("STOP" if hot else "PAIR") if club else "TIP"
	words.get_parent().position.z = (
		.161 - (.03 * sin(PI * age / .4) if pressed == 2 and age < .4 else 0.)
	)
	words.modulate = Color.WHITE if focus == 2 else SEA if hot else GOLD
	turn = 0.
	for j in 2:
		progress[j] = minf(1., progress[j] + delta / .41)
		var spin = smoothstep(.39, .84, progress[j])
		rims[j].rotation.z = lerpf(start[j], travelled[j], spin)
		if pressed == j and age < .4:
			turn = (1. if j else -1.) * .48 * spin
		labels[j].modulate = Color.WHITE if focus == j else HOT if j else COLD
		labels[j].scale = Vector3.ONE * (1.13 if focus == j else 1.)
	needle.rotation.z = lerpf(needle.rotation.z, (4 - board.level) * ANGLE, 1. - exp(-17. * delta))
	for i in 9:
		var lit = board.solved < 3 and i == board.target()
		flags[i].material_override = enamel(SEA, true) if lit else enamel(INK)
		numbers[i].modulate = INK if lit else GOLD
	for i in 3:
		goals[i].text = str(board.ORDERS[board.order][i]) if i >= board.solved else "*"
		goals[i].modulate = SEA if i <= board.solved else GOLD
