extends Node3D
## The observation local runs on the outside track. The other track keeps
## the existing inbound service. All station measurements are in source space.
const HOME = -25.
const RUN = 23.
var ward
var train
var cab
var gates = []
var deck
var far_end
var player
var bell
var wheels
var boarding_armed = true
var link
var seat_x = 0.
var at_far = false
var riding = false
var elapsed = 0.
var trips = 0
var start
var angle = 0.
var next_bell = 0.
var signboard
var hint = ""


func install(w):
	ward = w
	train = w.row.plaza.train
	player = w.viewer
	var station = w.row.conductor.demo.world.find_child("EasternPlazaStation", true, false)
	if not train or not train.multimesh or not station:
		return
	w.add_child(self)
	global_transform = station.global_transform
	# The old landing cut through the upper floor of the brick factory.
	# V4 stops twelve metres further along, over the low shop roofs.
	far_end = train._track_end(0) - (21. if ward.v4_streets else 33.)
	train.set_process(false)
	train.multimesh.custom_aabb = train.multimesh.custom_aabb.expand(
		Vector3(41., train._rail_top, -4.)
	)
	ward.flush()
	build_station()
	finish(self, 95.)
	deck = Node3D.new()
	add_child(deck)
	deck.global_transform = track(far_end)
	build_deck()
	finish(deck, 112.)
	cab = Node3D.new()
	add_child(cab)
	cab.global_transform = track(HOME)
	build_car()
	finish(cab, 133.)
	bell = w.row.chime(cab, 659.25)
	bell.max_distance = 19.
	bell.unit_size = 4.
	wheels = AudioStreamPlayer3D.new()
	cab.add_child(wheels)
	wheels.bus = "World"
	wheels.stream = rail_loop()
	wheels.unit_size = 3.
	wheels.max_distance = 21.
	set_gate(0.)
	update_train(0., HOME)


func _exit_tree():
	if is_instance_valid(train):
		train.set_process(true)
	if riding and is_instance_valid(player):
		player.set_physics_process(true)


func track(s):
	if s < 0.:
		# Ease the source platform offset into the outer viaduct rail.
		return (
			global_transform
			* Transform3D(
				Basis.IDENTITY,
				Vector3(
					104. + s,
					16.68,
					lerpf(
						9.2,
						to_local(train.to_global(train._track_point(0., 0))).z,
						smoothstep(-6., 0., s)
					)
				)
			)
		)
	var a = train._track_point(s, 0)
	var x = (train._track_point(s + .1, 0) - train._track_point(s - .1, 0)).normalized()
	return (
		train.global_transform
		* Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), a + Vector3.UP * 1.13)
	)


func finish(parent, reach):
	var count = ward.get_child_count()
	ward.flush(reach)
	for idx in range(ward.get_child_count() - 1, count - 1, -1):
		var part = ward.get_child(idx)
		part.reparent(parent, false)
		if parent != self:
			var mat = part.multimesh.mesh.material.duplicate()
			mat.uv1_world_triplanar = false
			part.multimesh.mesh.material = mat


func block(x, y, z, sx, sy, sz, paint):
	ward.mark(Transform3D.IDENTITY, x, y, z, sx, sy, sz, paint)


func solid(parent, at, extent):
	var body = StaticBody3D.new()
	parent.add_child(body)
	body.position = at
	var shape = CollisionShape3D.new()
	body.add_child(shape)
	shape.shape = BoxShape3D.new()
	shape.shape.size = extent


func words(parent, txt, at, width, yaw = 0.):
	var label = ward.row.title(parent, txt, at, width)
	label.rotation.y = yaw
	label.modulate = Color("ffe1a3")
	label.visibility_range_end = 48.
	return label


func board(x, y, z, name_text, width):
	block(x, y, z, .14, .58, width + .2, 6)
	for side in [-1, 1]:
		block(x, y + .85, z + side * width * .36, .038, 1.14, .038, 0)
		block(x, y + side * .288, z, .168, .042, width + .25, 1)
		words(self, name_text, Vector3(x + side * .081, y, z), width, side * PI * .5)


