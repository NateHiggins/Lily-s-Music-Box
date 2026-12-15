extends RefCounted
## A walk-through music pavilion in the paved court east of the arcade.
## Keep the four axial walks clear. The canopy never blocks the station road.
const CENTRE = Vector3(112., -.02, 42.)
const NOTES = [0, 4, 9, 7, 12]
const TURN = TAU / 8.
var keys = []
var bells = []
var carousel
var ornaments = []
var flashes = []
var playing = -1
var people = []
var trees = []
var organ = preload("res://showcase/ward_organ.gd").new()
var pulses = [0., 0., 0., 0., 0.]
var sounding = false
var installed = false


func install(w):
	# Only build on the surveyed level apron. Exclude a tree, new street
	# fixture or raised ground before adding any part of a column or floor.
	for i in 8:
		var at = CENTRE + spoke(i) * 3.78
		if not clear(w, at, 4.5):
			return
	for x in [-4., 0., 4.]:
		for z in [-4., 0., 4.]:
			if not clear(w, CENTRE + Vector3(x, 0, z), 6.6 if x == 0 and z == 0 else 4.3):
				return
	var base = Transform3D(Basis.IDENTITY, CENTRE)
	organ.install(w)
	pavilion(w, base)
	garden(w, base)
	for side in [-1., 1.]:
		for z in [-2.75, 2.75]:
			var bed = base.translated_local(Vector3(5.8 * side, 0, z))
			if w.blocks.green and clear(w, bed.origin, 1.55):
				bed.basis = Basis(Vector3.UP, side * PI * .5)
				w.blocks.planter(bed, roundi(z + side))
				w.service.guard(w, bed, Vector3(1.5, .4, .56))
		bench(w, base, side)
		var walk = CENTRE + Vector3(side * 8., 0, 0)
		if (
			clear(w, walk, 2.)
			and w.trace(walk + Vector3(0, 1, -10), walk + Vector3(0, 1, 10)).is_empty()
		):
			people.append(w.blocks.routes.size())
			w.blocks.routes.append([walk, Vector3.BACK])
	# The same finding, listening and guide behaviour as the existing
	# street phones. Its receiver faces the approach from the station.
	var phone = Transform3D(Basis(Vector3.UP, PI), CENTRE + Vector3(2., 0, -5.5))
	if clear(w, phone.origin, 2.35):
		w.mark(phone, 0, .64, 0, .201, 1.18, .2, 0)
		w.blocks.castings.fit(w, phone, "callbox")
		w.service.guard(w, phone, Vector3(.38, 1.72, .32))
		w.blocks.tall_fittings.append(phone.origin)
		w.sockets.append(phone * Vector3(0, 2.36, .63))
	w.flush(78.)
	installed = true


func clear(w, at, height):
	var floor_hit = w.blocks.ground(at)
	return (
		floor_hit
		and absf(floor_hit.position.y - CENTRE.y) < .046
		and w.trace(at + Vector3.UP * .09, at + Vector3.UP * height).is_empty()
	)


func spoke(i):
	return Vector3.BACK.rotated(Vector3.UP, (i + .5) * TURN)


func rod(w, a, b, size, finish):
	var frame = Transform3D(Basis(Quaternion(Vector3.UP, a.direction_to(b))), a.lerp(b, .5))
	w.mark(frame, 0, 0, 0, size, a.distance_to(b) + .008, size, finish)


# Eight flat facets on each course of the copper roof. Capped layers also
# supply the visible soffit and the wood-and-brass dance floor underfoot.
func course(w, y, low, high, height, finish):
	var ring = CylinderMesh.new()
	ring.radial_segments = 8
	ring.rings = 0
	ring.top_radius = high
	ring.bottom_radius = low
	ring.height = height
	ring.material = w.materials[finish]
	var frame = Transform3D(Basis(Vector3.UP, TURN * .5), CENTRE + Vector3.UP * y)
	var shape = w.blocks.stock(ring, frame)
	shape.visibility_range_end = 82.


