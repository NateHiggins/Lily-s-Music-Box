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


func install(ward, native):
	var zones = {}
	for r in ROWS:
		zones.get_or_add(str(r[0]),[]).append(r)
	for node in native.find_children("t*__*", "MeshInstance3D", true, false):
		var tile = str(node.name).get_slice("__",0).trim_prefix("t")
		if zones.has(tile) and node.mesh and node.mesh.get_surface_count()==1:
			open_base(node,zones[tile])
	for batch in native.find_children("Panes_*","MultiMeshInstance3D",true,false):
		lift_glass(batch)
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
const MARKETS = [
	[[-161, 171, 2], [-169, 171, 1], [-155, 177, 4], [-157, 165, 3]],
	[[-229, -15, 1], [-237, -13, 2], [-239, -5, 3]],
	[[229, 77, 4], [233, 71, 1]],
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