func build_station():
	board(28.25, 4.1, 11., "PLAZA  •  LOCAL", 3.4)
	board(32., 3.1, -4.98, "EASTERN PLAZA", 3.66)
	board(30.25, 8.76, -5.75, "LOCAL  →", 1.56)
	board(32., 9.17, 4.77, "OBSERVATION  ↑", 2.7)
	board(32., 9.17, 20.77, "SOUTH  •  GALLERY", 2.95)
	board(61.9, 14.19, 4.775, "LOCAL  ↑", 2.74)
	for level in [11.38, 16.68]:
		for z in [4., 20.]:
			for x in [42., 55., 71., 86., 98.]:
				var top = level + 2.64
				block(x, top + .44, z, .065, .95, .065, 0)
				block(x, top, z, .53, .073, .53, 1)
				block(x, top - .145, z, .36, .24, .36, 4)
				ward.sockets.append(ward.to_local(to_global(Vector3(x, top - .41, z))))
			for x in [48., 91.]:
				block(x, level + .49, z, 3.14, .12, .66, 2)
				for end in [-1, 1]:
					block(x + end * 1.28, level + .24, z, .135, .48, .57, 0)
				solid(self, Vector3(x, level + .28, z), Vector3(3.12, .56, .65))
			for side in [-1, 1]:
				var edge = z + side * 3.54
				block(65.5, level + .012, edge, 74.86, .02, .144, 1)
				# Fixed guard panels except at the one live boarding position.
				for j in 25:
					var x = 29.5 + 3 * j
					if level > 15. and z == 4. and side == 1 and absf(x - 79.) < 2.:
						continue
					for y in [.31, 1.07]:
						block(x, level + y, edge, 3., .047, .05, 0)
					block(x, level + .54, edge, .065, 1.08, .065, 6)
				if level > 15. and z == 4. and side == 1:
					for span in [[28., 77.7], [80.3, 103.]]:
						solid(
							self,
							Vector3((span[0] + span[1]) * .5, level + .92, edge),
							Vector3(span[1] - span[0], 1.84, .12)
						)
				else:
					solid(self, Vector3(65.5, level + .92, edge), Vector3(75., 1.84, .12))
	solid(self, Vector3(79., 17.68, 7.72), Vector3(2.66, 2., .08))
	for side in [-1, 1]:
		block(79. + side * 1.32, 17.28, 7.54, .105, 1.2, .105, 6)
		for y in [.31, 1.07]:
			block(79. + side * 2.15, 16.68 + y, 7.54, 1.7, .047, .05, 0)
	board(42., 14.04, 4., "LOCAL  •  NEXT STAIR", 3.4)
	board(71., 19.34, 4., "EASTERN PLAZA", 3.14)
	board(79., 19.38, 6.12, "OVERLOOK   •   FREE", 3.04)
	board(58., 19.34, 4., "STREET  ↓", 2.68)
	board(43., 14.04, 20., "STREET  ↓", 2.8)
	board(71., 19.34, 20., "SOUTH  •  GALLERY", 3.2)
	for x in [31., 35., 64.]:
		var z = -4.2 if x == 31. else 4.
		var y = 2.51 if x == 31. else (9.43 if x == 35. else 14.72)
		ward.sockets.append(ward.to_local(to_global(Vector3(x, y, z))))


