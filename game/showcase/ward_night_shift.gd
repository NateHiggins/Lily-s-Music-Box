extends RefCounted
## After closing, work goes on upstairs. Only use the brick spandrel between
## the tallest ground-floor cornice and the first sash and flower guards.
var transoms: Array[Transform3D] = []
var drains: Array[Transform3D] = []
var north_socket = Vector3.INF


func install(w):
	# The old gas standard is outside the 215 m streetlamp adoption radius.
	# Use its measured frosted lens and existing pool, not another pole.
	var city = w.frame.get_parent().get_node_or_null("Midground")
	if city:
		for batch in city.data.furniture:
			if batch.kind != "lamp":
				continue
			for lamp in batch.items:
				var p = w.to_local(city.to_global(Vector3(lamp[0], lamp[1], lamp[2])))
				if p.distance_to(Vector3(-5.122, .15, -230.473)) < .09:
					standard(w, p)
					break
	# The end wall faces north, beside the first row-house stair. Never
	# dress the uncollided horizon backdrop on the far side of the gap.
	for i in 2:
		window(w, Vector3(-10.3 - 3.68 * i, 4.54, -218.353), Vector3.FORWARD, i)
	w.flush(48.)

	# West-facing returns of four adjoining walkups. The surveyed masonry
	# plane is x=-34.172. Leave the whole x=-36 walking line untouched.
	for i in 4:
		window(w, Vector3(-34.172, 4.31, 163.638 + 7.62 * i), Vector3.LEFT, i)
	for z in [165.2, 170.75, 176.3]:
		gutter(w, Vector3(-37.14, 0, z))
	w.flush(48.)


func standard(w, p):
	north_socket = p + Vector3(.29, 3.84, 0)
	w.sockets.append(north_socket)
	# Riveted transfer box, a caged inspection lens and two iron bands.
	var f = Transform3D(Basis(Vector3.UP, PI * .5), p)
	for y in [1.08, 1.67]:
		w.mark(f, 0, y, 0, .188, .074, .188, 0)
		w.mark(f, 0, y + .025, 0, .192, .009, .192, 1)
	w.mark(f, 0, 1.375, .115, .242, .475, .145, 0)
	w.mark(f, 0, 1.405, .193, .205, .298, .022, 1)
	w.mark(f, 0, 1.405, .208, .165, .258, .014, 6)
	w.mark(f, 0, 1.458, .219, .118, .082, .011, 4)
	for x in [-.036, 0., .036]:
		w.mark(f, x, 1.458, .229, .009, .093, .011, 0)
	for y in [1.205, 1.314, 1.353]:
		w.mark(f, 0, y, .219, .121, .017, .021, 1)


func window(w, centre, normal, style):
	var f = Transform3D(Basis(Vector3.UP, atan2(normal.x, normal.z)), centre)
	for x in [-1.52, 0., 1.52]:
		for y in [-.51, .51]:
			var p = f * Vector3(x, y, 0.)
			var hit = w.trace(p + normal * .88, p - normal * .11)
			if not hit or hit.collider.name != "MidgroundCollision":
				return
			if hit.normal.dot(normal) < .995 or p.distance_to(hit.position) > .018:
				return
	transoms.append(f)
	var trim = 6 if style % 2 else 2
	w.mark(f, 0, 0, .015, 2.984, .922, .045, 0)
	for side in [-1, 1]:
		w.mark(f, 0, side * .475, .065, 3.042, .102, .138, 3)
		w.mark(f, 0, side * .423, .116, 2.96, .036, .053, 1)
		w.mark(f, side * 1.445, 0, .055, .085, .856, .122, trim)
	for i in 3:
		var bay = f.translated_local(Vector3((i - 1) * .948, 0., 0.))
		var bright = i != style % 3
		w.mark(bay, 0, 0, .041, .903, .795, .018, 4 if bright else 5)
		w.mark(bay, 0, .276, .108, .933, .036, .042, trim)
		w.mark(bay, 0, -.328, .094, .91, .047, .084, 2)
		if not bright:
			# An uneven Venetian blind and a pull cord.
			for j in 7:
				w.mark(bay, 0, .355 - j * .079, .071, .916, .061, .026, trim)
			w.mark(bay, .324, -.051, .089, .009, .642, .01, 0)
			w.mark(bay, .324, -.276, .103, .037, .056, .026, 1)
		elif (i + style) % 2:
			# Thread cones at different stages of the winding shift.
			for j in 3:
				var x = (j - 1) * .245
				var h = .176 + .082 * posmod(style + j, 3)
				w.mark(bay, x, -.303 + h * .5, .079, .119, h, .055, 6 if j == 1 else 0)
				for y in [-.298, h - .304]:
					w.mark(bay, x, y, .083, .18, .028, .063, 2)
				w.mark(bay, x, h - .275, .082, .049, .047, .041, 0)
		else:
			# The recognisable hooked profile of a treadle machine.
			w.mark(bay, 0, -.28, .08, .706, .046, .062, 0)
			w.mark(bay, .222, -.118, .08, .137, .31, .06, 0)
			w.mark(bay, -.012, .041, .08, .592, .121, .06, 0)
			w.mark(bay, -.245, -.043, .081, .117, .18, .061, 0)
			w.mark(bay, -.245, -.187, .081, .019, .15, .024, 0)
			w.mark(bay, .328, .04, .08, .052, .235, .057, 0)
			w.mark(bay, .119, .147, .081, .076, .107, .056, 2)
	for x in [-.474, .474]:
		w.mark(f, x, 0, .093, .059, .864, .114, trim)
		w.mark(f, x, 0, .152, .012, .811, .009, 1)
	if style < 2:
		w.sockets.append(f * Vector3(.45, -.48, .73))


func gutter(w, at):
	var hit = w.blocks.ground(at)
	if not hit:
		return
	for side in [-1, 1]:
		var edge = w.blocks.ground(at + Vector3.BACK * side * .57)
		if not edge or absf(edge.position.y - hit.position.y) > .035:
			return
	var f = Transform3D(Basis(Quaternion(Vector3.UP, hit.normal)), hit.position)
	drains.append(f)
	w.mark(f, 0, -.009, 0, .443, .025, 1.142, 3)
	w.mark(f, 0, .003, 0, .368, .009, 1.056, 0)
	for j in range(-6, 7):
		w.mark(f, 0, .008, j * .076, .316, .006, .027, 3)
	for side in [-1, 1]:
		w.mark(f, 0, .009, side * .488, .31, .008, .025, 1)