func pavilion(w, base):
	course(w, .009, 5.15, 5.07, .045, 1)
	course(w, .027, 4.98, 4.98, .019, 2)
	course(w, 3.895, 4.65, 4.65, .187, 0)
	course(w, 4.056, 4.72, 4.53, .141, 1)
	course(w, 4.41, 4.53, 2.31, .586, 6)
	course(w, 5.007, 2.32, 1.03, .62, 6)
	course(w, 5.338, 1.09, 1.09, .12, 1)
	course(w, 5.682, .864, .864, .615, 4)
	course(w, 6.27, 1.17, .076, .635, 6)
	w.mark(base, 0, 6.62, 0, .12, .78, .12, 1)
	for i in 8:
		var d = spoke(i)
		var post = Transform3D(Basis(Vector3.UP, (i + .5) * TURN), CENTRE + d * 3.78)
		w.service.guard(w, post, Vector3(.31, 3.85, .31))
		w.blocks.tall_fittings.append(post.origin)
		w.mark(post, 0, 1.95, 0, .147, 3.83, .147, 0)
		for x in [-.075, .075]:
			for z in [-.075, .075]:
				w.mark(post, x, 1.91, z, .031, 2.58, .031, 1)
		for level in [
			[.32, .57, .354, 3],
			[.647, .114, .378, 1],
			[.762, .126, .253, 6],
			[3.16, .104, .24, 1],
			[3.31, .174, .343, 6],
			[3.5, .164, .453, 1]
		]:
			w.mark(post, 0, level[0], 0, level[2], level[1], level[2], level[3])
		var bay = Transform3D(Basis(Vector3.UP, i * TURN), CENTRE)
		for y in [3.56, 3.78]:
			w.mark(bay, 0, y, 3.492, 2.9, .072, .147, 1)
		for j in range(-4, 5):
			var glass = (
				bay * Transform3D(Basis(Vector3.BACK, PI * .25), Vector3(j * .303, 3.664, 3.49))
			)
			w.mark(glass, 0, 0, 0, .154, .154, .059, 4 if j % 2 else 5)
		# Quadrant brackets and radial fan beneath each cornice.
		for s in [-1., 1.]:
			var corner = bay * Vector3(s * 1.441, 3.57, 3.492)
			var prev = bay * Vector3(s * 1.441, 2.74, 3.492)
			for j in range(1, 7):
				var t = j * PI / 12.
				var point = bay * Vector3(s * (.611 + .83 * cos(t)), 2.74 + .83 * sin(t), 3.492)
				rod(w, prev, point, .055, 0)
				rod(w, point, corner, .019, 1)
				prev = point
		w.mark(bay, 0, 3.71, 4.26, 3.54, .205, .13, 6)
		w.mark(bay, 0, 3.599, 4.26, 3.53, .041, .16, 1)
		w.mark(bay, 0, 5.657, .777, .089, .607, .089, 0)
		var hip = CENTRE + d * 2.307 + Vector3.UP * 4.718
		rod(w, CENTRE + d * 4.56 + Vector3.UP * 4.139, hip, .062, 1)
		rod(w, hip, CENTRE + d * 1.046 + Vector3.UP * 5.34, .062, 1)
		# Marquetry stops at the outer edge of the keyboard.
		for r in [2.56, 3.92, 4.42]:
			w.mark(bay, 0, .04, r, .825 * r, .008, .035, 1)
		if i % 2:
			w.sockets.append(bay * Vector3(0, 2.92, 2.65))
		else:
			w.mark(bay, 0, 3.41, 4.25, 2.53, .396, .147, 1)
			w.mark(bay, 0, 3.41, 4.25, 2.46, .334, .168, 0)
			var title = w.row.title(w, "THE   BOWER", bay * Vector3(0, 3.41, 4.34), 2.09)
			title.rotation.y = i * TURN
			title.visibility_range_end = 35.
			title.modulate = Color("ffdf99")
			# Five inlaid notes on the back are visible from inside the pavilion.
			for j in range(-2, 3):
				var note = (
					bay * Transform3D(Basis(Vector3.BACK, PI * .25), Vector3(j * .335, 3.41, 4.153))
				)
				w.mark(note, 0, 0, 0, .116, .116, .046, 1)
				w.mark(bay, j * .335, 3.41, 4.121, .047, .047, .018, 4)
	clockwork(w)
	keyboard(w, base)


