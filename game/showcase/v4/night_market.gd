extends RefCounted
## The two Songpost sorting shifts. Positions are in the front-door frame.
## Machinery, prompts and the player bell belong to Songpost itself.
const IRON = 0
const GOLD = 1
const WOOD = 2
const AMBER = 4
const PAPER = 5
const JADE = 6

var workers = []
var shift = 0
var fittings = []


func install(w):
	# The narrow stock sits between the street guide's two-metre centre lines.
	# Keep the middle bay and the approaches to all four existing kiosks open.
	var west = -PI * .5
	var sorting = _place(w, -33, 47, west, 2.57)
	var truck = _place(w, -33, 39, west, 1.57)
	if sorting:
		_sorter(w, sorting, "AIR MAIL", "DISPATCH")
	if truck:
		_trolley(w, truck, true)
	if sorting and truck:
		_festoons(w, sorting, truck)
	for place in [[-29, 47, west], [-29, 43, PI], [-33, 51, 0.]]:
		var foot = _place(w, place[0], place[1], place[2], 1.38 if place[1] == 47 else .89)
		if foot:
			_stock(w, foot, place[1] == 47)
	w.flush(58.)

	var counter = _place(w, -165, 175, 0., 2.57)
	if counter:
		_sorter(w, counter, "LETTERS", "NIGHT POST")
	var barrow = _place(w, -157, 175, PI, 1.57)
	if barrow:
		_trolley(w, barrow, false)
	for place in [[-165, 171, 0.], [-157, 171, PI], [-165, 179, PI * .5]]:
		var foot = _place(w, place[0], place[1], place[2], 1.38 if place[0] == -157 else .89)
		if foot:
			_stock(w, foot, place[0] == -157)
	w.flush(48.)

	# Leave these last. Earlier indices determine casting and music cues.
	_walk(w, Vector3(-31, 0, 43), Vector3.BACK, Vector3.LEFT)
	_walk(w, Vector3(-161, 0, 173), Vector3.RIGHT, Vector3.BACK)


func _walk(w, centre, axis, gaze):
	for half_length in [6.1, 4.9, 3.85]:
		if w.blocks.clear_pavement(centre, half_length, axis):
			var i = w.blocks.routes.size()
			workers.append(i)
			w.blocks.routes.append([centre, axis, half_length])
			w.blocks.window_gaze[i] = gaze
			return


func advance(w, _p, _delta):
	# The street pool owns the actors, gestures, conversations and dodging.
	# Change who reports for duty only while both actors are streamed out.
	if workers.size() != 2:
		return
	var bag = w.row.conductor.demo.errands
	if not bag:
		return
	var hour = bag.shifts.hour
	if hour < 0 or hour % 2 == shift:
		return
	var block = w.blocks
	var a = workers[0]
	var b = workers[1]
	if block.walkers.has(a) or block.walkers.has(b):
		return
	var route = block.routes[a]
	block.routes[a] = block.routes[b]
	block.routes[b] = route
	var gaze = block.window_gaze[a]
	block.window_gaze[a] = block.window_gaze[b]
	block.window_gaze[b] = gaze
	shift = hour % 2


func _place(w, x, z, yaw, height):
	var hit = w.blocks.ground(Vector3(x, 0, z))
	if not hit:
		return null
	var at = hit.position
	for group in [w.blocks.posts, w.blocks.obstacles, w.galleries.supports]:
		for post in group:
			if Vector2(post.x - at.x, post.z - at.z).length_squared() < 1.7:
				return null
	for dx in [-.49, .49]:
		for dz in [-.49, .49]:
			var test = at + Vector3(dx, 0, dz)
			var floor_hit = w.blocks.ground(test)
			if not floor_hit or absf(floor_hit.position.y - at.y) > .084:
				return null
			if not w.galleries.clear_of_walkers(w, test):
				return null
			if w.trace(test + Vector3.UP * .1, test + Vector3.UP * height):
				return null
	var f = Transform3D(Basis(Vector3.UP, yaw), at)
	w.service.guard(w, f, Vector3(1.08, height, .89))
	fittings.append(at)
	return f