func build_deck():
	block(0, -.14, -3.87, 21., .28, 4.74, 2)
	solid(deck, Vector3(0, -.14, -3.87), Vector3(21., .28, 4.74))
	for j in 42:
		block(.5 * j - 10.25, .002, -3.87, .023, .007, 4.74, 0)
	for side in [-1, 1]:
		block(0, -.46, -3.87 + side * 1.82, 21., .51, .24, 0)
		if not ward.v4_streets:
			solid(deck, Vector3(side * 10.42, 1., -3.87), Vector3(.16, 2., 4.74))
			for y in [.28, .72, 1.16]:
				block(side * 10.42, y, -3.87, .065, .068, 4.74, 1)
		for z in [-1.59, -6.14]:
			block(side * 5.9, .56, z, 9., .035, .074, 1)
			block(side * 5.9, 1.14, z, 9., .067, .085, 6)
			solid(deck, Vector3(side * 5.9, 1., z), Vector3(9., 2., .105))
			for j in 13:
				block(side * (1.42 + j * .75), .59, z, .046, 1.17, .046, 0)
		for z in [-2., -6.]:
			block(side * 3.1, 1.62, z, .13, 3.24, .13, 6)
			block(side * 3.1, 2.87, z, .26, .24, .26, 4)
	solid(deck, Vector3(0, 1., -1.51), Vector3(2.85, 2., .08))
	if not ward.v4_streets:
		block(0, 1.14, -6.14, 2.83, .067, .085, 6)
		solid(deck, Vector3(0, 1., -6.14), Vector3(2.84, 2., .105))
	block(0, 3.25, -3.96, 7.1, .15, 4.57, 6)
	block(0, 2.63, -1.96, 4., .49, .11, 0)
	words(deck, "RETURN  •  PLAZA", Vector3(0, 2.63, -2.03), 3.74, PI)
	block(0, 2.66, -5.91, 5.1, .61, .12, 0)
	var placard = "THE OVERLOOK  •  WORN" if ward.v4_streets else "THE OVERLOOK"
	words(deck, placard, Vector3(0, 2.67, -5.84), 4.36)
	words(deck, "EASTERN PLAZA", Vector3(0, 2.67, -5.98), 4.36, PI)
	for j in [-1, 1]:
		ward.sockets.append(ward.to_local(deck.to_global(Vector3(j * 3., 2.64, -4.))))
	var keys = []
	for i in 5:
		var x = 1.7 + i * 1.63
		block(x, .015, -4., 1.02, .028, 1.52, 1)
		block(x, .036, -4., .92, .016, 1.40, 5)
		for side in [-1, 1]:
			block(x + side * .34, .05, -4.51, .18, .02, .38, 0)
		var pos = ward.to_local(deck.to_global(Vector3(x, .04, -4.)))
		keys.append([Transform3D(Basis.IDENTITY, pos), [4, 7, 12, 9, 2][i]])
	ward.galleries.piano.strips.append(keys)
	perch()
	for x in [-5., -8.]:
		for j in 5:
			block(x, .46, -5.39 + j * .108, 2.18, .062, .094, 2)
			block(x, .6 + j * .105, -5.5, 2.18, .093, .055, 2)
		for side in [-1, 1]:
			block(x + side * .83, .23, -5.17, .096, .46, .51, 6)
			block(x + side * .83, .72, -5.554, .096, .69, .058, 1)
		solid(deck, Vector3(x, .5, -5.25), Vector3(2.16, 1., .65))
		ward.sockets.append(ward.to_local(deck.to_global(Vector3(x, 2.55, -4.))))
		block(x, 1.41, -6.16, .072, 2.82, .072, 6)
		block(x, 2.77, -6.16, .26, .38, .26, 4)
		block(x, 2.97, -6.16, .38, .062, .38, 0)


var bird
var beak
var echo
var reply = []
var rest = 0.
var answered = 0
var listening = true


# The rail canary answers a player's pocket tune without consuming it.
func perch():
	var ink = ward.row
	bird = Node3D.new()
	deck.add_child(bird)
	bird.hide()
	bird.position = Vector3(9, 1.18, -6.14)
	for side in [-1, 1]:
		ink.bar(bird, Vector3(side * .074, .02, 0), Vector3(side * .074, .19, 0), .027)
		ink.ball(bird, side * .074, .014, .034, .107, .042, .144)
		ink.ball(bird, side * .177, .262, -.045, .14, .19, .31, "Black").rotation.x = .5
	ink.ball(bird, 0, .282, 0, .43, .423, .41, "Black")
	ink.ball(bird, 0, .268, .071, .34, .353, .309)
	ink.ball(bird, 0, .542, .02, .51, .457, .474, "Black")
	for side in [-1, 1]:
		ink.ball(bird, side * .085, .57, .211, .173, .25, .117)
		ink.ball(bird, side * .071, .565, .265, .065, .132, .046, "Black")
		ink.ball(bird, side * .067, .603, .286, .026, .034, .016)
		ink.ball(bird, side * .05, .77, -.024, .054, .214, .067, "Black").rotation.z = side * -.5
	ink.ball(bird, 0, .474, .283, .17, .052, .156)
	beak = ink.ball(bird, 0, .442, .277, .14, .035, .123)
	echo = ink.chime(bird, 523.25)
	echo.volume_db = -13.
	echo.max_polyphony = 3


