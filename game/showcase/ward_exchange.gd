extends RefCounted
## The east return of Vantry Arcade. Coordinates are in the ward's frame.
## Give the pawnshop clock, post and telephone the same street time and
## errand destinations as the rest of the city.
const CLOCK = Vector3(37.5, -.02, 44.5)
const INK = 0
const GOLD = 1
const WALNUT = 2
const STONE = 3
const GLASS = 4
const CREAM = 5
const GREEN = 6
var dials = []
var minute = -1
var pendulum
var arrivals = []


func install(w):
	var b = w.blocks
	# The sidewalk outside the pawnshop already covers z=44.12 to 58.
	for i in 12:
		var at = Vector3(28.03, -.02, 30.32 + i * 1.20)
		var foot = Transform3D(Basis(Vector3.UP, PI * .5), at)
		w.mark(foot, 0, -.008, 0, 1.188, .038, 2.386, STONE)
		w.mark(foot, 0, .004, 1.19, 1.194, .043, .14, CREAM)
		w.mark(foot, 0, .015, 1.04, 1.19, .007, .042, GOLD)
		if i % 5 == 0:
			w.mark(foot, 0, .012, .64, .51, .015, .33, INK)
			for k in 6:
				w.mark(foot, k * .078 - .195, .021, .64, .015, .009, .316, GOLD)
	# Stop at the return of the masonry. Keep the crossing and the
	# projection of the existing pawn blade clear.
	for i in 3:
		cases(w, i)
	# The last bay ends at the arcade's north return. Wrap the exposed end
	# with a narrow fluted pier and a porcelain fan under the roof glass.
	var corner = Transform3D(Basis(Vector3.UP, PI * .5), Vector3(26.835, 0, 29.29))
	w.mark(corner, 0, 1.69, .051, 1.24, 3.38, .124, INK)
	for i in range(-3, 4):
		w.mark(corner, i * .144, 1.219, .14, .065, 2.172, .078, GOLD)
		var fan = corner * Transform3D(Basis(Vector3.BACK, i * .211), Vector3(0, 2.33, .159))
		w.mark(fan, 0, .478, 0, .053, .77, .052, GLASS if i % 2 else GOLD)
	for y in [.162, 2.33, 3.285]:
		w.mark(corner, 0, y, .17, 1.255, .139, .264, STONE)
	for z in [32.12, 40.68, 47.21, 54.86]:
		standard(w, Vector3(29.14, -.006, z), PI * .5)
	for z in [35.2, 45.43, 55.96]:
		bed(w, Vector3(29.11, -.012, z), PI * .5)
	for pos in [Vector3(28.03, 0, 44.), Vector3(34.36, 0, 43.36), Vector3(40.66, 0, 43.36)]:
		arrivals.append(b.routes.size())
		b.routes.append([pos, Vector3.BACK])
	var foot = Transform3D(Basis(Vector3.UP, -PI * .5), CLOCK)
	for x in [-9., 0., 9.]:
		for z in [-1.1, 0., 1.1]:
			var a = foot * Vector3(x, 0, z)
			var hit = b.ground(a)
			if (
				not hit
				or absf(hit.position.y - a.y) > .04
				or w.trace(a + Vector3.UP * .07, a + Vector3.UP * 3.1)
			):
				return
	promenade(w, foot)
	clock_case(w, foot)


func standard(w, p, yaw):
	var b = w.blocks
	if not b.crook:
		return
	var f = Transform3D(Basis(Vector3.UP, yaw), p)
	b.stock(b.crook, f)
	b.posts.append(p)
	b.tall_fittings.append(p)
	w.sockets.append(f * Vector3(0, 3.68, .84))
	w.service.guard(w, f, Vector3(.21, 2.45, .21))


func bed(w, p, yaw):
	if not w.blocks.green:
		return
	var f = Transform3D(Basis(Vector3.UP, yaw), p)
	w.blocks.planter(f, roundi(p.z))
	w.service.guard(w, f, Vector3(1.5, .41, .58))


