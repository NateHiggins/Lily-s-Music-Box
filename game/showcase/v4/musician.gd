extends "res://showcase/v4/neighbour.gd"
## Only jam neighbours use this rig. Grips are expressed in the instrument's
## frame and resolved before the existing rubber sleeves reach the gloves.
const UPPER = -.121
const LOWER = -.247
const KEY_PITCH = .026
const SKIN = .0909  # .0885 drum surface plus the wire radius.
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
var clapper
var keys = []
var fingers = []
var key_down = [0., 0., 0., 0., 0., 0.]
var stopped = [0., 0., 0.]
var pluck = Vector3.ZERO
var release = 0.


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
		# Three finger pads share one draw, even on a full bandstand.
		var pads = MultiMesh.new()
		pads.transform_format = MultiMesh.TRANSFORM_3D
		pads.mesh = conductor.parts.BallPearl[0]
		pads.instance_count = 3
		fingers.append(pads)
		var draw = MultiMeshInstance3D.new()
		draw.multimesh = pads
		glove.add_child(draw)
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
			if not gripping:
				hand.basis = Basis.from_scale(Vector3.ONE * .38)
		if not gripping:
			continue
		var frame = rig.basis
		if voice == 3:
			var along = -(frame * tools[i].basis.y).normalized()
			var across = along.cross(Vector3.BACK).normalized()
			frame = Basis(across, along, across.cross(along))
		# The hose ends on negative local X. Keep that point under the
		# rolled cuff even for a tilted reed and during a snare rebound.
		hand.basis = frame * Basis(Vector3.UP, PI) * Basis.from_scale(Vector3.ONE * .38)
		grips[i].transform = Transform3D(frame, hand.position)
		var side = 2 * i - 1
		for j in 3:
			var at = Vector3(.006 * side, (1 - j) * .031, .032)
			var size = Vector3(.076, .037, .044)
			if voice == 2:
				at.y = (1 - j) * KEY_PITCH
				at.z = keys[3 * i + j].position.z + .023
				size = Vector3(.069, .029, .039)
			elif voice == 1 and i == 1:
				# Extend the index down to the string. The other two curl
				# alongside it, clear of the bridge and the soundboard.
				at = Vector3(.005 + .019 * j, .031 - .029 * j, -.043 + .014 * j)
				size = Vector3(.053, .03, .042)
			elif voice == 1:
				at.y = (j - 1) * .036
				at.z = .061 - .005 * stopped[j]
				# Reach behind the fingertip to join the palm, keeping
				# the pad just above the line of the strings.
				size = Vector3(.075, .037, .054)
				at.x = -.009
			elif voice == 3:
				at.z = .028
			fingers[i].set_instance_transform(j, Transform3D(Basis.from_scale(size), at))


