extends "res://showcase/v4/neighbour.gd"
## Only jam neighbours use this rig. Grips are expressed in the instrument's
## frame and resolved before the existing rubber sleeves reach the gloves.
var rig
var first_person = false
var voice = -1
var tools = []
var grips = []
var pulse_at = 0.
var playing = false
var mask = 0
var pending = {}
var badge_key = -1
var strings = []
var vibrating = -1


func fit(city, role, look = []):
	super(city, role, look)
	# Costume embellishments are rigid within their local pivot. Leave the
	# original moving eyes, tails, wings, mitts and sleeves on their own nodes.
	var stock = primitives()
	for base in [actor.head, actor.torso] + trim_pivots:
		for pivot in base.get_children():
			if not pivot.visible or pivot.get_child_count() != 1:
				continue
			var draw = pivot.get_child(0)
			if not draw is MeshInstance3D:
				continue
			if draw.mesh not in stock:
				continue
			add_piece(draw.mesh, pivot.transform * draw.transform)
			pivot.free()
		flush(base)


func primitives():
	var stock = []
	for form in ["Ball", "Case", "Stem"]:
		for tone in ["Pearl", "Black", "Gold"]:
			stock.append_array(conductor.parts.get(form + tone, []))
	return stock


func add_piece(mesh, pose):
	if not pending.has(mesh):
		pending[mesh] = []
	pending[mesh].append(pose)


func flush(parent):
	for mesh in pending:
		var parts = pending[mesh]
		if parts.size() == 1:
			var draw = MeshInstance3D.new()
			draw.mesh = mesh
			draw.transform = parts[0]
			parent.add_child(draw)
			continue
		var batch = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = parts.size()
		for i in parts.size():
			batch.set_instance_transform(i, parts[i])
		var group = MultiMeshInstance3D.new()
		group.multimesh = batch
		parent.add_child(group)
	pending.clear()


func oval(x, y, z, w, h, d, shade = "Gold", angle = 0.):
	var basis_local = Basis(Vector3.BACK, angle) * Basis.from_scale(Vector3(w, h, d))
	for mesh in conductor.parts["Ball" + shade]:
		add_piece(mesh, Transform3D(basis_local, Vector3(x, y, z)))


func rod(start, end, width, shade = "Black"):
	var axis = end - start
	var frame = Basis(Quaternion(Vector3.UP, axis.normalized()))
	for mesh in conductor.parts["Stem" + shade]:
		add_piece(
			mesh, Transform3D(frame * Basis.from_scale(Vector3(width, axis.length(), width)), start)
		)


func make_grips():
	for i in 2:
		var side = 2 * i - 1
		var glove = Node3D.new()
		actor.torso.add_child(glove)
		grips.append(glove)
		glove.hide()
		# Cuff outboard, palm behind the shaft, three padded fingers wrapping in.
		oval(.062 * side, 0, -.012, .038, .108, .09, "Pearl", side * .12)
		oval(.034 * side, 0, -.012, .088, .112, .081, "Pearl")
		for j in 3:
			oval(
				.006 * side,
				(j - 1) * .031,
				.032,
				.079 - .006 * abs(j - 1),
				.037,
				.044,
				"Pearl",
				side * (j - 1) * .08
			)
		oval(-.029 * side, .032, .007, .04, .065, .047, "Pearl", side * .52)
		for j in 3:
			oval(.042 * side, (j - 1) * .018, .029, .02, .005, .007, "Black", side * (j - 1) * .1)
		flush(glove)


func pose_grips():
	if grips.is_empty():
		return
	for i in 2:
		var hand = actor.hands[i]
		var gripping = playing and (voice != 0 or i == 1)
		if grips[i].visible != gripping:
			grips[i].visible = gripping
			for draw in hand.get_children():
				if draw is MeshInstance3D:
					draw.visible = not gripping
			# The sleeve solver reads the wrist on the negative local X side.
			hand.rotation.y = PI if gripping else 0.
		hand.rotation.z = rig.rotation.z if gripping and voice != 3 else 0.
		if gripping:
			grips[i].position = hand.position
			grips[i].rotation.z = rig.rotation.z if voice != 3 else (.42 if i == 0 else -.42)