func signboard(w, f, text, width):
	var label = w.row.title(w, text, Vector3.ZERO, width)
	label.transform = f
	label.modulate = Color("ffdfa1")
	label.visibility_range_end = 42.
	label.outline_size = 4
	label.double_sided = false
	return label


func cases(w, i):
	var f = Transform3D(Basis(Vector3.UP, PI * .5), Vector3(26.835, 0, 44.19 - 2.38 - i * 4.76))
	var finish = [WALNUT, GREEN, INK][i]
	w.mark(f, 0, 1.692, .022, 4.75, 3.395, .08, finish)
	w.mark(f, 0, 1.68, .071, 4.54, 1.94, .025, INK)
	for side in [-1, 1]:
		for y in [.37, 1.61, 2.89]:
			w.mark(f, side * 2.29, y, .121, .1, 1.26, .15, GOLD)
		w.mark(f, side * 2.28, 1.54, .21, .045, 2.24, .036, CREAM)
		for j in 2:
			var x = side * (.55 + j * 1.12)
			w.mark(f, x, .364, .1, 1.024, .432, .04, GOLD)
			w.mark(f, x, .364, .129, .979, .39, .031, finish)
			w.mark(f, x, 2.388, .141, 1.047, .306, .043, GLASS if j == i % 2 else CREAM)
			for t in 3:
				w.mark(f, x + (t - 1) * .26, 2.388, .174, .014, .31, .026, INK)
	for y in [.08, .66, 2.102, 2.709, 3.276, 3.39]:
		w.mark(f, 0, y, .149, 4.76, .075, .219, GOLD if y == 2.102 or y == 3.276 else INK)
	w.mark(f, 0, .789, .235, 4.55, .13, .44, CREAM)
	signboard(
		w,
		f.translated_local(Vector3(0, 2.977, .089)),
		["RADIO   SERVICE", "OTIS   &   SON", "PHOTO   SUPPLIES"][i],
		3.84
	)
	w.sockets.append(f * Vector3(0, 2.47, 1.08))
	for j in 3:
		var unit = f.translated_local(Vector3((j - 1) * 1.418, .86, .112))
		match i:
			0:
				# Graduated cathedral radio cases, brass grille and a tuning scale.
				var rise = .65 if j != 1 else .817
				w.mark(unit, 0, rise * .5, .079, .819, rise, .16, WALNUT)
				for k in 6:
					w.mark(unit, 0, rise + k * .041, .076, .814 - k * k * .016, .044, .16, WALNUT)
				w.mark(unit, 0, rise * .76, .173, .607, rise * .707, .031, GOLD)
				for k in range(-3, 4):
					w.mark(
						unit, k * .081, rise * .76, .198, .047, rise * .61 - .014 * k * k, .031, INK
					)
				w.mark(unit, 0, .157, .187, .268, .074, .037, GLASS)
				for s in [-1, 1]:
					w.mark(unit, s * .262, .157, .197, .075, .075, .065, GOLD)
			1:
				# Coloured glass show jars on stepped plinths.
				for k in range(-1, 2):
					var h = .47 + .29 * cos(j * 1.83 + k * 2.)
					var x = k * .36
					w.mark(unit, x, .059, .115, .332, .106, .284, CREAM)
					w.mark(unit, x, .12 + h * .5, .11, .291, h, .22, GREEN if k != 0 else WALNUT)
					w.mark(unit, x, .131 + h, .11, .162, .136, .115, GOLD)
					w.mark(unit, x, .21 + h, .11, .235, .053, .172, CREAM)
					w.mark(unit, x, .121 + h * .53, .229, .231, .104, .014, CREAM)
					w.mark(unit, x - .095, .12 + h * .82, .229, .026, h * .226, .014, GLASS)
			2:
				# A folding camera in front of a scalloped contact strip.
				for k in range(-2, 3):
					w.mark(unit, k * .23, .967, .02, .189, .246, .02, CREAM)
					w.mark(unit, k * .23, .982, .04, .131, .164, .012, STONE)
				w.mark(unit, 0, .333, .086, .861, .638, .147, WALNUT)
				for k in 5:
					w.mark(
						unit,
						0,
						.337,
						.174 + .036 * k,
						.633 - .054 * k,
						.537 - .041 * k,
						.035,
						INK if k % 2 == 0 else GOLD
					)
				for k in 4:
					var rim = (
						unit
						* Transform3D(Basis(Vector3.BACK, k * PI * .25), Vector3(0, .334, .354))
					)
					w.mark(rim, 0, 0, 0, .263, .108, .055, GOLD)
				w.mark(unit, 0, .334, .393, .143, .143, .027, INK)
				w.mark(unit, -.043, .378, .416, .036, .031, .008, GLASS)
	for k in [-1., 1.]:
		w.mark(f, k * .72, 1.47, .402, .047, 1.248, .061, GOLD)