func bench(w, base, side):
	var seat = base.translated_local(Vector3(side * 6.15, 0, 5.25))
	seat.basis = Basis(Vector3.UP, -side * PI * .5)
	if not clear(w, seat.origin, 1.3):
		return
	w.service.guard(w, seat, Vector3(2.52, .79, .55))
	for edge in [-1., 1.]:
		w.mark(seat, edge * 1.124, .24, 0, .105, .446, .49, 0)
		w.mark(seat, edge * 1.124, .695, -.26, .083, .594, .072, 0)
		w.mark(seat, edge * 1.124, .677, .017, .115, .08, .59, 1)
		w.mark(seat, edge * 1.124, .568, .235, .053, .202, .063, 0)
	for j in 5:
		w.mark(seat, 0, .45, .11 * (j - 2), 2.57, .071, .102, 2)
		w.mark(seat, 0, .533 + j * .101, -.264, 2.57, .092, .071, 2)
	w.mark(seat, 0, .995, -.27, 2.59, .038, .094, 1)


func clockwork(w):
	# Five singing bells hanging above head height. Each one swings in
	# response to its matching footfall, with no curtain over the path.
	carousel = Node3D.new()
	w.add_child(carousel)
	carousel.position = CENTRE + Vector3.UP * 3.68
	w.row.ball(carousel, 0, -.151, 0, .527, .59, .527, "Gold")
	for i in NOTES.size():
		var pivot = Node3D.new()
		carousel.add_child(pivot)
		pivot.rotation.y = i * TAU / NOTES.size()
		w.row.box(pivot, 0, 0, .729, .042, .067, 1.58, "Gold")
		var bell = Node3D.new()
		pivot.add_child(bell)
		bell.position.z = 1.47
		w.row.box(bell, 0, -.263, 0, .042, .538, .042, "Gold")
		w.row.ball(bell, 0, -.675, 0, .465, .483, .465, "Black")
		w.row.ball(bell, 0, -.84, 0, .622, .143, .622, "Gold")
		w.row.ball(bell, 0, -.906, 0, .169, .207, .169)
		w.row.face(bell, 0, -.657, .221, .68)
		ornaments.append(bell)
	carousel.hide()


func keyboard(w, base):
	# These five notes can travel to the same music rooms as the
	# distant pavement pianos. Leave their routes and note counters alone.
	for i in NOTES.size():
		var key = base.translated_local(Vector3(0, 0, 2. * (i - 2)))
		keys.append([key, NOTES[i]])
		w.mark(key, 0, .054, 0, 1.91, .019, 1.085, 0)
		w.mark(key, 0, .067, 0, 1.85, .012, 1.031, 1)
		w.mark(key, 0, .078, 0, 1.77, .012, .962, 5)
		for side in [-1., 1.]:
			w.mark(key, .745 * side, .098, side * .326, .326, .03, .228, 0)
			w.mark(key, .745 * side, .115, side * .334, .238, .009, .027, 1)
		var inlay = key * Transform3D(Basis(Vector3.UP, PI * .25), Vector3(0, .092, 0))
		w.mark(inlay, 0, 0, 0, .296, .013, .296, 6)
		w.mark(inlay, 0, .011, 0, .18, .01, .18, 1)
		var light = MeshInstance3D.new()
		light.mesh = BoxMesh.new()
		light.mesh.size = Vector3(1.08, .009, .61)
		light.mesh.material = w.materials[7]
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.position = key.origin + Vector3.UP * .113
		light.hide()
		w.add_child(light)
		flashes.append(light)
		var voice = w.row.chime(w, 329.628 * pow(2., NOTES[i] / 12.))
		voice.position = key.origin + Vector3.UP * .44
		voice.volume_db = -13.
		voice.max_distance = 12.
		bells.append(voice)