func on_overlook(point):
	if not at_far or riding:
		return false
	var pos = deck.to_local(point)
	if (
		ward.v4_streets and pos.x < -10.12 and pos.x > -32.65
		and pos.z > -12.1 and pos.z < -1.25 and pos.y > -.6 and pos.y < 6.
	):
		return true
	if pos.length_squared() < 196.:
		return true
	return (
		ward.v4_streets and absf(pos.y) < 3.
		and pos.x > 10.2 and pos.x < 22.7 and pos.z < -1.2 and pos.z > -12.2
	)


func sing(delta, here):
	var gap = bird.position + Vector3.UP * .49 - deck.to_local(player.camera.global_position)
	var facing = gap.normalized().dot(deck.global_basis.inverse() * (-player.camera.global_basis.z))
	var piano = ward.galleries.piano
	if gap.length() > 3.4:
		listening = true
	if (
		gap.length() < 2.75
		and facing > .91
		and listening
		and reply.is_empty()
		and piano.phrase.size() == 5
	):
		listening = false
		reply = piano.phrase.duplicate()
		rest = .23
	rest = maxf(0., rest - delta)
	if not reply.is_empty() and rest <= 0.:
		echo.pitch_scale = pow(2., reply.pop_front() / 12.)
		echo.play()
		answered += 1
		rest = .286
	var chirp = smoothstep(.09, .246, rest)
	beak.position.y = .442 - .063 * chirp
	bird.rotation.y = clampf(atan2(here.x - 9., here.z + 6.14), -.81, .81)
	bird.rotation.z = .12 * chirp + .044 * sin(ward.row.age * 3.)
	bird.scale.y = 1. + chirp * .122


func build_car():
	# Riveted underframe, clerestory, open centre vestibule and two saloons.
	block(0, -.105, 0, 12.2, .21, 2.76, 2)
	block(0, -.35, 0, 11.92, .32, 2.47, 0)
	block(0, 2.64, 0, 12.43, .17, 2.87, 6)
	block(0, 2.84, 0, 11.35, .26, 1.33, 2)
	block(0, 3., 0, 11.49, .09, 1.43, 0)
	for side in [-1, 1]:
		block(0, 2.5, 1.337 * side, 12.17, .15, .12, 1)
		block(6. * side, .49, 0, .12, .99, 2.68, 6)
		block(6. * side, 2.24, 0, .12, .51, 2.68, 6)
		block(6. * side, 1.61, 0, .14, 1.26, .081, 1)
		block(6.09 * side, .69, 0, .15, .37, .38, 4)
		block(side * 3.87, -.73, 0, 2.82, .55, 1.9, 0)
		for y in [.13, .88, 2.1]:
			block(6.071 * side, y, 0, .049, .047, 2.71, 1)
		for i in 6:
			block(side * (.52 + i * .85), 2.54, 0, .45, .075, .36, 1)
			block(side * (.52 + i * .85), 2.524, 0, .37, .072, .29, 4)
			block(side * (.52 + i * .85), 2.82, .68, .62, .12, .051, 4)
		for sign_dir in [-1, 1]:
			var z = sign_dir * 1.314
			block(side * 3.5, .47, z, 5., .94, .128, 6)
			block(side * 3.5, 2.34, z, 5., .27, .126, 6)
			for y in [.12, .78, .94, 2.17]:
				block(side * 3.5, y, z, 5., .05, .157, 1)
			for j in 7:
				var x = side * (1. + .82 * j)
				block(x, 1.57, z, .087, 1.35, .138, 2)
				block(x, .48, z, .036, .57, .157, 1)
			# Overhead handrails and leather loops stay clear of the view.
			block(side * 3.38, 2.38, sign_dir * .66, 4.89, .035, .035, 1)
			for j in 5:
				var hx = side * (1.42 + j * .98)
				block(hx, 2.47, sign_dir * .66, .024, .18, .024, 1)
				for k in [-1, 1]:
					block(hx + k * .064, 2.25, sign_dir * .66, .019, .27, .026, 2)
				block(hx, 2.12, sign_dir * .66, .15, .035, .035, 5)
			for x in [2.42, 4.86]:
				block(side * x, .21, sign_dir * .87, .12, .42, .56, 0)
				block(side * (x + .235), 1.085, sign_dir * .87, .09, .057, .75, 1)
				for k in 4:
					block(side * (x + .186), .638 + .108 * k, sign_dir * .87, .022, .072, .68, 6)
				block(side * x, .44, sign_dir * .87, .51, .11, .73, 2)
				block(side * (x + .238), .72, sign_dir * .87, .084, .68, .73, 2)
	finish(cab, 133.)
	for side in [-1, 1]:
		var gate = Node3D.new()
		cab.add_child(gate)
		gates.append(gate)
		for j in 12:
			block((j - 5.5) * .165, .46, 0, .04, .92, .04, 1)
		for y in [.11, .86]:
			block(0, y, 0, 2., .082, .075, 0)
		finish(gate, 69.)
	signboard = words(cab, "EASTERN PLAZA", Vector3(0, 2.28, -1.404), 2.51, PI)
	block(0, 2.27, -1.347, 2.87, .372, .083, 0)
	var pool = OmniLight3D.new()
	cab.add_child(pool)
	pool.position.y = 2.28
	pool.omni_range = 5.
	pool.light_energy = 2.
	pool.light_color = Color("ffe4ad")
	pool.distance_fade_enabled = true
	pool.distance_fade_begin = 27.


