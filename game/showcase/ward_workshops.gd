extends RefCounted
## Cellar lights under the old painted advertisements. All dimensions are
## relative to the pavement, including the short dogleg under each hopper.
const Paint = preload("res://showcase/ward_paint.gd")
var walls = {}
var fitted: Array[Transform3D] = []


func index(w, city):
	for spot in Paint.WALLS:
		var at = w.to_local(city.to_global(Vector3(spot[0], spot[1], spot[2])))
		var face = Basis(Vector3.UP, atan2(spot[3], spot[4]))
		walls.get_or_add(w.bays.tile(at), []).append(Transform3D(face, at))


func fit(w, cell):
	for sign in walls.get(cell, []):
		var code = absi(hash(Vector2i(roundi(sign.origin.x), roundi(sign.origin.z))))
		# A trade entrance often claims the middle of the original survey.
		# Stay under the painted span and leave a full masonry pier each side.
		for shift in [0., -2.92, 2.92, -1.46, 1.46]:
			var frame = sign.translated_local(Vector3(shift, 0, 0))
			var foot = w.trace(frame * Vector3(0, -.8, .61), frame * Vector3(0, -9., .61))
			if not pavement(foot):
				continue
			var head = minf(3.76, sign.origin.y - foot.position.y - 2.1)
			if head < 1.91:
				continue
			frame.origin.y = foot.position.y
			if not vacant(w, frame) or not supported(w, frame, head):
				continue
			var side = 1 if code % 2 else -1
			light_well(w, frame, side, code)
			downpipe(w, frame, side, head, code)
			fitted.append(frame)
			break


func pavement(hit):
	return (
		not hit.is_empty()
		and hit.normal.y > .96
		and str(hit.collider.name) in [
			"GroundCollision", "SourceCollision", "MidgroundCollision", "MidgroundGround"
		]
	)


func vacant(w, frame):
	var local = frame.affine_inverse()
	for door in w.fitted.values() + w.preserved:
		var p = local * door
		if absf(p.x) < 2.93 and absf(p.z) < 2.35:
			return false
	for landing in w.bays.landings:
		var p = local * landing[0]
		if absf(p.x) < 2.85 and absf(p.z) < 2.87:
			return false
	for panes in w.bays.windows.values():
		for pane in panes:
			var p = local * pane[0].origin
			if absf(p.z) < 1.28 and absf(p.x) < pane[1] * .5 + 1.95:
				return false
	return true


func supported(w, frame, head):
	var normal = frame.basis.z
	if not w.on_route(frame.origin, normal, true):
		return false
	for x in [-1., 0., 1.]:
		var ground = w.trace(frame * Vector3(x, 1.6, 1.45), frame * Vector3(x, -.22, 1.45))
		if not pavement(ground) or absf(ground.position.y - frame.origin.y) > .12:
			return false
		for y in [.18, .96, head + .12]:
			var at = frame * Vector3(x, y, 0)
			var wall = w.trace(at + normal * 1.2, at - normal * .1)
			if not wall or wall.collider.name != "MidgroundCollision":
				return false
			if wall.normal.dot(normal) < .995 or at.distance_to(wall.position) > .018:
				return false
	return true


func light_well(w, frame, side, code):
	# A dark reveal behind the projecting stone cheeks gives a recessed
	# appearance without piercing the collision shell. One shift still lit.
	var f = frame.translated_local(Vector3(-side * .206, 0, 0))
	var trim = [6, 2, 0][code % 3]
	w.mark(f, 0, .568, .019, 1.37, .678, .044, 0)
	for s in [-1, 1]:
		w.mark(f, s * .665, .568, .052, .091, .685, .109, 3)
		w.mark(f, 0, .568 + .366 * s, .07, 1.492, .093, .146, 3)
		w.mark(f, 0, .568 + .284 * s, .066, 1.236, .048, .065, trim)
		w.mark(f, 0, .568 + .205 * s, .115, 1.324, .035, .036, 0)
		w.mark(f, s * .632, .568, .116, .063, .51, .049, 0)
	for i in 4:
		var x = (i - 1.5) * .294
		var glass = 4 if code % 4 == 0 and i == code % 3 else (5 if code % 3 else 6)
		w.mark(f, x, .571, .052, .263, .484, .018, glass)
		w.mark(f, x, .656, .067, .28, .032, .021, trim)
	for i in range(-4, 5):
		w.mark(f, i * .145, .568, .111, .022, .575, .024, 0)
		if i % 2 == 0:
			var rose = f * Transform3D(Basis(Vector3.BACK, PI * .25), Vector3(i * .145, .568, .128))
			w.mark(rose, 0, 0, 0, .058, .058, .018, 1 if code % 3 else 0)


func downpipe(w, f, side, h, code):
	var x = side * .652
	var top = x + side * .185
	var iron = 6 if code % 5 == 0 else 0
	# Hopper, rolled rim and a diagonal offset dropping to a shoe at the kerb.
	w.mark(f, top, h, .066, .237, .202, .137, iron)
	w.mark(f, top, h + .091, .078, .293, .046, .161, 1)
	w.mark(f, top, h - .115, .063, .167, .059, .124, iron)
	w.mark(f, top, h - .241, .076, .095, .224, .092, iron)
	var bend = f * Transform3D(
		Basis(Vector3.BACK, -side * PI * .25), Vector3(x + side * .0925, h - .426, .076)
	)
	w.mark(bend, 0, 0, 0, .095, .301, .092, iron)
	w.mark(f, x, (h - .33) * .5, .076, .095, h - .666, .092, iron)
	w.mark(f, x - side * .028, (h - .33) * .5, .124, .011, h - .666, .009, 3)
	for y in [.33, h - .61]:
		w.mark(f, x, y, .046, .211, .061, .098, iron)
		w.mark(f, x, y, .077, .135, .082, .134, iron)
		w.mark(f, x, y + .031, .08, .144, .018, .141, 1)
		for s in [-1, 1]:
			w.mark(f, x + s * .086, y, .101, .022, .023, .015, 1)
	var shoe = f * Transform3D(Basis(Vector3.RIGHT, -.42), Vector3(x, .181, .094))
	w.mark(shoe, 0, 0, 0, .109, .132, .098, iron)
