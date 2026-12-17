extends RefCounted
## V3 reaches beyond the original midground's 215 m collision survey.
## Open the lower storey over existing footpaths. Do not solidify decorative
## shells over player routes. Cap the exposed floors with iron galleries.
## Rows are midground tile, roof x/z bounds and soffit Y in world metres.
const ROWS = [
	[11, -170.956, -208.645, -164.856, -182.645, 1.66],
	[11, -164.856, -208.645, -155.756, -182.645, 1.82],
	[11, -201.436, -166.301, -193.816, -140.301, 1.25],
	[11, -193.816, -166.301, -184.716, -140.301, 1.36],
	[11, -184.716, -166.301, -178.616, -140.301, 1.45],
	[11, -178.616, -166.301, -172.516, -140.301, 1.55],
	[11, -240.014, -116.645, -232.394, -90.645, 0.65],
	[11, -232.394, -116.645, -226.036, -90.645, 0.71],
	[11, -207.436, -116.645, -199.816, -90.645, 1.33],
	[11, -134.696, -218.173, -108.696, -210.553, 2.50],
	[11, -134.696, -210.553, -108.696, -204.452, 2.50],
	[11, -134.696, -204.452, -108.696, -196.833, 2.50],
	[11, -134.696, -196.833, -108.696, -189.212, 2.50],
	[12, -253.436, -74.301, -226.036, -37.623, 0.71],
	[12, -249.436, -24.645, -241.816, 1.356, 0.53],
	[12, -241.816, -24.645, -235.716, 1.356, 0.62],
	[12, -235.716, -24.645, -226.616, 1.356, 0.74],
	[12, -249.436, 17.699, -243.336, 43.700, 0.49],
	[12, -243.336, 17.699, -235.716, 43.700, 0.61],
	[12, -235.716, 17.699, -228.096, 43.700, 0.70],
	[12, -250.594, 55.972, -227.279, 93.356, 1.01],
	[13, -201.436, 109.699, -192.336, 135.699, 1.24],
	[13, -177.040, 161.827, -151.040, 167.928, 1.88],
	[13, -177.040, 167.928, -151.040, 175.547, 1.88],
	[13, -177.040, 175.547, -151.040, 181.648, 1.88],
	[13, -177.040, 181.648, -151.040, 189.267, 1.88],
	[13, -134.696, 187.648, -108.696, 193.227, 2.50],
	[13, -134.696, 217.827, -108.696, 225.447, 3.72],
	[21, -34.172, -254.072, -8.172, -246.452, 3.72],
	[21, -34.172, -246.452, -8.172, -240.352, 3.72],
	[21, 8.172, -251.072, 34.172, -243.452, 3.87],
	[23, -34.172, 221.447, -8.172, 229.068, 3.72],
	[23, -34.172, 229.068, -8.172, 236.687, 3.72],
	[23, 8.172, 222.928, 34.172, 232.027, 3.87],
	[23, 8.172, 232.027, 34.172, 238.127, 3.87],
	[31, 155.168, -208.645, 173.650, -182.645, 3.70],
	[31, 171.168, -166.301, 193.666, -140.301, 3.70],
	[31, 193.666, -166.301, 202.568, -140.301, 3.70],
	[31, 227.168, -116.645, 251.794, -90.645, 3.70],
	[31, 108.696, -218.173, 134.696, -209.072, 3.70],
	[31, 108.696, -209.072, 134.696, -201.452, 3.70],
	[31, 108.696, -201.452, 134.696, -193.833, 3.70],
	[32, 227.168, -74.301, 250.714, -48.300, 3.70],
	[32, 227.168, -24.645, 244.365, 1.356, 3.70],
	[32, 244.365, -24.645, 250.568, 1.356, 3.70],
	[32, 227.168, 17.699, 250.551, 43.700, 3.70],
	[32, 227.168, 67.355, 245.503, 93.356, 3.72],
	[33, 108.696, 187.648, 134.696, 193.227, 3.87],
	[33, 151.040, 161.827, 177.040, 183.417, 3.70],
	[33, 151.040, 183.417, 177.040, 193.227, 3.70],
	[33, 108.696, 217.827, 134.696, 225.447, 3.70],
]
var piano = preload("res://showcase/ward_keys.gd").new()
var changed = 0
var panes = 0
var supports = []
var greengrocer := Vector3.ZERO
const APPROACHES = [
	Vector2(-200.6,-99), Vector2(-193.1,117), Vector2(-123,188.4),
	Vector2(27,223.7), Vector2(111,-218.45), Vector2(129,188.4)
]


