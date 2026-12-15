extends RefCounted
## The station parcels office. Use the room's stock palette and its batched
## fittings. The central aisle and all four service positions stay untouched.
const INK = 0
const HIDE = 1
const BRASS = 2
const IVORY = 3
const GREEN = 4
const AMBER = 5
const OAK = 6
const SIGNAL = 7


static func dress(room):
	shell(room)
	vault(room)
	clock(room)
	racks(room)
	waiting(room)
	exit_doors(room)
	room.light(Vector3(-1.84, 2.8, .35), "ffcc8f", 2.1)
	room.light(Vector3(1.66, 2.78, 2.7), "a1d6cd", 1.7)
	room.light(Vector3(.46, 2.59, -2.44), "ffe0b9", 2.4)


# The keeper wears the same stitched bands and corner caps as the cases.
static func uniform(r, trunk, handle):
	r.box(handle, 0, .084, 0, .287, .056, .091)
	for s in [-1, 1]:
		r.box(handle, s * .117, .021, 0, .053, .141, .091)
		r.box(trunk, s * .302, .09, 0, .061, .792, .567)
		for h in [-.228, .399]:
			r.box(trunk, s * .345, h, 0, .106, .124, .574)
			r.ball(trunk, s * .354, h, .287, .029, .029, .018)
	var tag = r.box(trunk, .304, -.104, .315, .122, .181, .038, "Pearl")
	r.box(tag, 0, .035, .551, .68, .104, .21)
	r.box(tag, 0, -.157, .551, .45, .105, .21)
	r.cues.append(func(): tag.rotation.z = -.186 + sin(r.age * 4.) * .117 + r.lift * .21)


static func casework(r, parent, j):
	# Tall cabin bag, long steamer trunk and short music case.
	var width = [.439, .69, .567][j]
	var height = [.524, .381, .413][j]
	var y = height * .5 - .243
	r.box(parent, 0, y, 0, width, height, .334, "Pearl")
	r.box(parent, 0, y + height * .22, 0, width + .01, .021, .342)
	r.box(parent, 0, y, .179, .07, .079, .024)
	r.box(parent, 0, y, .194, .032, .044, .014, "Pearl")
	r.box(parent, 0, y + height * .5 + .065, 0, .196, .029, .057)
	for s in [-1, 1]:
		r.box(parent, s * .084, y + height * .5 + .027, 0, .025, .076, .053)
		r.box(parent, s * width * .341, y, 0, .042, height + .014, .351)
		for h in [-1, 1]:
			r.box(
				parent, s * (width * .5 - .034), y + (height * .5 - .035) * h, 0, .076, .081, .345
			)


static func shell(r):
	r.guard(Vector3(0, -.25, 0), Vector3(7.6, .25, 9.4))
	r.block(0, -.14, 0, 7.6, .25, 9.4, INK)
	# Green and ivory terrazzo with a brass ticket-punch edge.
	for x in 14:
		for z in 18:
			var outer = x in [0, 13] or z in [0, 17]
			var shade = GREEN if outer else (IVORY if (x + z) % 2 else OAK)
			r.block((x - 6.5) * .53, -.009, (z - 8.5) * .51, .525, .018, .505, shade)
	for s in [-1, 1]:
		r.block(1.33 * s, .002, 0, .034, .003, 9., BRASS)
		for i in range(-8, 9):
			r.block(1.33 * s, .005, i * .51, .112, .004, .112, GREEN, PI * .25)
			r.block(1.33 * s, .008, i * .51, .049, .003, .049, BRASS, PI * .25)
		r.guard(Vector3(0, 0, 4.65 * s), Vector3(7.6, 5.4, .18))
		r.guard(Vector3(3.72 * s, 0, 0), Vector3(.32, 3.7, 9.4))
		r.block(0, 2.7, 4.65 * s, 7.6, 5.4, .18, GREEN)
		r.block(3.8 * s, 1.86, 0, .18, 3.72, 9.4, IVORY)
		r.block(3.675 * s, .56, 0, .103, 1.12, 9.37, GREEN)
		for y in [.123, 1.11, 3.02, 3.41]:
			r.block(3.64 * s, y, 0, .139, .129, 9.36, OAK)
			r.block(3.56 * s, y, 0, .031, .033, 9.36, BRASS)
		for i in 6:
			var z = (i - 2.5) * 1.76
			r.block(3.621 * s, 1.82, z, .19, 3.62, .153, GREEN)
			for side in [-1, 1]:
				r.block(3.515 * s, 1.77, z + side * .057, .018, 3.46, .019, BRASS)
			r.block(3.583 * s, 3.19, z, .288, .298, .375, OAK)
			r.block(3.537 * s, 3.329, z, .411, .064, .443, BRASS)