func set_gate(shut):
	for i in 2:
		var amount = shut if i == 1 else 1.
		gates[i].position = Vector3((1. - amount) * 2.03, 0, 1.24 if i == 0 else -1.24)
	signboard.text = "EASTERN PLAZA" if at_far else "OVERLOOK"


func rail_loop():
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var pcm = PackedByteArray()
	pcm.resize(44100)
	var rng = RandomNumberGenerator.new()
	rng.seed = 1929
	var low = 0.
	for i in 22050:
		var t = i / 22050.
		var noise = rng.randf_range(-1., 1.)
		low = lerpf(low, noise, .056)
		var tap = fposmod(t, .5)
		var clack = exp(-tap * 43.) + .65 * exp(-fposmod(tap - .118, .5) * 51.)
		var value = (
			low * .75 + .12 * sin(TAU * 61 * t) + clack * (noise * .24 + .28 * sin(TAU * 148 * t))
		)
		pcm.encode_s16(i * 2, int(21500 * value))
	stream.data = pcm
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = 22050
	return stream


func update_train(delta, s):
	cab.global_transform = track(s)
	# Preserve the inbound train's existing schedule. Use the opposite island track.
	var mm = train.multimesh
	var inv = train.global_transform.affine_inverse()
	var count = 0
	for distance in [s - 13.85, s - 29.05]:
		var pose = track(distance)
		pose.origin.y -= 1.13
		mm.set_instance_transform(count, inv * pose)
		mm.set_instance_color(count, Color.WHITE)
		count += 1
	train._elapsed = fposmod(train._elapsed + delta, train.SERVICE_INTERVAL_S)
	var first = (
		train._track_end(1)
		- (
			fposmod(train._elapsed + train.INBOUND_PHASE_S, train.SERVICE_INTERVAL_S)
			* train.SPEED_MPS
		)
	)
	for i in train.CARS_PER_TRAIN:
		var d = first + i * train.CAR_PITCH_M
		var alpha = (
			smoothstep(train.STATION_START_M, train.STATION_FADE_END_M, d)
			* (1. - smoothstep(train._track_end(1) - train.FAR_FADE_M, train._track_end(1), d))
		)
		if alpha <= 0.:
			continue
		var a = train._track_point(d - train.TRUCK_HALF_SPAN_M, 1)
		var b = train._track_point(d + train.TRUCK_HALF_SPAN_M, 1)
		var x = (a - b).normalized()
		mm.set_instance_transform(
			count, Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), (a + b) * .5)
		)
		mm.set_instance_color(count, Color(1., 1., 1., alpha))
		count += 1
	mm.visible_instance_count = count


func depart():
	seat_x = 0.
	riding = true
	elapsed = 0.
	start = cab.to_local(player.global_position)
	angle = cab.global_rotation.y
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	bell.pitch_scale = 1.2
	bell.play()
	wheels.play()