func clear_of_walkers(w, at):
	for door in APPROACHES:
		if door.distance_squared_to(Vector2(at.x,at.z)) < 2.25:
			return false
	for route in w.blocks.routes:
		var offset = Vector3(at.x,0,at.z)-route[0]
		offset.y = 0
		offset -= route[1]*clampf(offset.dot(route[1]),-9.5,9.5)
		if offset.length_squared()<.49:
			return false
	return true


# The paths beyond 210 m are already surveyed. Lift the scenery over them
# one surface at a time while the visitor is still upstairs. Furniture and
# markets need the actual street routes, so they stay in install().
var _surveyed := false
var _surfaces := []
var _windows := []


func prepare_paths(native: Node, budget_usec := 0) -> bool:
	var deadline := Time.get_ticks_usec() + budget_usec
	if not _surveyed:
		_surveyed = true
		var zones = {}
		for r in ROWS:
			zones.get_or_add(str(r[0]), []).append(r)
		for node in native.find_children("t*__*", "MeshInstance3D", true, false):
			var tile = str(node.name).get_slice("__", 0).trim_prefix("t")
			if zones.has(tile) and node.mesh and node.mesh.get_surface_count() == 1:
				_surfaces.append([node, zones[tile]])
		_windows = native.find_children("Panes_*", "MultiMeshInstance3D", true, false)
		_surfaces.reverse()
		_windows.reverse()
	while not _surfaces.is_empty() or not _windows.is_empty():
		if budget_usec > 0 and Time.get_ticks_usec() >= deadline:
			return false
		if not _surfaces.is_empty():
			var work = _surfaces.pop_back()
			if is_instance_valid(work[0]):
				open_base(work[0], work[1])
		else:
			var batch = _windows.pop_back()
			if is_instance_valid(batch):
				lift_glass(batch)
	return true


func install(ward, native):
	# An immediate skip may leave work pending. Finish it exactly once.
	prepare_paths(native)
	for r in ROWS:
		gallery(ward,r)
		ward.flush(116.)
	piano.install(ward)
	open_markets(ward)


func soffit(at, rows, margin):
	for r in rows:
		if at.x>=r[1]-margin and at.x<=r[3]+margin and at.z>=r[2]-margin and at.z<=r[4]+margin:
			return r[5]
	return -INF


func open_base(node,rows):
	var frame = node.global_transform
	var bounds = frame*node.get_aabb()
	if bounds.position.y>4.1:
		return
	var surface = node.mesh.surface_get_arrays(0)
	var verts:PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var inv = frame.affine_inverse()
	var edited = false
	var trim = str(node.name).get_slice("__",1)
	var apron = 3. if trim in ["limestone","iron_blackened"] else (1.9 if trim=="fabric_warm" else .22)
	for i in verts.size():
		var at = frame*verts[i]
		if at.y>4.1 or at.x*at.x+at.z*at.z < 210.*210.:
			continue
		var floor_y = soffit(at,rows,apron)
		if at.y < floor_y:
			at.y = floor_y
			verts[i] = inv*at
			edited = true
	if edited:
		var mesh = ArrayMesh.new()
		surface[Mesh.ARRAY_VERTEX] = verts
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
		node.mesh = mesh
		changed += 1


func lift_glass(batch):
	var mm = batch.multimesh
	for i in mm.instance_count:
		var pose = mm.get_instance_transform(i)
		var at = batch.global_transform * pose.origin
		if at.y>6. or at.x*at.x+at.z*at.z < 210.*210.:
			continue
		var floor_y = soffit(at,ROWS,.3)
		var half = mm.mesh.get_aabb().size.y * pose.basis.y.length()*.5
		if at.y-half < floor_y:
			var height = maxf(.005,at.y+half-floor_y)
			pose.origin.y += floor_y+height*.5-at.y
			pose.basis.y *= height/(2.*half)
			mm.set_instance_transform(i,pose)
			panes += 1