# The room's normal block helper turns around Y. Vault ribs and dial
# indices need the same instancing with a roll in the plane of the end wall.
static func roll(r, at, size, angle, color):
	if not r.lots.has(color):
		r.lots[color] = []
	r.lots[color].append(Transform3D(Basis(Vector3.BACK, angle).scaled_local(size), at))


static func vault(r):
	# Six bowed girders riveted over an elliptical barrel ceiling.
	var prev = Vector3(-3.72, 3.45, 0)
	for i in 20:
		var angle = (i + 1) * PI / 20.
		var here = Vector3(-3.72 * cos(angle), 3.45 + 1.63 * sin(angle), 0)
		var span = here - prev
		var mid = here.lerp(prev, .5)
		var tilt = atan2(span.y, span.x)
		var strip = span.length() + .037
		roll(r, mid, Vector3(strip, .102, 9.29), tilt, GREEN)
		roll(r, mid + Vector3.DOWN * .071, Vector3(.023, .041, 9.28), tilt, BRASS)
		for j in 6:
			var pos = mid + Vector3(0, -.135, (j - 2.5) * 1.76)
			roll(r, pos, Vector3(strip, .176, .139), tilt, OAK)
			roll(r, pos + Vector3.DOWN * .093, Vector3(strip, .042, .167), tilt, BRASS)
		prev = here
	for z in [-.88, 2.64]:
		r.block(0, 4.31, z, .049, 1.32, .049, BRASS)
		for tier in [
			[3.743, 1.191, .11], [3.608, .941, .174], [3.467, .659, .137], [3.372, .418, .056]
		]:
			r.block(
				0,
				tier[0],
				z,
				tier[1],
				tier[2],
				tier[1],
				AMBER if tier[0] < 3.7 else GREEN,
				PI * .25
			)
			r.block(
				0, tier[0] - tier[2] * .5, z, tier[1] + .084, .038, tier[1] + .084, BRASS, PI * .25
			)


static func clock(r):
	# Winged clock and two glazed claim windows above the parcel counter.
	for s in [-1, 1]:
		for j in 5:
			r.block(
				(1.99 - .078 * j) * s, 3.947 - j * .136, -4.407, 2.73 - .156 * j, .075, .135, BRASS
			)
			r.block((3.38 - .156 * j) * s, 3.947 - j * .136, -4.323, .177, .076, .081, AMBER)
		r.block(.864 * s, 1.786, -4.238, .16, 2.53, .581, OAK)
		r.block(.864 * s, 1.736, -3.93, .053, 2.46, .063, BRASS)
		for j in 5:
			r.block(s * (.219 + j * .112), 1.84, -4.176, .034, 1.446, .04, BRASS)
		r.block(.527 * s, 1.84, -4.29, .681, 1.474, .054, INK)
	r.block(0, 2.858, -4.048, 3.755, .585, .428, OAK)
	r.block(0, 2.858, -3.813, 3.55, .479, .073, INK)
	for y in [2.59, 3.133]:
		r.block(0, y, -3.78, 3.83, .047, .104, BRASS)
	r.signboard(r.card[0], Vector3(0, 2.849, -3.746), 3.188)
	var centre = Vector3(0, 3.909, -4.274)
	for i in 12:
		var angle = i * PI / 12.
		roll(r, centre, Vector3(1.487, .197, .309), angle, INK)
		roll(r, centre + Vector3.BACK * .168, Vector3(1.39, .184, .076), angle, BRASS)
		roll(r, centre + Vector3.BACK * .222, Vector3(1.23, .163, .056), angle, IVORY)
	for i in 60:
		var angle = i * TAU / 60.
		var pos = centre + Vector3.UP.rotated(Vector3.BACK, angle) * .532 + Vector3.BACK * .267
		roll(
			r,
			pos,
			Vector3(.035 if i % 5 == 0 else .013, .114 if i % 5 == 0 else .043, .022),
			angle,
			INK
		)
	var hands = []
	for length in [.326, .465]:
		var hand = Node3D.new()
		hand.name = "HourHand" if hands.is_empty() else "MinuteHand"
		r.add_child(hand)
		hand.position = centre + Vector3.BACK * (.302 + .037 * hands.size())
		r.box(hand, 0, length * .4, 0, .041, length, .027)
		hands.append(hand)
	r.ball(r, 0, centre.y, centre.z + .373, .113, .113, .061, "Gold")
	r.cues.append(
		func():
			# The sky holds its composition indoors. Follow the neighbourhood
			# timetable just like the commuters and their trains.
			var demo = r.conductor.demo
			var minute = demo.preview_clock.minute_of_day() + demo.errands.shifts.elapsed * .5
			hands[0].rotation.z = -TAU * minute / 720.
			hands[1].rotation.z = -TAU * minute / 60.
	)