func promenade(w, f):
	# The island ends short of the news booth at (38,58). A brass line
	# scores the three crossings, with a 3 m clear approach from the gate.
	for i in range(-10, 11):
		var length = 1.69 if abs(i) < 10 else 1.31
		for side in [-1., 1.]:
			w.mark(f, i, -.011, side * length * .5, .986, .047, length - .019, STONE)
			w.mark(f, i, .005, side * length, .987, .051, .13, CREAM)
			w.mark(f, i, .017, side * (length - .18), .977, .011, .047, GOLD)
		if abs(i) < 3:
			var lozenge = f * Transform3D(Basis(Vector3.UP, PI * .25), Vector3(i, .015, 0))
			w.mark(lozenge, 0, 0, 0, .68, .009, .68, INK)
			w.mark(lozenge, 0, .006, 0, .58, .009, .58, GOLD)
	for side in [-1., 1.]:
		standard(w, f * Vector3(3.63 * side, .021, 0), side * PI * .5)
		bed(w, f * Vector3(8.65 * side, .018, 0), PI * .5)
		var bench = f.translated_local(Vector3(5.96 * side, .015, 0))
		w.service.guard(w, bench, Vector3(1.94, .85, .76))
		for s in [-1., 1.]:
			w.mark(bench, .769 * s, .276, 0, .086, .531, .763, INK)
			w.mark(bench, .769 * s, .64, 0, .084, .62, .088, GOLD)
			for i in 3:
				w.mark(bench, 0, .445, s * (.107 + i * .128), 2.048, .076, .11, WALNUT)
		for y in [.666, .815, .953]:
			w.mark(bench, 0, y, 0, 2.04, .102, .084, WALNUT)
	# Lamp trails lead between the island and the arcade.
	for i in 2:
		var line = f.translated_local(Vector3(-2.05 + i * 4.1, 0, 0))
		w.mark(line, 0, 2.25, 0, .122, 4.5, .122, INK)
		w.mark(line, 0, 4.38, 0, .176, .49, .17, GOLD)
		w.service.guard(w, line, Vector3(.145, 2.51, .145))
		var last = line * Vector3(0, 4.54, 0)
		for j in range(1, 17):
			var t = j / 16.
			var here = line * Vector3(0, 4.54 - 1.1 * t - .64 * sin(t * PI), 10.72 * t)
			var gap = here - last
			var cord = Transform3D(
				Basis(Quaternion(Vector3.BACK, gap.normalized())), (last + here) * .5
			)
			w.mark(cord, 0, 0, 0, .021, .021, gap.length() + .009, INK)
			if j < 16:
				w.mark(cord, 0, -.058, 0, .048, .093, .048, INK)
				w.mark(cord, 0, -.158, 0, .117, .129, .116, GLASS)
			last = here