func assemble(kind):
	if grips.is_empty():
		make_grips()
	if rig:
		rig.hide()
		rig.queue_free()
	tools.clear()
	strings.clear()
	vibrating = -1
	voice = kind
	rig = Node3D.new()
	rig.name = "Instrument"
	actor.torso.add_child(rig)
	match voice:
		0:
			# A flared brass handbell with a porcelain handle and a dark throat.
			rod(Vector3.ZERO, Vector3(0, .135, 0), .036, "Pearl")
			oval(0, .13, 0, .061, .045, .061, "Black")
			oval(0, -.044, 0, .16, .162, .16)
			oval(0, -.096, 0, .22, .066, .22)
			oval(0, -.11, 0, .207, .049, .207, "Black")
			oval(0, -.126, 0, .056, .058, .056, "Pearl")
		1:
			# Short-scale upright, brass purfling, f holes, bridge and four strings.
			for lobe in [[-.04, .32, .304], [.125, .265, .202]]:
				oval(0, lobe[0], 0, lobe[1], lobe[2], .128)
				oval(0, lobe[0], .013, lobe[1] - .017, lobe[2] - .017, .132, "Black")
			rod(Vector3(0, -.19, 0), Vector3(0, -.27, 0), .014)
			rod(Vector3(0, .082, .057), Vector3(0, .53, .057), .048)
			oval(0, .54, .055, .063, .107, .056)
			rod(Vector3(-.055, .017, .087), Vector3(.055, .017, .087), .014, "Gold")
			for side in [-1, 1]:
				oval(side * .085, .044, .072, .012, .075, .009, "Gold", -side * .24)
				for k in 2:
					oval(side * .036, .51 + k * .032, .055, .032, .019, .014, "Pearl")
			# Each bass string has two straight sections meeting at the pluck.
			for mesh in conductor.parts.StemPearl:
				var batch = MultiMesh.new()
				batch.transform_format = MultiMesh.TRANSFORM_3D
				batch.mesh = mesh
				batch.instance_count = 8
				var group = MultiMeshInstance3D.new()
				group.multimesh = batch
				rig.add_child(group)
				strings.append(batch)
			for j in 4:
				bend_string(j, 0.)
		2:
			# Extend the mouthpiece back past the lower edge of the glove viewport.
			if first_person:
				rod(Vector3(0, .154, 0), Vector3.ZERO, .035)
				oval(0, .003, 0, .049, .012, .049)
			rod(Vector3.ZERO, Vector3(0, -.381, 0), .046)
			for y in [-.061, -.195, -.318]:
				oval(0, y, 0, .054, .015, .054)
			for i in 8:
				oval(.021 * (1 if i % 2 else -1), -.085 - i * .031, .021, .024, .016, .014, "Pearl")
			oval(0, -.375, 0, .084, .125, .084, "Black")
			oval(0, -.419, 0, .12, .036, .12)
			oval(0, -.427, 0, .105, .03, .105, "Black")
		3:
			# Marching snare, tension rods and paired fan brushes.
			rod(Vector3(0, -.07, 0), Vector3(0, .07, 0), .32)
			for y in [-.069, .069]:
				oval(0, y, 0, .35, .03, .35)
			oval(0, .08, 0, .321, .017, .321, "Pearl")
			if not first_person:
				for side in [-1, 1]:
					rod(
						Vector3(.085 * side, .25, -.276),
						Vector3(.137 * side, .06, -.076),
						.023,
						"Gold"
					)
			for j in 12:
				var r = Vector3(.16, 0, 0).rotated(Vector3.UP, j * TAU / 12.)
				rod(r - Vector3.UP * .066, r + Vector3.UP * .066, .01, "Gold")
			for i in 2:
				var handle = Node3D.new()
				rig.add_child(handle)
				tools.append(handle)
	flush(rig)
	if voice != 3:
		return
	for handle in tools:
		rod(Vector3.ZERO, Vector3.UP * .13, .019)
		for i in 5:
			rod(Vector3.UP * .125, Vector3((i - 2) * .014, .209, 0), .005, "Black")
		flush(handle)


func bend_string(index: int, bend: float):
	var x := (index - 1.5) * .009
	var finger := Vector3(x + bend, .084, .091)
	string_section(2 * index, Vector3(x, -.11, .091), finger)
	string_section(2 * index + 1, finger, Vector3(x * .61, .53, .088))


func string_section(index: int, a: Vector3, b: Vector3):
	var axis := b - a
	var frame := Basis(Quaternion(Vector3.UP, axis.normalized()))
	var pose := Transform3D(frame * Basis.from_scale(Vector3(.0035, axis.length(), .0035)), a)
	for batch in strings:
		batch.set_instance_transform(index, pose)


func play(row, seconds):
	playing = row[5] != 0 and not row[7] and not row[3]
	if playing and voice != row[8]:
		assemble(row[8])
	if rig:
		rig.visible = playing
	mask = row[5]
	pulse_at = seconds / .25


func tick(delta: float):
	if playing:
		perform()
	pose_grips()
	super(delta)


func perform():
	var step = floori(pulse_at)
	var phase = pulse_at - step
	var strike = float(bool(mask & (1 << (step % 8)))) * exp(-phase * 4.)
	var lift_next = float(bool(mask & (1 << ((step + 1) % 8)))) * smoothstep(.55, 1., phase)
	var hit = strike - lift_next * .63
	var hands = actor.hands
	match voice:
		0:
			rig.position = Vector3(.203, .178 + .037 * hit, .24)
			rig.rotation.z = .18 + .76 * hit
			hands[1].position = rig.transform * Vector3(0, .068, 0)
		1:
			rig.position = Vector3(-.05, -.012, .249)
			rig.rotation.z = .38
			var active = step % 4 if strike > 0. else -1
			if vibrating != active and vibrating >= 0:
				bend_string(vibrating, 0.)
			vibrating = active
			if active >= 0:
				bend_string(active, .005 * strike * sin(phase * TAU * 3.))
			hands[0].position = (
				rig.transform * Vector3(0, .347 + .035 * sin(pulse_at * 1.7), .092)
			)
			hands[1].position = rig.transform * Vector3(.026 + .036 * hit, .073, .107)
		2:
			rig.position = actor.head.transform * Vector3(0, -.083, .205)
			rig.rotation = Vector3(-.79 - .12 * hit, 0, .24)
			hands[0].position = rig.transform * Vector3(-.013, -.125, .012)
			hands[1].position = rig.transform * Vector3(.013, -.248, .012)
		3:
			rig.position = Vector3(0, -.015, .299)
			rig.rotation.x = .14
			for i in 2:
				var side = i * 2 - 1
				var stroke = strike if step % 2 == i else -lift_next
				var grip = Vector3(.223 * side, .202 - .027 * stroke, -.045)
				var tip = Vector3(.052 * side, .15 - .061 * stroke, .039)
				tools[i].transform = Transform3D(
					Basis(Quaternion(Vector3.UP, (tip - grip).normalized())), grip
				)
				hands[i].position = rig.transform * grip