func gallery(w,r):
	var centre = Vector3((r[1]+r[3])*.5,r[5],(r[2]+r[4])*.5)
	var frame = Transform3D(Basis.IDENTITY,w.to_local(centre))
	var span = r[3]-r[1]
	var length = r[4]-r[2]
	if span>length:
		frame.basis = Basis(Vector3.UP,PI*.5)
		span = r[4]-r[2]
		length = r[3]-r[1]
	w.mark(frame,0,.02,0,span+.14,.27,length+.14,2)
	for side in [-1,1]:
		w.mark(frame,side*span*.5,.19,0,.24,.58,length+.19,0)
		w.mark(frame,0,.19,side*length*.5,span+.25,.58,.24,0)
		for h in [.39,-.06]:
			w.mark(frame,side*span*.5,h,0,.27,.035,length+.23,1)
			w.mark(frame,0,h,side*length*.5,span+.27,.035,.27,1)
	var bays = ceili(length/4.6)
	for k in bays+1:
		var z = (length-.25)*(float(k)/bays-.5)
		w.mark(frame,0,-.218,z,span,.23,.091,0)
		w.mark(frame,0,-.34,z,span,.046,.25,6)
		for side in [-1,1]:
			var x = side*(span*.5-.17)
			if k%2==0 or k==bays:
				var placed = false
				for inset in [0.,.72,1.45]:
					x = side*(span*.5-.17-inset)
					var at = frame*Vector3(x,0,z)
					if clear_of_walkers(w,at):
						supports.append(at)
						placed = true
						break
				if not placed:
					continue
				w.mark(frame,x,-2.32,z,.186,4.35,.186,0)
				for y in [-.48,-.65,-3.45]:
					w.mark(frame,x,y,z,.251,.095,.251,1)
				var brace=frame*Transform3D(Basis(Vector3.BACK,-side*.74),Vector3(x-side*.46,-.81,z))
				w.mark(brace,0,0,0,1.31,.135,.135,6)
		if k%2==1:
			w.mark(frame,0,-.41,z,.57,.111,.57,1)
			w.mark(frame,0,-.54,z,.37,.17,.37,4)
			w.mark(frame,0,-.65,z,.43,.056,.43,0)
			w.sockets.append(frame*Vector3(0,-.79,z))


# Each narrow kiosk stands between the two-metre walk graph's centrelines.
# Keep both faces reachable. The upper and lower listings use the same
# street offers, simultaneous music, and routes as the stands on 41st.
# Packed as three pools so the far markets cost nothing in the near one.
const EAST_MARKET = [[229, 77, 4], [233, 71, 1]]
const MARKETS = [
	[[-161, 171, 2], [-169, 171, 1], [-155, 177, 4], [-157, 165, 3]],
	[[-229, -15, 1], [-237, -13, 2], [-239, -5, 3]],
	EAST_MARKET,
]


func open_markets(w):
	for group in MARKETS:
		for slot in group:
			var hit = w.blocks.ground(Vector3(slot[0], 0, slot[1]))
			if not hit:
				continue
			var p = hit.position
			var roof = soffit(w.to_global(p), ROWS, 0.)
			var clearance = roof - w.to_global(p).y
			if clearance < 3.25 or clearance > 4.8:
				continue
			if not open_pitch(w, p):
				continue
			night_stand(w, p, hit.normal, slot[2])
		if group == EAST_MARKET:
			fit_greengrocer(w)
		w.flush(51.)


func open_pitch(w, p):
	for dx in [-.57, 0., .57]:
		for dz in [-1.52, -.4, .4, 1.52]:
			var sample = p + Vector3(dx, 0., dz)
			if not clear_of_walkers(w, sample):
				return false
			var hit = w.blocks.ground(sample)
			if not hit or absf(hit.position.y - p.y) > .08:
				return false
			if w.trace(sample + Vector3.UP * .12, sample + Vector3.UP * 2.8):
				return false
	for post in supports:
		if absf(post.x - p.x) < .95 and absf(post.z - p.z) < 1.95:
			return false
	return true


