extends Node3D
## The station's three rows of columns carry a little call-and-answer.
## Brackets follow the near transport GLB. Use the real car centres as cues.
var fixtures = []
var train
var clock = 0.
var replies = 0
var crossings = 0
var rest = 0.
var active = 0


func mount(row):
	var world = row.conductor.demo.world
	var station = world.find_child("EasternPlazaStation", true, false)
	train = world.find_child("QueensboroElCars", true, false)
	if not station:
		return
	var street = row.street
	for bay in 6:
		for track in 3:
			var facing = -1. if track == 2 else 1.
			var column = Vector3(28. + 15. * bay, 0, [-3.45, 11., 27.45][track])
			var base = (
				global_transform.affine_inverse()
				* station.global_transform
				* Transform3D(Basis(Vector3.UP, PI if facing < 0 else 0.), column)
			)
			# Two riveted saddle plates, knee brace and an enamel hood.
			for y in [3.58, 4.42]:
				street.mark(base, 0, y, 0, .727, .19, .75, 6)
				for x in [-.24, .24]:
					street.mark(base, x, y, .387, .048, .048, .034, 1)
			street.mark(base, 0, 4.42, .89, .105, .122, 1.31, 0)
			street.mark(
				base * Transform3D(Basis(Vector3.RIGHT, -PI * .25), Vector3(0, 4., .77)),
				0,
				0,
				0,
				.084,
				.085,
				1.14,
				0
			)
			street.mark(base, 0, 4.215, 1.43, .095, .4, .095, 1)
			street.mark(base, 0, 4.045, 1.43, .52, .144, .52, 6)
			street.mark(base, 0, 3.95, 1.43, .79, .07, .79, 1)
			street.mark(base, 0, 3.63, 1.43, .524, .59, .524, 4 if track != 1 else 7)
			for x in [-.268, .268]:
				for z in [-.268, .268]:
					street.mark(base, x, 3.63, 1.43 + z, .038, .61, .038, 0)
			street.mark(base, 0, 3.31, 1.43, .61, .075, .61, 6)
			street.mark(base, 0, 3.24, 1.43, .19, .088, .19, 1)
			var lamp = Node3D.new()
			add_child(lamp)
			lamp.transform = base * Transform3D(Basis.IDENTITY, Vector3(0, 3.63, 1.43))
			var face = Node3D.new()
			lamp.add_child(face)
			face.position.z = .285
			row.ball(face, 0, 0, 0, .427, .301, .086, "Black")
			row.face(face, 0, .018, .045, 1.29)
			face.hide()
			var bell = row.chime(lamp, [293.66, 369.99, 440., 554.37, 587.33, 739.99][bay])
			bell.volume_db = -19.
			bell.unit_size = 3.
			bell.max_distance = 16.
			var pool = OmniLight3D.new()
			lamp.add_child(pool)
			pool.position.y = -.55
			pool.omni_range = 12.5
			pool.light_color = Color("ffd39c") if track != 1 else Color("9edad9")
			pool.light_specular = .28
			pool.hide()
			fixtures.append(
				{
					"node": lamp,
					"pool": pool,
					"face": face,
					"bell": bell,
					"bay": bay,
					"track": track,
					"sounded": false,
					"noticed": false,
					"ring": -1.,
					"rail": 0.,
					"arrived": false
				}
			)
		street.flush()


func advance(row, delta, pos):
	clock += delta
	rest -= delta
	active = 0
	var cars = []
	if train and train.multimesh and pos.x > 45. and pos.x < 137. and absf(pos.z) < 58.:
		var mm = train.multimesh
		var local = global_transform.affine_inverse() * train.global_transform
		var service = row.street.railway
		var parked = service.cab and not service.riding
		if service.riding:
			cars.append(to_local(service.cab.global_position))
		for i in range(2 if parked else 0, mm.visible_instance_count):
			cars.append(local * mm.get_instance_transform(i).origin)
	for f in fixtures:
		var point = f.node.position
		var distance = pos.distance_to(point)
		f.pool.visible = distance < 21.
		if not f.pool.visible:
			f.face.hide()
			f.noticed = false
			f.arrived = false
			f.ring = -1.
			continue
		active += 1
		var passing = false
		for car in cars:
			if absf(car.x - point.x) < 7.1 and absf(car.z - point.z) < 16.:
				passing = true
				break
		if passing and not f.arrived:
			crossings += 1
		f.arrived = passing
		f.rail = move_toward(f.rail, 1. if passing else 0., delta * (4. if passing else 1.2))
		var gap = row.eye - point
		var looking = (
			distance < 8.
			and gap.dot(f.node.basis.z) > .6
			and gap.normalized().dot(-row.watching) > .98
		)
		if distance > 10.:
			f.noticed = false
		if looking and not f.noticed and rest <= 0. and row.street.trace(row.eye, point).is_empty():
			f.noticed = true
			replies += 1
			rest = 2.4
			for peer in fixtures:
				if peer.bay == f.bay:
					peer.sounded = false
					peer.ring = clock + .19 * posmod(peer.track - f.track, 3)
		var since = clock - f.ring
		if f.ring >= 0. and since >= 0. and not f.sounded:
			f.sounded = true
			if not row.busy:
				f.bell.play()
		var answer = 0. if f.ring < 0. or since < 0. else 1. - smoothstep(.16, 1.18, since)
		f.face.visible = distance < 12.
		f.face.rotation.z = .13 * sin(32. * clock) * f.rail + .31 * answer * sin(10. * since)
		f.face.position.y = .044 * answer + .023 * f.rail * sin(24. * clock)
		f.pool.light_energy = (
			(9.5 + 4. * answer + f.rail * (1.7 + .46 * sin(14. * clock)))
			* (1. - smoothstep(13., 21., distance))
		)