func clock_case(w, f):
	# Deep timber housing, inset pendulum, twin faces and a fluted copper crown.
	w.service.guard(w, f, Vector3(1.23, 3.16, .77))
	for y in [.188, .447, 1.987, 2.395, 4.39]:
		w.mark(f, 0, y, 0, 1.37, .115, .887, GOLD)
		w.mark(f, 0, y + .069, 0, 1.419, .051, .93, INK)
	w.mark(f, 0, 1.137, 0, 1.238, 2.241, .659, GREEN)
	for i in 8:
		w.mark(
			f,
			0,
			4.471 + i * .083,
			0,
			2.14 - .235 * i,
			.106,
			1.06 - i * .106,
			GOLD if i % 3 == 0 else GREEN
		)
	w.mark(f, 0, 5.198, 0, .178, .292, .178, GLASS)
	w.mark(f, 0, 5.38, 0, .23, .091, .23, GOLD)
	for side in [-1., 1.]:
		var mount = f.translated_local(Vector3(side * 1.316, 0, 0))
		var phone = side < 0
		w.mark(mount, 0, .67, 0, .196 if phone else .097, 1.16, .122, INK)
		w.blocks.castings.fit(w, mount, "callbox" if phone else "mailbox")
		w.blocks.tall_fittings.append(mount.origin)
		w.service.guard(w, mount, Vector3(.41 if phone else .51, 1.68 if phone else 1.42, .32))
		w.mark(mount, 0, 2.181, 0, 1.301, .43, .32, GREEN)
		w.mark(mount, 0, 2.426, 0, 1.388, .064, .45, GOLD)
		for flip in [0., PI]:
			var words = (
				mount * Transform3D(Basis(Vector3.UP, flip), Vector3(0, 2.18, .18 * cos(flip)))
			)
			signboard(w, words, "MUSIC" if phone else "POST", 1.1)
		var face = (
			f * Transform3D(Basis(Vector3.UP, 0. if side > 0 else PI), Vector3(0, 0, .34 * side))
		)
		w.mark(face, 0, 1.233, 0, .643, 1.39, .04, INK)
		for x in [-.49, -.388, .388, .49]:
			w.mark(face, x, 1.23, .023, .04, 1.58, .059, GOLD)
		w.sockets.append(face * Vector3(0, 2.805, 1.422))
		var dial = face.translated_local(Vector3(0, 3.422, .015))
		for i in 6:
			var rim = dial * Transform3D(Basis(Vector3.BACK, i * PI / 6.), Vector3.ZERO)
			w.mark(rim, 0, 0, -.355, 1.929, .532, .775, INK)
			w.mark(rim, 0, 0, .079, 1.834, .501, .095, GOLD)
			w.mark(rim, 0, 0, .144, 1.647, .454, .051, CREAM)
			for j in [-1, 1]:
				w.mark(rim, 0, j * .695, .181, .048, .20 if i % 3 == 0 else .121, .022, INK)
		var hand = []
		for h in [.435, .649]:
			var pivot = Node3D.new()
			w.add_child(pivot)
			pivot.transform = dial.translated_local(Vector3(0, 0, .214 + .028 * hand.size()))
			w.row.box(pivot, 0, h * .42, 0, .059, h, .031)
			hand.append(pivot)
		dials.append(hand)
		w.mark(dial, 0, 0, .284, .141, .142, .05, GOLD)
	pendulum = Node3D.new()
	w.add_child(pendulum)
	pendulum.transform = f.translated_local(Vector3(0, 1.842, 0))
	for s in [-1, 1]:
		w.row.box(pendulum, 0, -.473, s * .395, .041, .943, .043, "Gold")
		w.row.ball(pendulum, 0, -.94, s * .396, .324, .324, .071, "Gold")


func animate(w, p):
	if not pendulum:
		return
	var close = p.distance_squared_to(CLOCK) < 54. * 54.
	pendulum.visible = close
	var demo = w.row.conductor.demo
	if close:
		var time = demo.neighbourhood_seconds() if demo.has_method("neighbourhood_seconds") else -1.
		pendulum.rotation.z = sin((time if time >= 0. else w.row.age) * PI) * .183
	var clock = (
		demo.public_minute() if demo.has_method("public_minute") else demo.preview_clock.minute_of_day()
	)
	for pair in dials:
		if pair[0].visible != close:
			for hand in pair:
				hand.visible = close
		if minute != clock:
			pair[0].rotation.z = -clock * TAU / 720.
			pair[1].rotation.z = -clock * TAU / 60.
	minute = clock