func night_stand(w, p, up, style):
	var metal = 6 if style % 2 else 0
	var base = Transform3D(Basis.IDENTITY, p)
	var floor_plane = Transform3D(Basis(Quaternion(Vector3.UP, up)), p)
	# A flush porcelain carpet on the grade, edged in double brass lines.
	# The upright case stays plumb even on the sloping southwest pavement.
	for layer in [[2.66, .003, 1], [2.58, .006, metal], [2.42, .009, 1], [2.36, .012, 3]]:
		w.mark(floor_plane, 0, layer[1] - .009, 0, layer[0], .018, layer[0], layer[2])
	for side in [-1, 1]:
		for k in range(-2, 3):
			var inlay = floor_plane * Transform3D(
				Basis(Vector3.UP, PI * .25), Vector3(k * .426, .013, side * .95)
			)
			w.mark(inlay, 0, 0, 0, .214, .006, .214, metal)
			w.mark(inlay, 0, .004, 0, .128, .004, .128, 5)
	var foot = base.translated_local(Vector3.UP * .019)
	var counter = foot.scaled_local(Vector3(.61, 1., 1.))
	w.blocks.stand(counter, style)
	w.service.guard(w, base, Vector3(1.08, 1.93, .716))
	w.mark(base, 0, .082, 0, 1.106, .191, .74, metal)
	w.mark(base, 0, .158, 0, 1.128, .037, .78, 1)
	# A crown of backlit glass, folded brass sides and alternating lamps.
	var tint = 7 if style % 2 else 4
	w.mark(base, 0, 2.33, 0, 1.286, .118, .36, metal)
	w.mark(base, 0, 2.391, 0, 1.326, .032, .395, 1)
	for i in range(-4, 5):
		var h = .135 + (4 - absi(i)) * .073
		w.mark(base, i * .127, 2.4 + h * .5, 0, .105, h, .094, 1)
		w.mark(base, i * .127, 2.4 + h * .5, 0, .067, h - .036, .115, tint)
	for side in [-1, 1]:
		w.mark(base, side * .592, 2.475, 0, .086, .179, .086, 1)
		w.mark(base, side * .592, 2.572, 0, .114, .125, .114, 4)
		w.mark(base, side * .592, 2.647, 0, .148, .033, .148, 0)
		w.sockets.append(base * Vector3(0, 2.22, side * .97))


# A bolted fruit island on the eastern apron. Odd coordinates leave the
# two-metre pedestrian grid free on every side, including the stock ends.
# Keep the local foot position so a walk test can check the actual pitch.
func fit_greengrocer(w):
	for point in [Vector3(233, 0, 75), Vector3(233, 0, 77), Vector3(231, 0, 73)]:
		var hit = w.blocks.ground(point)
		if not hit:
			continue
		var p: Vector3 = hit.position
		var clearance = soffit(w.to_global(p), ROWS, -.84) - w.to_global(p).y
		if clearance < 3.25 or clearance > 4.8 or not open_pitch(w, p):
			continue
		if not clear_of_walkers(w, p) or w.trace(p + Vector3.UP * .12, p + Vector3.UP * 2.8):
			continue
		greengrocer = p
		fruit_island(w, Transform3D(Basis.IDENTITY, p))
		return


