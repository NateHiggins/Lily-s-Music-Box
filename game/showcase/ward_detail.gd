extends Node3D
## Stream near-field details onto the native sloping city, never onto an assumed flat plane.
const STOCK = ["cast_iron", "brass", "wood_dark", "concrete", "porcelain", "porcelain", "porcelain"]
const COLORS = ["392f32", "ab7546", "5a3827", "75675e", "f9a950", "cebb94", "284741"]
const TRADE = [
	"DYE WORKS",
	"COAL & ICE",
	"BINDERY",
	"COFFEE",
	"FREIGHT",
	"LINENS",
	"REPAIRS",
	"STEAM PRESS",
	"PAPER CO.",
	"PRINTING",
	"STORAGE",
	"PARCELS"
]
var materials = []
var groups = {}
var drawn = {}
var queue = []
var frame
var viewer
var pivot = Vector2i(900, 900)
var fitted = {}
var labels = []
var hatches = 0
var windows = 0
var tile
var todo = 0
var lamps = []
var sockets = []
var last_pool = Vector3(900, 0, 0)


func install(entrance, body):
	frame = entrance
	viewer = body
	frame.add_child(self)
	for i in 9:
		var pool = OmniLight3D.new()
		pool.light_color = Color("ffbe79")
		pool.omni_range = 8.25
		pool.light_specular = .33
		pool.hide()
		add_child(pool)
		lamps.append(pool)
	for i in STOCK.size():
		var m = MatLib.get_mat(STOCK[i]).duplicate()
		m.albedo_color = Color(COLORS[i])
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.roughness = .44 if i in [1, 4] else .77
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = .13
		if i == 4:
			m.emission_enabled = true
			m.emission = m.albedo_color
			m.emission_energy_multiplier = 2.6
		materials.append(m)


func trace(a, b):
	var q = PhysicsRayQueryParameters3D.create(to_global(a), to_global(b), 1)
	q.exclude = [viewer.get_rid()]
	var hit = get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {}
	hit.position = to_local(hit.position)
	hit.normal = global_basis.inverse() * hit.normal
	return hit


func mark(base, x, y, z, w, h, d, i):
	if not groups.has(i):
		groups[i] = []
	groups[i].append(base * Transform3D(Basis.from_scale(Vector3(w, h, d)), Vector3(x, y, z)))


func pavement(base, seed_id):
	if seed_id % 4 == 0:
		# Cast utility hatch and recessed drain slots.
		mark(base, 0, .007, 0, .63, .014, .52, 0)
		for i in 7:
			mark(base, i * .078 - .23, .016, 0, .034, .005, .43, 3)
		for s in [-1, 1]:
			mark(base, s * .281, .017, 0, .021, .006, .48, 1)
		hatches += 1
	elif seed_id % 4 == 1:
		for i in 3:
			var leaf = (
				base
				* Transform3D(Basis(Vector3.UP, seed_id * .6 + i), Vector3(i * .22, .005, i * .38))
			)
			mark(leaf, 0, 0, 0, .127, .004, .18, 5)
			for j in 4:
				mark(leaf, 0, .003, -.053 + j * .018, .092, .002, .008, 0)
	else:
		for i in 4:
			mark(base, i * .063, .004, sin(i + seed_id) * .13, .018, .007, .05, 1 if i == 0 else 2)


func frontage(at, normal, ident):
	var base = Transform3D(Basis(Vector3.UP, atan2(normal.x, normal.z)), at)
	for x in [-1.46, 1.46]:
		for y in [.21, 3.5]:
			var check = base * Vector3(x, y, 0)
			var other = trace(check + normal * .45, check - normal * .23)
			if other.is_empty() or other.position.distance_to(check) > .1:
				return
	var tag = Vector2i(roundi(at.x / 4.), roundi(at.z / 4.))
	if fitted.has(tag):
		return
	fitted[tag] = true
	windows += 1
	sockets.append(at + normal * 1.15 + Vector3.UP * 2.68)
	# Enamel address, cast lintel and sill, amber transom and steel flutes.
	var kind = ident % 3
	mark(base, 0, 1.45, .075, 2.63, 2.86, .145, 0)
	for side in [-1, 1]:
		mark(base, 1.33 * side, 1.55, .144, .19, 3.1, .24, 3)
		mark(base, 1.33 * side, .34, .178, .28, .67, .31, 3)
		mark(base, 1.33 * side, 2.94, .174, .32, .27, .32, 3)
		mark(base, 1.33 * side, 2.25, .342, .152, .31, .122, 4)
	for j in 6:
		mark(base, -1.01 + j * .405, 2.55, .164, .35, .46, .042, 4 if (ident + j) % 5 < 2 else 6)
	if kind == 0:
		for j in 13:
			mark(base, 0, .12 + j * .17, .165, 2.36, .15, .064, 2)
	elif kind == 1:
		for s in [-1, 1]:
			mark(base, s * .57, 1.15, .17, 1.09, 2.19, .06, 6)
			mark(base, s * .57, 1.55, .213, .84, 1.1, .022, 0)
			mark(base, s * .16, 1., .25, .06, .35, .07, 1)
	else:
		mark(base, 0, 1.34, .19, 2.3, 1.65, .046, 6)
		for i in 9:
			mark(base, i * .27 - 1.08, 1.34, .252, .036, 1.66, .035, 0)
		mark(base, 0, .51, .23, 2.57, .135, .32, 3)
	mark(base, 0, 3.16, .13, 3.04, .5, .24, 6 if kind == 1 else 2)
	for y in [2.96, 3.36]:
		mark(base, 0, y, .26, 2.92, .021, .03, 1)
	mark(base, 0, 3.5, .175, 3.24, .178, .43, 3)
	var label = Label3D.new()
	label.text = TRADE[ident % TRADE.size()] if kind != 2 else "№  " + str(ident % 498 + 11)
	label.font = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
	label.modulate = Color("ffdc95")
	label.font_size = 56
	label.outline_size = 6
	label.pixel_size = .0046
	label.transform = base * Transform3D(Basis.IDENTITY, Vector3(0, 3.16, .274))
	label.visibility_range_end = 40.
	add_child(label)
	labels.append(label)