static func racks(r):
	for s in [-1, 1]:
		var centre = 2.34 * s
		r.guard(Vector3(centre, 0, -4.112), Vector3(2.448, 3.11, .837))
		r.block(centre, 1.53, -4.472, 2.45, 3.06, .141, INK)
		for j in 4:
			var post = centre + (j - 1.5) * .778
			r.block(post, 1.53, -3.766, .067, 3.051, .097, OAK)
			r.block(post, 1.53, -3.706, .024, 3.051, .032, BRASS)
		for row in 6:
			var y = row * .56 + .18
			r.block(centre, y, -4.103, 2.443, .068, .785, HIDE)
			r.block(centre, y, -3.692, 2.446, .027, .04, BRASS)
			if row == 5:
				continue
			for col in 3:
				var id = row * 3 + col + (15 if s > 0 else 0)
				if id in [4, 11, 20, 27]:
					continue
				suitcase(r, centre + (col - 1) * .778, y + .034, id)


static func suitcase(r, x, y, id):
	var h = .278 + .033 * (id % 5)
	var trim = IVORY if id % 4 == 0 else BRASS
	r.block(x, y + h * .5, -4.027, .666, h, .397, [HIDE, GREEN, OAK, INK, HIDE][id % 5])
	r.block(x, y + h * .68, -3.819, .663, .018, .028, INK)
	for s in [-1, 1]:
		r.block(x + s * .215, y + h * .5, -4.026, .041, h + .013, .45, trim)
		r.block(x + s * .215, y + h * .68, -3.793, .074, .069, .019, BRASS)
		r.block(x + s * .089, y + h + .023, -4.031, .017, .061, .046, INK)
		for level in [.04, h - .04]:
			r.block(x + s * .296, y + level, -3.819, .071, .066, .035, BRASS)
	r.block(x, y + h + .05, -4.031, .19, .029, .044, INK)
	r.block(x + .091, y + h * .416, -3.798, .129, .101, .019, IVORY)
	r.block(x + .091, y + h * .416, -3.784, .073, .012, .008, INK)