func fruit_island(w, base: Transform3D):
	# A cast iron shoe, inset green enamel panels, reeded brass stiles.
	w.service.guard(w, base, Vector3(1.12, 1.94, 1.10))
	w.mark(base, 0, .057, 0, 1.12, .18, 1.10, 0)
	w.mark(base, 0, .40, 0, 1.04, .55, 1.02, 6)
	for i in 4:
		var panel := base * Transform3D(Basis(Vector3.UP, i * PI * .5), Vector3.ZERO)
		w.mark(panel, 0, .382, .521, .878, .362, .025, 1)
		w.mark(panel, 0, .382, .537, .837, .323, .021, 2)
		for x in [-.31, 0., .31]:
			var tile := panel * Transform3D(Basis(Vector3.BACK, PI * .25), Vector3(x, .382, .551))
			w.mark(tile, 0, 0, 0, .153, .153, .012, 1)
			w.mark(tile, 0, 0, .009, .105, .105, .009, 6)
	for y in [.146, .62]:
		w.mark(base, 0, y, 0, 1.13, .044, 1.12, 1)
	# A pitched canopy with a brass ridge, fascia and two low work lamps.
	for side in [-1, 1]:
		w.mark(base, side * .52, 1.44, 0, .078, 2.17, .088, 0)
		w.mark(base, side * .52, 1.731, .046, .034, .786, .012, 1)
		for y in [1.36, 2.118, 2.27]:
			w.mark(base, side * .52, y, 0, .117, .056, .127, 1)
		var face := base * Transform3D(Basis(Vector3.UP, PI if side < 0 else 0.), Vector3.ZERO)
		var hood := face * Transform3D(Basis(Vector3.RIGHT, .34), Vector3(0, 2.375, .345))
		w.mark(hood, 0, 0, 0, 1.57, .076, .752, 6)
		for i in range(-3, 4):
			w.mark(hood, i * .247, .044, 0, .017, .021, .754, 1)
		w.mark(face, 0, 2.23, .692, 1.57, .108, .054, 1)
		w.mark(face, 0, 2.103, .67, 1.398, .224, .053, 6)
		w.mark(face, 0, 1.995, .684, 1.432, .022, .066, 1)
		for x in [-.60, .60]:
			var crest := face * Transform3D(Basis(Vector3.BACK, PI * .25), Vector3(x, 2.109, .706))
			w.mark(crest, 0, 0, 0, .088, .088, .025, 1)
		w.mark(face, 0, 2.132, .347, .054, .43, .054, 0)
		w.mark(face, 0, 1.936, .347, .313, .066, .207, 1)
		w.mark(face, 0, 1.878, .347, .235, .071, .151, 4)
		w.mark(face, 0, 1.833, .347, .256, .02, .171, 0)
	w.mark(base, 0, 2.512, 0, 1.62, .077, .091, 1)
	w.sockets.append(base * Vector3(0, 1.74, .074))
	var label = w.row.title(w, "ORCHARD", base * Vector3(0, 2.105, .705), 1.02)
	label.modulate = Color("ffdfa1")
	label.double_sided = false
	label.visibility_range_end = 18.
	var fruit := []
	for side in 2:
		var face := base * Transform3D(Basis(Vector3.UP, side * PI), Vector3.ZERO)
		for col in 3:
			var place := face * Transform3D(Basis(Vector3.RIGHT, .29), Vector3((col - 1) * .363, .83, .297))
			produce_tray(w, place, side * 3 + col, fruit)
	fruit_batch(w, base, fruit)


func produce_tray(w, tray: Transform3D, variety: int, fruit: Array):
	# Tilt the slatted trays toward each aisle. Low fruit sits against the
	# toe board. Stagger a second layer in the hollows of the first.
	w.mark(tray, 0, -.132, 0, .347, .261, .508, 2)
	for side in [-1, 1]:
		w.mark(tray, side * .165, .041, 0, .019, .107, .52, 1)
		for y in [.003, .064]:
			w.mark(tray, 0, y, side * .253, .347, .045, .017, 1)
		for x in [-.147, .147]:
			w.mark(tray, x, .037, side * .266, .025, .129, .014, 2)
	var colors := ["ce3525", "ee8c1a", "93ae3b", "5d366b", "f5cd39", "e26541"]
	var shade := Color(colors[variety])
	for layer in 2:
		for row in 4 - layer:
			for col in 3 - layer:
				var n: int = 17 * variety + 5 * row + col + layer
				var x: float = (col - 1. + .5 * layer) * .101
				var z: float = (row - 1.5 + .5 * layer) * .109
				var pos := Vector3(x, .052 + layer * .076, z)
				var size := Vector3(.101, .099, .102) * (1. + .036 * sin(n * 7.))
				if variety in [2, 4]:
					size.y *= 1.15
				var skin := shade.lerp(Color("ffe69c"), .073 * (1. + sin(n * 3.)))
				fruit.append([tray * Transform3D(Basis.from_scale(size), pos), skin])
				if layer and n % 2:
					var leaf := Basis(Vector3.BACK, .53 * sin(n)).scaled_local(Vector3(.064, .013, .029))
					fruit.append([tray * Transform3D(leaf, pos + Vector3(.017, .056, 0)), Color("418547")])


# Iron, wood and enamel use the existing eastern market batches. Every
# individual fruit and leaf shares one small mesh, culled as a single stand.
func fruit_batch(w, base: Transform3D, fruit: Array):
	var sphere := SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 5
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = .46
	skin.emission_enabled = true
	skin.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	skin.emission = Color.WHITE
	skin.emission_energy_multiplier = .32
	sphere.material = skin
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = sphere
	mm.instance_count = fruit.size()
	var inverse := base.affine_inverse()
	for i in fruit.size():
		mm.set_instance_transform(i, inverse * fruit[i][0])
		mm.set_instance_color(i, fruit[i][1])
	var batch := MultiMeshInstance3D.new()
	batch.name = "OrchardProduce"
	batch.multimesh = mm
	batch.transform = base
	batch.visibility_range_end = 32.
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(batch)