# Both ends of the court share five mechanical linkages. Identify feet
# in ward coordinates, including the different spacing of the organ pedals.
func key_at(p):
	if not installed or absf(p.y - CENTRE.y) >= .29:
		return -1
	var on_pedals = organ.installed and absf(p.x - organ.FIRST.x) < .92
	if not on_pedals and absf(p.x - CENTRE.x) >= .92:
		return -1
	var along = p.z - (organ.FIRST.z if on_pedals else CENTRE.z - 4.)
	var step = 3. if on_pedals else 2.
	var k = roundi(along / step)
	return k if k >= 0 and k < NOTES.size() and absf(along - k * step) < .54 else -1


func within(p, k):
	return (
		keys[k][0].origin.distance_squared_to(p) < 144.
		or (organ.installed and organ.keys[k][0].origin.distance_squared_to(p) < 144.)
	)


func strike(w, k):
	# Merge a unison footfall. Let different bells ring out together.
	if pulses[k] > .84:
		return
	pulses[k] = 1.
	sounding = true
	if not w.row.busy and not w.calls.roost.active:
		bells[k].play()
		if organ.installed:
			organ.reeds[k].play()


func animate(w, p):
	if not installed:
		return
	carousel.visible = p.distance_squared_to(CENTRE) < 32. * 32.
	var at_organ = organ.installed and p.distance_squared_to(organ.CENTRE) < 38. * 38.
	if not carousel.visible and not at_organ and not sounding:
		if organ.installed and organ.maestro.visible:
			organ.maestro.hide()
		playing = -1
		return
	var delta = w.get_process_delta_time()
	var entered = key_at(p)
	if entered != playing:
		playing = entered
		if playing >= 0:
			# A visitor can answer a chord without writing in your pocket.
			var run = organ.keys if absf(p.x - organ.FIRST.x) < .92 else keys
			var piano = w.galleries.piano
			piano.collect(run, NOTES[playing])
			if not piano.pending.is_empty():
				var instrument = "Bower bells" if run == keys else "The Orchestrion"
				piano.notice = (
					"%s   •   Walk a tune to take it with you   %d / 5"
					% [instrument, piano.pending.size()]
				)
			strike(w, playing)
	var accent = 0.
	for i in ornaments.size():
		var hit = pulses[i]
		accent = maxf(accent, hit)
		var phase = w.row.age * 2.17 + i * 1.26
		ornaments[i].rotation.x = .12 * sin(phase) + hit * .54 * sin(13. * hit)
		ornaments[i].rotation.z = .093 * cos(phase) - hit * .32
		flashes[i].visible = hit > .09
		if hit > .09:
			flashes[i].scale.z = .27 + .73 * hit
	if organ.installed:
		organ.animate(w, pulses, at_organ)
	carousel.rotation.y += delta * (.39 + accent * .82)
	sounding = accent > 0.
	if sounding:
		for i in pulses.size():
			pulses[i] = move_toward(pulses[i], 0., delta * 1.6)


