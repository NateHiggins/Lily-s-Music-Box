extends RefCounted
## Two surveyed public entrances on the approaches to Eastern Plaza.
## All other ward addresses still lead to their own private rooms.
const IRON = 0
const GOLD = 1
const TIMBER = 2
const STONE = 3
const LIGHT = 4
const IVORY = 5
const JADE = 6
const TURQUOISE = 7


static func install(w):
	front(w, Transform3D(Basis(Vector3.UP, PI), Vector3(84.64, -.02, 30.18)), true)
	front(w, Transform3D(Basis.IDENTITY, Vector3(117.5, -.02, -21.75)), false)
	w.flush(79.)


static func title(w, f, words, pos, width, colour = "ffe4ad"):
	var label = w.row.title(w, words, f * pos, width)
	label.rotation.y = f.basis.get_euler().y
	label.modulate = Color(colour)
	label.visibility_range_end = 49.
	return label


static func front(w, f, leaves):
	# Test the actual wall and both landing points, like other addresses.
	var point = f * Vector3(0, 1.42, 0)
	var wall = w.trace(point + f.basis.z * .69, point - f.basis.z * .37)
	if not wall or wall.normal.dot(f.basis.z) < .96:
		return
	var site = w.calls.offer(w, f, 62 if leaves else 83, 811 if leaves else 812)
	if not site:
		return
	# The entrance guard extends to .449 m. Aim the visibility test
	# just outside its face so the door never hides its own directions.
	site.sign_depth = .54
	site.address = "EL 1" if leaves else "EL 2"
	site.hall = "conservatory" if leaves else "luggage"
	site.title = "THE CONSERVATORY" if leaves else "LEFT LUGGAGE"
	site.kind = 0 if leaves else 11
	var colour = JADE if leaves else TIMBER
	var bays = [1, 2, 3] if leaves else [-2, -1, 1, 2]
	for n in bays:
		var side = f.translated_local(Vector3(n * 2.57, 0, 0))
		w.preserved.append(side.origin)
		window(w, side, leaves, n)
	w.preserved.append(f.origin)
	var box = f.translated_local(Vector3(3.855 if leaves else 0., 0, 0))
	var length = 10.28 if leaves else 12.85
	for trim in [
		[.145, .29, .39, IRON],
		[.313, .06, .41, GOLD],
		[2.761, .14, .457, GOLD],
		[3.12, .62, .33, colour],
		[3.43, .04, .46, GOLD],
		[3.543, .18, .561, IRON],
		[3.65, .06, .598, GOLD]
	]:
		w.mark(box, 0, trim[0], trim[2] * .46, length + .16, trim[1], trim[2], trim[3])
	w.service.guard(w, box.translated_local(Vector3(0, 0, .224)), Vector3(length + .18, 2.81, .45))
	title(w, box, site.title, Vector3(0, 3.121, .378), 6.72)
	for sign in [-1, 1]:
		for i in 5:
			var bead = (
				box
				* Transform3D(
					Basis(Vector3.BACK, PI * .25), Vector3((3.32 + .298 * i) * sign, 3.136, .395)
				)
			)
			w.mark(bead, 0, 0, 0, .131, .131, .058, LIGHT if i == 2 else GOLD)
		w.sockets.append(box * Vector3(sign * 3.11, 2.43, 1.87))
	for s in [-1, 1]:
		for j in 2:
			w.mark(f, s * (1.04 + .177 * j), 1.483, .219, .147, 2.65, .43, GOLD if j == 0 else IRON)
		w.mark(f, s * .485, 1.244, .115, .96, 2.41, .214, colour)
		w.mark(f, s * .485, 1.551, .231, .83, 1.29, .054, GOLD)
		w.mark(f, s * .485, 1.55, .274, .757, 1.18, .052, IRON)
		for k in 3:
			w.mark(f, s * .485, .446 + k * .149, .242, .737, .072, .06, GOLD)
		w.mark(f, s * .14, 1.12, .381, .058, .471, .065, GOLD)
		w.mark(f, s * 1.064, 1.31, .442, .062, 2.32, .037, TURQUOISE)
		for y in [1.371, 1.991]:
			w.mark(f, s * .487, y, .306, .626, .016, .017, GOLD)
		title(
			w,
			f,
			"OPEN" if s < 0 else ("BULBS" if leaves else "BAGS"),
			Vector3(s * .5, 1.68, .319),
			.641
		)
	w.mark(f, 0, 2.47, .254, 1.97, .369, .134, IRON)
	site.sign = title(w, f, "OPEN   •   " + site.address, Vector3(0, 2.486, .346), 1.86, "a0ffea")
	# Pitch the canvas under the fascia so its edge clears the shop name.
	var awning = f * Transform3D(Basis(Vector3.RIGHT, .306), Vector3(0, 2.724, .283))
	for i in range(-5, 6):
		var stripe = colour if i % 2 == 0 else IVORY
		w.mark(awning, i * .231, 0, .548, .228, .094, 1.101, stripe)
		w.mark(f, i * .231, 2.327, 1.324, .228, .181, .065, stripe)
	for i in range(-2, 3):
		w.mark(awning, .42 * i, -.074, .83, .076, .097, .086, LIGHT)
	# Flush mosaic apron and inlaid porter's stripes point down the lane.
	for row in 4:
		for i in range(-3, 4):
			w.mark(
				f,
				i * .364,
				.014,
				.656 + row * .352,
				.354,
				.022,
				.342,
				IVORY if (i + row) % 2 else colour
			)
	projecting(w, f, leaves)