func assemble(kind):
	if grips.is_empty():
		make_grips()
	if rig:
		rig.hide()
		rig.queue_free()
	tools.clear()
	keys.clear()
	clapper = null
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
			clapper = Node3D.new()
			rig.add_child(clapper)
			clapper.position.y = -.07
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
			for i in 2:
				for j in 3:
					var key = Node3D.new()
					key.position.y = (UPPER if i == 0 else LOWER) + KEY_PITCH * (1 - j)
					rig.add_child(key)
					keys.append(key)
					oval(0, key.position.y, .021, .029, .022, .005)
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
	if clapper:
		rod(Vector3.ZERO, Vector3.DOWN * .074, .009, "Gold")
		oval(0, -.075, 0, .05, .049, .05, "Pearl")
		flush(clapper)
	for key in keys:
		oval(0, 0, 0, .023, .018, .007, "Pearl")
		flush(key)
	for handle in tools:
		rod(Vector3.DOWN * .058, Vector3.UP * .13, .019)
		oval(0, -.056, 0, .024, .013, .024, "Gold")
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
	# Work in the score's clock. Reach the stop *on* the note, even across
	# the eighth-step wrap, and carry the motion on through a short release.
	var sounding = bool(mask & (1 << (step % 8)))
	var coming = bool(mask & (1 << ((step + 1) % 8)))
	var strike = 1. - smoothstep(.055, .49, phase) if sounding else 0.
	var approach = smoothstep(.78, 1., phase) if coming else 0.
	var windup = smoothstep(.43, .78, phase) * (1. - approach) if coming else 0.
	var hit = strike + approach - windup * .48
	var hands = actor.hands
	match voice:
		0:
			rig.position = Vector3(.203, .178 + .037 * hit, .24)
			rig.rotation.z = .18 + .76 * hit
			var swing = sin(phase * TAU) * (1. - smoothstep(.06, .58, phase)) if sounding else 0.
			clapper.rotation.z = -.63 * hit + .44 * swing
			hands[1].position = rig.transform * Vector3(0, .068, 0)
		1:
			rig.position = Vector3(-.05, -.012, .249)
			rig.rotation.z = .38
			bass_stroke(step, phase, sounding, coming)
			for j in 3:
				stopped[j] = strike if (step % 8) % 3 == j else 0.
				if ((step + 1) % 8) % 3 == j:
					stopped[j] += approach
			hands[0].position = (
				rig.transform * Vector3(0, .347 + .035 * sin(pulse_at * PI / 2.), .057)
			)
			hands[1].position = rig.transform * (pluck + Vector3(-.005, -.031, .066))
		2:
			rig.position = actor.head.transform * Vector3(0, -.088, .213)
			rig.rotation = Vector3(-.79 - .12 * hit, 0, .24)
			hands[0].position = rig.transform * Vector3(0, UPPER, 0)
			hands[1].position = rig.transform * Vector3(0, LOWER, 0)
			# Change fingering into each attack. Both hands sit over the
			# same six cups on the model in all three camera modes.
			for j in 6:
				var press = strike if plays_key(step, j) else 0.
				if plays_key(step + 1, j):
					press += approach
				key_down[j] = press
				keys[j].position.z = .0195 + .005 * (1. - press)
		3:
			rig.position = Vector3(0, -.015, .299)
			rig.rotation.x = .14
			for i in 2:
				var down = strike if step % 2 == i else approach
				var up = windup if step % 2 != i else 0.
				sweep(i, down, up)


func plays_key(step, finger):
	# Even a sparse backbeat alternates the two inside fingers.
	return (step % 8 + (1 if finger >= 3 else 0)) % 3 != (finger % 3)


func bass_stroke(step, phase, sounding, coming):
	# Come to rest on the next string before drawing it sideways. On
	# release the index follows through while the string rings on its own.
	var prepare = smoothstep(.53, .82, phase) if coming else 0.
	var pull = smoothstep(.82, 1., phase) if coming else 0.
	var right = 1. - smoothstep(.14, .52, phase) if sounding else 0.
	var through = smoothstep(.05, .22, phase) * right
	var active = -1
	var bend = 0.
	if prepare > 0.:
		active = (step + 1) % 4
		bend = .0035 * pull
	elif right > 0.:
		active = step % 4
		bend = .0035 * cos(phase * TAU * 4.) * exp(-phase * 6.) * right
	if vibrating != active and vibrating >= 0:
		bend_string(vibrating, 0.)
	vibrating = active
	if active >= 0:
		bend_string(active, bend)
	release = 1. - right - prepare
	var x = .026 * release + (active - 1.5) * .009 * (right + prepare)
	x += .0035 * (right + pull) + .017 * through
	pluck = Vector3(x, .084, .093 + .017 * release + .009 * through)


func sweep(i, down, up):
	var side = 2 * i - 1
	var facing = -1. if first_person else 1.
	var tip = Vector3(
		side * (.058 + .017 * up - .011 * down),
		lerpf(.118, SKIN, down) + .032 * up,
		facing * (.023 + .016 * down)
	)
	# Derive the handle from the landing, with the fan across the skin.
	# A shortest-arc rotation also rolls it, burying one of the outer wires.
	var axis = Vector3(-.79 * side, -.46 + .08 * up, .405 * facing).normalized()
	var across = axis.cross(Vector3.UP).normalized()
	var grip = tip - axis * .209
	tools[i].transform = Transform3D(Basis(across, axis, across.cross(axis)), grip)
	actor.hands[i].position = rig.transform * grip