func ride(delta):
	elapsed += delta
	var t = clampf((elapsed - 1.5) / RUN, 0., 1.)
	var speed = smoothstep(0., .12, t) * smoothstep(0., .12, 1. - t)
	var progress = progress_at(elapsed)
	update_train(delta, lerpf(HOME, far_end, 1. - progress if at_far else progress))
	var yaw = cab.global_rotation.y
	player.global_rotation.y += wrapf(yaw - angle, -PI, PI)
	angle = yaw
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.apply_look_rate(
			Input.get_vector("look_left", "look_right", "look_up", "look_down"),
			delta * preload("res://showcase/preferences.gd").gain()
		)
	var seat = Vector3(seat_x, .025 + .014 * speed * sin(elapsed * 12.), 0)
	var here = start.lerp(seat, smoothstep(0., .86, elapsed))
	wheels.volume_db = -39. + speed * 25.
	wheels.pitch_scale = .6 + .55 * speed
	var arrive = elapsed - RUN - 1.5
	if arrive < 0.:
		set_gate(smoothstep(.89, 1.36, elapsed))
		hint = (
			("EASTERN PLAZA" if at_far else "THE OVERLOOK")
			+ "   •   "
			+ str(ceili(-arrive))
			+ " s   /   Look around"
		)
	else:
		if arrive < delta:
			bell.pitch_scale = .86
			bell.play()
		set_gate(1. - smoothstep(0., .54, arrive))
		here = seat.lerp(Vector3(seat_x, .06, -3.13), smoothstep(.62, 1.91, arrive))
		hint = "Eastern Plaza" if at_far else "The Overlook"
	player.global_position = cab.to_global(here)
	if arrive >= 1.91:
		wheels.stop()
		riding = false
		at_far = not at_far
		bird.visible = at_far
		listening = true
		boarding_armed = false
		set_gate(0.)
		trips += 1
		player.velocity = Vector3.ZERO
		player.set_physics_process(true)
		player.reset_physics_interpolation()


func advance(delta):
	hint = ""
	if not cab:
		return
	if link and link.advance(self, delta):
		return
	var shared = link and link.available
	if not shared:
		if riding:
			ride(delta)
			return
		update_train(delta, far_end if at_far else HOME)
	var point = to_local(player.global_position)
	var platform = link.stops[int(at_far)] if shared else cab.global_transform
	var inside = platform.affine_inverse() * player.global_position
	var move = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if inside.z < -3.6 or move.is_zero_approx():
		boarding_armed = true
	if (
		absf(inside.y) < .46
		and absf(inside.x) < 1.
		and inside.z < -1.
		and inside.z > (-2.94 if at_far else -4.8)
	):
		hint = (
			"Walk in to ride to " + ("Eastern Plaza" if at_far else "The Overlook") + "   •   Free"
		)
		var approach = player.global_basis * Vector3(move.x, 0., move.y)
		if shared:
			hint = link.prompt()
		if boarding_armed and inside.z > -2.09 and approach.dot(platform.basis.z) > .03:
			if shared:
				link.ticket = int(at_far)
				return
			depart()
			return
	elif on_overlook(player.global_position):
		sing(delta, inside)
		hint = ward.galleries.piano.notice
		if ward.v4_streets and inside.x >= 4. and hint.is_empty():
			hint = "Walk past the piano keys to the garden"
		if inside.x < -4.:
			hint = "North end   •   Hold right mouse or RT to zoom"
		if hint.is_empty():
			hint = "Step on all 5 keys   •   Ride back under the roof"
	else:
		hint = _station_hint(point)


func _station_hint(point: Vector3) -> String:
	var foot := point.y < 1. and point.distance_to(Vector3(31., 0, -4.2)) < 7.
	var stairs := point.y > 2. and point.x > 28. and point.x < 104. and point.z > -7. and point.z < 24.
	if not foot and not stairs:
		return ""
	# Boarding and platform actions take precedence in advance(). Once the
	# solo visitor heads home, the guide above points down these same stairs.
	if ward.v4_streets:
		var session = ward.row.conductor.demo.table
		if session.mode == session.SOLO and session.state.chapter == 6:
			return "Harukiya   •   Look for the red lantern" if foot else "Eastern Plaza   •   Stairs down to the street"
	if foot:
		return "Eastern Plaza   •   Go up for a free train ride"
	if point.y < 8.:
		return "Take the first stairs to the free train"
	if point.z > 12.:
		return "Go back to the landing for the free train"
	if point.y < 15.:
		return "Take the stairs in the middle of the platform"
	return "Walk onto the train at the Overlook sign"


func progress_at(seconds):
	var t = clampf((seconds - 1.5) / RUN, 0., 1.)
	return (
		(t * t / .24 if t < .12 else (.88 - (1. - t) * (1. - t) / .24 if t > .88 else t - .06))
		/ .88
	)