static func window(w, f, leaves, n):
	var colour = JADE if leaves else TIMBER
	w.mark(f, 0, 1.49, .051, 2.587, 2.75, .206, colour)
	w.mark(f, 0, 1.644, .16, 2.354, 1.963, .092, IRON)
	for s in [-1, 1]:
		w.mark(f, s * 1.186, 1.504, .204, .096, 2.48, .217, GOLD)
		w.mark(f, s * 1.258, 1.504, .206, .051, 2.51, .23, IRON)
	for y in [.678, 2.58]:
		w.mark(f, 0, y, .24, 2.45, .094, .328, GOLD)
	for j in range(-4, 5):
		w.mark(f, j * .251, 2.404, .222, .21, .216, .042, LIGHT if (j + n) % 3 else colour)
	w.mark(f, 0, 2.264, .24, 2.33, .062, .281, GOLD)
	for i in range(-1, 2):
		var x = i * .67
		if leaves:
			w.mark(f, x, .837, .32, .379, .222, .194, TIMBER)
			w.mark(f, x, .968, .306, .412, .079, .249, GOLD)
			for k in range(-2, 3):
				var stem = f * Transform3D(Basis(Vector3.BACK, k * .258), Vector3(x, 1., .296))
				var h = .697 + .085 * ((i + k + n) % 5)
				w.mark(stem, 0, h * .5, 0, .023, h, .034, GOLD)
				w.mark(stem, 0, h * .61, 0, .091, h * .64, .069, JADE)
				if k % 2 == 0:
					var rose = stem * Transform3D(Basis(Vector3.BACK, PI * .25), Vector3(0, h, 0))
					w.mark(rose, 0, 0, 0, .14, .14, .067, LIGHT if (i + n) % 2 else IVORY)
		else:
			for k in 1 + (i + n + 1) % 3:
				var y = .91 + .377 * k
				w.mark(f, x, y, .29, .623, .348, .198, IVORY if (i + k + n) % 2 else TIMBER)
				for end in [-.19, .19]:
					w.mark(f, x + end, y, .326, .051, .36, .167, GOLD)
				w.mark(f, x, y + .211, .317, .15, .061, .079, GOLD)
				w.mark(f, x, y, .401, .109, .071, .022, IRON)
	for x in [-.342, .342]:
		w.mark(f, x, 1.48, .419, .034, 1.52, .041, GOLD)
	title(
		w,
		f,
		["IRIS", "MARIGOLD", "MOONFLOWER"][n - 1] if leaves else "PARCELS   •   CHECKS",
		Vector3(0, .485, .181),
		1.66
	)


static func projecting(w, f, leaves):
	var blade = f * Transform3D(Basis(Vector3.UP, PI * .5), Vector3(-1.078 if leaves else 5.014, 3.016, 1.105))
	w.mark(blade, 0, .724, 0, 2.194, .065, .078, IRON)
	for x in [-.62, .62]:
		w.mark(blade, x, .583, 0, .043, .291, .046, GOLD)
	w.mark(blade, 0, 0, 0, 1.838, 1.007, .112, GOLD)
	w.mark(blade, 0, 0, 0, 1.774, .938, .149, JADE if leaves else TIMBER)
	for side in [0., PI]:
		var board = blade.rotated_local(Vector3.UP, side)
		title(w, board, "FLOWERS" if leaves else "BAGGAGE", Vector3(0, -.219, .089), 1.539)
		if leaves:
			for j in 8:
				var petal = (
					board * Transform3D(Basis(Vector3.BACK, j * TAU / 8.), Vector3(0, .164, .088))
				)
				w.mark(petal, 0, .146, 0, .076, .154, .029, IVORY)
			w.mark(board, 0, .164, .088, .113, .113, .036, LIGHT)
		else:
			w.mark(board, 0, .133, .096, .613, .314, .031, IVORY)
			w.mark(board, 0, .298, .093, .227, .145, .031, GOLD)
			for x in [-.149, .149]:
				w.mark(board, x, .139, .12, .046, .336, .034, IRON)