func _parcel(w, f, x, y, width, h, d, color):
	# Kraft paper, crossed twine, gummed address slip and a cancellation.
	var band = GOLD if color == PAPER else PAPER
	var c = y + h * .5
	w.mark(f, x, c, 0, width, h, d, color)
	w.mark(f, x - width * .18, c, 0, .026, h + .009, d + .009, band)
	w.mark(f, x, c, 0, width + .008, h + .015, .026, band)
	w.mark(f, x + width * .206, c, d * .5 + .005, width * .278, .081, .01, PAPER)
	for dy in [-.017, .009]:
		w.mark(f, x + width * .19, c + dy, d * .5 + .012, width * .184, .009, .006, IRON)


func _stock(w, f, tall):
	# Diagonally braced timber shipping chest with an iron corner on each stile.
	w.mark(f, 0, .31, 0, .972, .675, .764, WOOD)
	for s in [-1, 1]:
		w.mark(f, s * .485, .327, 0, .051, .66, .796, IRON)
		for y in [.062, .599]:
			w.mark(f, 0, y, 0, 1.03, .084, .831, GOLD)
		var brace = f * Transform3D(Basis(Vector3.BACK, .497 * s), Vector3(0, .33, s * .392))
		w.mark(brace, 0, 0, 0, .967, .057, .026, GOLD)
	_parcel(w, f, -.035, .648, .872, .235, .669, JADE)
	if tall:
		_parcel(w, f, .128, .883, .631, .335, .54, PAPER)
		_parcel(w, f, .089, 1.218, .565, .166, .496, WOOD)


func _trolley(w, f, heavy):
	# Cast wheel rims with hardwood spokes, a riveted platform and loop handle.
	for s in [-1, 1]:
		var hub = f.translated_local(Vector3(s * .426, .182, -.146))
		for i in 12:
			var rim = hub * Transform3D(Basis(Vector3.RIGHT, i * PI / 6.), Vector3.ZERO)
			w.mark(rim, 0, .162, 0, .093, .037, .091, IRON)
			if i % 2 == 0:
				w.mark(rim, 0, .075, 0, .047, .15, .024, GOLD)
		w.mark(hub, 0, 0, 0, .153, .094, .094, GOLD)
		w.mark(f, s * .31, .805, -.372, .052, 1.494, .058, JADE)
		w.mark(f, s * .31, 1.428, -.372, .063, .109, .069, GOLD)
		w.mark(f, s * .276, .066, .311, .055, .157, .061, IRON)
	w.mark(f, 0, 1.53, -.372, .661, .048, .06, WOOD)
	w.mark(f, 0, .18, .047, .755, .092, .701, JADE)
	w.mark(f, 0, .188, .398, .762, .042, .023, GOLD)
	_parcel(w, f, 0, .226, .709, .461, .612, WOOD)
	_parcel(w, f, -.026, .687, .657, .328, .53, PAPER)
	_parcel(w, f, .045, 1.015, .54, .264 if heavy else .17, .47, JADE)
	if not heavy:
		# Enamel reading lamp on the indoor transfer cart.
		w.mark(f, 0, 1.674, -.37, .055, .27, .055, GOLD)
		_lantern(w, f, 1.855, -.37)


func _lantern(w, f, h, z):
	w.mark(f, 0, h, z, .186, .234, .186, AMBER)
	for x in [-.091, .091]:
		for edge in [-.091, .091]:
			w.mark(f, x, h, z + edge, .016, .242, .016, GOLD)
	for y in [-.13, .13]:
		w.mark(f, 0, h + y, z, .248, .035, .248, JADE)
	w.mark(f, 0, h + .168, z, .162, .042, .162, GOLD)
	w.sockets.append(f * Vector3(0, h, z + .29))