static func waiting(r):
	# Fluted oak bench, divided with three brass arm rests. Keep it on
	# the fourth wall, clear of the Pier 5 service counter to its left.
	r.guard(Vector3(3.242, 0, 1.681), Vector3(.72, 1.094, 2.869))
	for j in 6:
		r.block(2.946 + .104 * j, .456, 1.681, .091, .069, 2.87, HIDE)
		r.block(3.494, .558 + j * .098, 1.681, .082, .084, 2.87, HIDE)
	for z in [.306, 1.681, 3.056]:
		for x in [2.989, 3.445]:
			r.block(x, .307, z, .083, .631, .084, OAK)
			r.block(x, .05, z, .145, .093, .13, BRASS)
		r.block(3.214, .651, z, .61, .078, .092, BRASS)
		r.block(3.479, .847, z, .102, .568, .102, OAK)
		r.block(3.479, 1.154, z, .116, .057, .117, BRASS)
	for y in [1.286, 2.858]:
		r.block(3.437, y, 1.681, .141, .083, 3.364, BRASS)
	r.block(3.5, 2.074, 1.681, .152, 1.569, 3.316, GREEN)
	r.block(3.41, 2.074, 1.681, .039, 1.406, 3.17, INK)
	r.signboard("FERRY   EXPRESS", Vector3(3.33, 2.567, 1.681), 2.46, -PI * .5)
	for i in 3:
		var z = .534 + i * 1.147
		r.signboard(r.items[i].to_upper(), Vector3(3.326, 1.565, z), .744, -PI * .5)
		r.block(3.344, 1.844, z, .044, .173, .166, BRASS)
		r.block(3.31, 1.844, z, .047, .113, .118, SIGNAL)
	# The line and timetable are in relief behind a miniature trolley.
	r.block(3.346, 1.843, 1.681, .026, .037, 2.47, BRASS)
	r.block(3.27, 2.004, 1.681, .21, .042, 3.032, OAK)
	r.block(3.154, 2.024, 1.681, .043, .036, 3.087, BRASS)
	var tram = Node3D.new()
	tram.name = "FerryExpress"
	tram.position = Vector3(3.244, 2.035, .534)
	r.add_child(tram)
	r.box(tram, 0, .157, 0, .155, .193, .508, "Gold")
	r.box(tram, 0, .267, 0, .209, .039, .549)
	for j in 4:
		r.box(tram, -.081, .178, (j - 1.5) * .117, .018, .084, .091, "Pearl")
	for side in [-1, 1]:
		r.ball(tram, -.064, .063, .16 * side, .067, .122, .122, "Black")
	# The centre station gets a stop in *both* directions. The running
	# positions derive from the hall's own clock, so pausing stays stable.
	r.cues.append(
		func():
			var t = fposmod(r.age * .4, 4.)
			var way = [0, 1, 2, 1, 0]
			var leg = floori(t)
			var step = lerpf(way[leg], way[leg + 1], smoothstep(.3, 1., t - leg))
			tram.position = Vector3(3.244, 2.035, .534 + 1.147 * step)
	)
	for z in [-2.74, 0., 2.74]:
		r.block(-3.566, 2.124, z, .136, 1.72, 1.834, OAK)
		for j in range(-2, 3):
			var pane = z + j * .336
			r.block(-3.478, 2.111, pane, .038, 1.526, .308, GREEN)
			r.block(-3.447, 2.564, pane, .036, .56, .283, AMBER)
			r.block(-3.442, 2.239, pane, .032, .045, .31, BRASS)
			for k in 7:
				r.block(-3.424, 1.427 + .116 * k, pane, .056, .044, .311, HIDE)
		r.block(-3.454, 1.271, z, .412, .068, 1.92, BRASS)


static func exit_doors(r):
	r.block(0, 1.387, 4.459, 2.04, 2.774, .212, OAK)
	for s in [-1, 1]:
		r.block(s * .492, 1.353, 4.319, .937, 2.629, .104, GREEN)
		r.block(s * .492, 1.789, 4.224, .763, 1.44, .092, BRASS)
		for j in [-1, 1]:
			r.block(s * .492 + .169 * j, 1.789, 4.161, .313, 1.323, .042, AMBER)
		r.block(s * .499, .122, 4.244, .907, .193, .036, BRASS)
		r.block(s * .175, .874, 4.153, .066, .589, .083, BRASS)
		r.block(s * 1.171, 1.522, 4.369, .27, 3.044, .33, HIDE)
		r.block(s * 1.171, 1.538, 4.184, .117, 2.91, .058, BRASS)
		for i in 4:
			for j in 5:
				var x = s * (1.625 + i * .539)
				var y = .424 + j * .518
				r.block(x, y, 4.432, .495, .476, .285, INK)
				r.block(x, y, 4.256, .431, .42, .062, GREEN if j % 2 else HIDE)
				r.block(x, y + .079, 4.201, .26, .121, .048, BRASS)
				r.block(x, y + .08, 4.17, .217, .083, .022, IVORY)
				r.block(x, y - .064, 4.172, .14, .051, .103, BRASS)
	r.guard(Vector3(0, 0, 4.374), Vector3(7.44, 3.14, .457))
	r.block(0, 2.944, 4.274, 2.856, .436, .228, INK)
	for y in [2.736, 3.155]:
		r.block(0, y, 4.143, 2.91, .054, .063, BRASS)
	r.signboard("TO   STREET", Vector3(0, 2.94, 4.132), 2.08, PI)