func sample_tile(t, j):
	var x = t.x * 24 + (j % 4) * 6 + 3
	var z = t.y * 24 + floori(j / 4.) * 6 + 3
	if Vector2(x, z).length() > 254 or (abs(x) < 23 and z > -28 and z < 29):
		return
	var seed_id = absi(hash(Vector2i(x, z)))
	var high = Vector3(x, 10., z)
	var hit = trace(high, Vector3(x, -6., z))
	if hit.is_empty() or hit.normal.y < .95 or hit.position.y > 4.8 or hit.position.y < -5.6:
		return
	var pt = hit.position
	if str(hit.collider.name) in ["GroundCollision", "SourceCollision", "MidgroundCollision"]:
		pavement(Transform3D(Basis(Quaternion(Vector3.UP, hit.normal)), pt), seed_id)
	for dir in [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD]:
		var start = pt + Vector3.UP * 1.42
		var wall = trace(start, start + dir * 6.15)
		if wall.is_empty() or absf(wall.normal.y) > .035 or wall.normal.dot(dir) > -.96:
			continue
		if (
			str(wall.collider.name)
			not in ["HorizonCollision", "MidgroundCollision", "SourceCollision"]
		):
			continue
		if absf(wall.position.x) < 26. and absf(wall.position.z) < 32.:
			continue
		var foot = trace(
			wall.position + wall.normal * .5, wall.position + wall.normal * .5 - Vector3.UP * 2.25
		)
		if foot.is_empty() or foot.normal.y < .94:
			continue
		var at = wall.position
		at.y = foot.position.y
		frontage(at, wall.normal, seed_id)
		break


func flush():
	for i in groups:
		var d = MultiMeshInstance3D.new()
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = BoxMesh.new()
		mm.mesh.material = materials[i]
		mm.instance_count = groups[i].size()
		for k in mm.instance_count:
			mm.set_instance_transform(k, groups[i][k])
		d.multimesh = mm
		d.visibility_range_end = 58.
		add_child(d)
	groups.clear()


func advance():
	var p = to_local(viewer.global_position)
	if last_pool.distance_squared_to(p) > 4. or (todo == 0 and not queue.is_empty()):
		light_block(p)
	var center = Vector2i(floori(p.x / 24.), floori(p.z / 24.))
	if pivot != center:
		pivot = center
		queue.clear()
		for x in range(-2, 3):
			for z in range(-2, 3):
				var t = center + Vector2i(x, z)
				if not drawn.has(t):
					queue.append(t)
		queue.sort_custom(
			func(a, b): return a.distance_squared_to(pivot) > b.distance_squared_to(pivot)
		)
	if todo == 0 and not queue.is_empty():
		tile = queue.pop_back()
		drawn[tile] = true
		todo = 16
	for i in 4:
		if todo == 0:
			break
		todo -= 1
		sample_tile(tile, todo)
		if todo == 0:
			flush()


func light_block(p):
	last_pool = p
	var candidates = []
	for pt in sockets:
		if pt.distance_squared_to(p) < 24. * 24.:
			candidates.append(pt)
	candidates.sort_custom(func(a, b): return a.distance_squared_to(p) < b.distance_squared_to(p))
	for i in lamps.size():
		var l = lamps[i]
		l.visible = i < candidates.size()
		if l.visible:
			l.position = candidates[i]
			l.light_energy = 2.54 * (1. - smoothstep(13., 24., p.distance_to(l.position)))