func _sorter(w, f, front, back):
	# Sixteen pigeonholes, individual brass index tabs and uneven letter piles.
	w.mark(f, 0, .442, 0, 1.042, .953, .768, JADE)
	w.mark(f, 0, 1.526, -.18, 1.015, 1.278, .31, WOOD)
	w.mark(f, 0, 1.534, -.01, .936, 1.14, .058, IRON)
	for y in [.083, .811, 2.073, 2.488]:
		w.mark(f, 0, y, 0, 1.115, .084, .854, GOLD)
		w.mark(f, 0, y + .042, 0, 1.134, .034, .879, WOOD)
	for i in 5:
		w.mark(f, (i - 2) * .228, 1.514, .153, .026, 1.094, .352, WOOD)
		w.mark(f, 0, .983 + i * .266, .157, .923, .031, .351, GOLD)
	for i in 4:
		for j in 4:
			var x = (i - 1.5) * .228
			var y = .999 + j * .266
			var h = posmod(i * 5 + j * 3, 7) * .024
			if h > 0.:
				w.mark(f, x, y + h * .5, .203, .193, h, .263, PAPER)
				w.mark(f, x - .032, y + h * .5, .205, .019, h + .004, .271, JADE)
			w.mark(f, x, y - .015, .348, .112, .045, .019, PAPER)
	w.mark(f, 0, .926, 0, 1.109, .09, .867, WOOD)
	w.mark(f, 0, 2.282, 0, 1.042, .364, .728, JADE)
	for s in [-1, 1]:
		w.mark(f, s * .503, 1.521, 0, .078, 1.182, .766, JADE)
		w.mark(f, s * .502, 1.551, .39, .026, 1.951, .033, GOLD)
		w.mark(f, s * .48, 1.53, -.388, .037, 1.164, .037, GOLD)
		var side = f if s > 0 else f * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		var label = w.row.title(w, front if s > 0 else back, side * Vector3(0, 2.278, .377), .926)
		label.basis = side.basis
		label.modulate = Color("ffe1a1")
		label.double_sided = false
		label.visibility_range_end = 29.
		for step in 3:
			var x = s * (.342 - .031 * step)
			w.mark(f, x, .498 - .054 * step, .392, .209 - .061 * step, .031, .021, GOLD)
		var fold = f * Transform3D(Basis(Vector3.BACK, s * .496), Vector3(s * .101, .475, .427))
		w.mark(fold, 0, 0, 0, .229, .017, .013, WOOD)
	w.mark(f, 0, .445, .398, .458, .265, .014, GOLD)
	w.mark(f, 0, .445, .412, .418, .226, .013, PAPER)
	# Board of outgoing collection slips on the reverse.
	w.mark(f, 0, 1.529, -.351, .886, 1.056, .04, JADE)
	for i in 6:
		var slip = (
			f
			* Transform3D(
				Basis(Vector3.BACK, sin(i * 4.) * .12),
				Vector3((i % 3 - 1.) * .268, 1.31 if i < 3 else 1.744, -.38)
			)
		)
		w.mark(slip, 0, 0, 0, .214, .327, .01, PAPER)
		w.mark(slip, 0, .143, -.01, .033, .033, .015, GOLD)
		for j in 4:
			w.mark(slip, 0, .066 - j * .044, -.007, .138, .011, .006, WOOD)
	_lantern(w, f, 2.694, 0.)


func _festoons(w, start, end):
	# In the open yard only. The low point clears the top of the music cabinet.
	var a = start * Vector3(0, 4.31, -.409)
	var b = end * Vector3(0, 4.31, -.409)
	for f in [start, end]:
		w.mark(f, 0, 2.142, -.409, .072, 4.364, .072, IRON)
		for y in [1.65, 3.37, 4.31]:
			w.mark(f, 0, y, -.409, .123, .102, .123, GOLD)
	var last = a
	for i in range(1, 17):
		var t = i / 16.
		var p = a.lerp(b, t) - Vector3.UP * (.442 * sin(t * PI))
		var d = p - last
		var wire = Transform3D(Basis(Quaternion(Vector3.BACK, d.normalized())), (last + p) * .5)
		w.mark(wire, 0, 0, 0, .024, .024, d.length() + .01, IRON)
		if i % 2:
			var bulb = Transform3D(Basis.IDENTITY, p)
			w.mark(bulb, 0, -.047, 0, .05, .107, .05, GOLD)
			w.mark(bulb, 0, -.115, 0, .183, .033, .183, JADE)
			w.mark(bulb, 0, -.186, 0, .098, .126, .098, AMBER)
			if i == 3 or i == 13:
				w.sockets.append(p + Vector3(-.26, -.32, 0))
		last = p