func garden(w, base):
	# Broad paths of scored limestone. Leave the centre clear for the
	# timber floor and reserve parallel walks for passing locals.
	for i in 4:
		var axis = base.rotated_local(Vector3.UP, i * PI * .5)
		var length = 18 if i == 3 and organ.installed else (10 if i % 2 else 7)
		for j in length:
			var at = 4.95 + j
			for s in [-1., 1.]:
				w.mark(axis, .606 * s, -.011, at, 1.196, .067, .982, 3)
				w.mark(axis, 1.265 * s, 0, at, .104, .053, .994, 6)
				w.mark(axis, 1.344 * s, 0, at, .037, .051, .994, 1)
			if i == 3 and organ.installed:
				# Five brass staff lines between console and bandstand.
				for line in range(-2, 3):
					w.mark(axis, .16 * line, .026, at, .019, .009, 1., 1)
				if j % 3 == 1:
					w.mark(axis, 0, .028, at, .665, .009, .029, 1)
			elif j % 2 == 0:
				var brass = axis * Transform3D(Basis(Vector3.UP, PI * .25), Vector3(0, .027, at))
				w.mark(brass, 0, 0, 0, .224, .009, .224, 1)
				w.mark(brass, 0, .007, 0, .15, .009, .15, 6)
	for side in [-1., 1.]:
		if w.blocks.green:
			grove(w, side)
		for end in [-1., 1.]:
			var origin = Vector3(side * 5.35, 0, end * 6.66)
			var foot = base.translated_local(origin)
			if not clear(w, foot.origin, 5.3):
				continue
			standard(w, foot)
			var outer = base.translated_local(Vector3(side * 12.74, 0, end * 4.83))
			if not clear(w, outer.origin, 5.3):
				continue
			standard(w, outer)
			# A low-slung cable of alternating glass beads. Anchor both
			# ends to the new lamp standards above the two commuter walks.
			var prev = foot.origin + Vector3.UP * 4.38
			for i in range(1, 15):
				var t = float(i) / 14.
				var point = (
					foot.origin.lerp(outer.origin, t) + Vector3.UP * (4.38 - .73 * sin(t * PI))
				)
				rod(w, prev, point, .026, 0)
				prev = point
				if i % 2:
					var shade = Transform3D(Basis.IDENTITY, point)
					w.mark(shade, 0, -.075, 0, .063, .16, .063, 1)
					w.mark(shade, 0, -.24, 0, .176, .239, .176, 4 if i % 4 == 1 else 7)
					w.mark(shade, 0, -.366, 0, .182, .026, .182, 1)


func standard(w, foot):
	w.service.guard(w, foot, Vector3(.291, 3.9, .291))
	w.blocks.posts.append(foot.origin)
	w.blocks.tall_fittings.append(foot.origin)
	w.mark(foot, 0, 2.21, 0, .148, 4.41, .148, 0)
	for band in [
		[.14, .456, .28],
		[.526, .308, .526],
		[.851, .366, .113],
		[3.628, .236, .17],
		[4.27, .501, .154],
		[4.886, .588, .088]
	]:
		w.mark(foot, 0, band[0], 0, band[1], band[2], band[1], 1 if band[0] > .7 else 0)
	w.mark(foot, 0, 4.586, 0, .421, .478, .421, 4)
	for x in [-.209, .209]:
		for z in [-.209, .209]:
			w.mark(foot, x, 4.588, z, .037, .552, .037, 0)
	w.mark(foot, 0, 4.96, 0, .352, .093, .352, 6)
	w.mark(foot, 0, 5.079, 0, .091, .166, .091, 1)
	w.sockets.append(foot * Vector3(0, 3.97, 0))


func grove(w, side):
	# Share the city's wind and leaf changes, including bare winter limbs.
	var green = w.blocks.green
	var kind = "plane_a" if side < 0 else "plane_b"
	var key = green.data.stock_names[kind][0]
	var batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = green.bare_meshes[key] if green.bare else green.leaf_meshes[key]
	batch.instance_count = 4
	var count = 0
	for x in [3.45, 11.45]:
		for z in [-8.8, 8.8]:
			var at = CENTRE + Vector3(side * x, 0, z)
			if not clear(w, at, 10.):
				continue
			var pose = Transform3D(Basis(Vector3.UP, side * x + z).scaled(Vector3.ONE * .81), at)
			batch.set_instance_transform(count, pose)
			count += 1
			var bed = Transform3D(Basis.IDENTITY, at)
			w.blocks.planter(bed, roundi(side * x + z))
			w.service.guard(w, bed, Vector3(1.5, .39, .57))
			w.service.guard(w, bed, Vector3(.343, 2.98, .343))
			w.blocks.tall_fittings.append(at)
	if count == 0:
		return
	batch.visible_instance_count = count
	var crown = MultiMeshInstance3D.new()
	crown.multimesh = batch
	crown.visibility_range_end = 94.
	crown.set_meta("v2_city_greenery", kind)
	crown.set_meta("v2_greenery_stock", key)
	w.add_child(crown)
	green.tree_draws.append(crown)
	crown.tree_exiting.connect(func(): green.tree_draws.erase(crown))
	trees.append(crown)
