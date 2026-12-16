extends Node3D
## Stream near-field details onto the native sloping city, never onto an assumed flat plane.
const STOCK = [
	"cast_iron",
	"brass",
	"wood_dark",
	"concrete",
	"porcelain",
	"porcelain",
	"porcelain",
	"porcelain"
]
const COLORS = ["392f32", "ab7546", "5a3827", "75675e", "f9a950", "cebb94", "284741", "53efd2"]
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
var v4_streets := false
var garden = {}
var transplants = []
var trimmed = 0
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
var row = preload("res://showcase/ward_row.gd").new()
var listening = preload("res://showcase/ward_listening.gd").new()
var bays = preload("res://showcase/ward_bays.gd").new()
var yard = preload("res://showcase/ward_yard.gd").new()
var galleries = preload("res://showcase/ward_galleries.gd").new()
var railway = preload("res://showcase/plaza_local.gd").new()
var service = preload("res://showcase/ward_service.gd").new()
var paint = preload("res://showcase/ward_paint.gd").new()
var night_shift = preload("res://showcase/ward_night_shift.gd").new()
var blocks = preload("res://showcase/ward_streets.gd").new()
var sockets = []
var calls = preload("res://showcase/ward_calls.gd").new()
var preserved = []
var sidewalk = Marshalls.base64_to_raw(preload("res://showcase/ward_paths.gd").GRID)
var lots_by_tile = {}
var horizon_ids = {}
var stoops = {}
var inspected_lots = {}
var last_pool = Vector3(900, 0, 0)


func install(entrance, body, conductor):
	# V4 owns a session table even on a solo evening. Do not depend on a live seat.
	v4_streets = conductor.demo.get("table") != null
	frame = entrance
	viewer = body
	frame.add_child(self)
	add_child(calls)
	for native in frame.get_parent().get_children():
		if native.name == "CityGreenery":
			index_greenery(native)
		if native.name == "Midground":
			index_blocks(native)
			bays.index(self,native)
		if native.name == "CityFronts":
			for sign in native.data.signs:
				preserved.append(to_local(Vector3(sign.at[0], sign.at[1], sign.at[2])))
	var shells = frame.get_parent().get_node_or_null("CityShells")
	if shells:
		preload("res://showcase/ward_horizon.gd").index_neighbours(self, shells)
	var skyline = frame.get_parent().find_child("CityHorizon", true, false)
	if skyline:
		preload("res://showcase/ward_horizon.gd").inventory(self, skyline)
	for i in 9:
		var pool = OmniLight3D.new()
		pool.light_color = Color("ffbe79")
		pool.omni_range = 10.5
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
		if i in [4, 7]:
			m.emission_enabled = true
			m.emission = m.albedo_color
			m.emission_energy_multiplier = 2.6
		materials.append(m)
	var city = frame.get_parent().get_node_or_null("Midground")
	if city:paint.mount(self,city)
	row.street = self
	row.conductor = conductor
	add_child(row)
	service_run()
	courts()
	plant_lane()
	row.mount()
	relight_corners()
	add_child(blocks)
	blocks.setup(self)
	yard.install(self)
	listening.install(self)
	service.install(self)
	if city:
		galleries.install(self,city)
		night_shift.install(self)
		blocks.add_shift_walks()
	railway.install(self)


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


# Stream one public landing per building, even for row houses sharing a
# trade grid cell. The same wall, clearance and sidewalk tests apply.
func index_blocks(native):
	for i in native.data.colliders.size():
		var box = native.data.colliders[i]
		if minf(box[3], box[5]) < 4. or box[4] < 5.:
			continue
		var center = to_local(native.to_global(Vector3(box[0], box[1], box[2])))
		var half = Vector3(box[3], 0, box[5]) * .5
		if (Vector2(absf(center.x), absf(center.z)) - Vector2(half.x, half.z)).max(Vector2.ZERO).length() > 250.:
			continue
		register_lot(i, center, half)


func register_lot(i, center, half, identity = "", venue = -1):
	# Register on each tile that can see the façade. Otherwise an
	# adjacent tile can put a shutter across the only viable doorway
	# before the block's centre tile streams in.
	var low = (center - half - Vector3(7,0,7)) / 24.
	var high = (center + half + Vector3(7,0,7)) / 24.
	for x in range(floori(low.x), floori(high.x)+1):
		for z in range(floori(low.z), floori(high.z)+1):
			var key = Vector2i(x,z)
			if not lots_by_tile.has(key):
				lots_by_tile[key] = []
			lots_by_tile[key].append([i, center, half, identity, venue])


func open_block(lot):
	var i = lot[0]
	if inspected_lots.has(i):
		return
	var center = lot[1]
	var half = lot[2]
	var axes = [Vector3.BACK, Vector3.RIGHT] if half.z > half.x else [Vector3.RIGHT, Vector3.BACK]
	for axis in axes:
		var across = axis.cross(Vector3.UP)
		var span = absf(across.dot(half)) - 1.72
		for side in [-1, 1]:
			var normal = axis * side
			for offset in [0., .64, -.64, .34, -.34, .97, -.97, .16, -.16, .82, -.82]:
				var at = center + half * normal + across * span * offset
				if Vector2(at.x, at.z).length() > 248. or (absf(at.x)<26. and absf(at.z)<32.):
					continue
				var step = at + normal * 1.45
				step.y = 10.
				var ground = trace(step, step - Vector3.UP * 19.)
				if ground.is_empty() or ground.normal.y < .94 or ground.position.y > 4.8:
					continue
				at.y = ground.position.y
				var eye = at + Vector3.UP * 1.42
				var hit = trace(eye + normal * 1.5, eye - normal * (.32 if i >= 1000 else .12))
				if hit.is_empty():
					continue
				if i >= 2000:
					if not hit.collider.has_meta("retained_city_shell") or str(hit.collider.name).get_slice("__",0) != lot[3]:
						continue
				elif lot[4] >= 0:
					if hit.collider.name != "HorizonCollision" or hit.collider.get_parent().get_meta("v2_city_horizon_building", "") != lot[3]:
						continue
				elif hit.collider.name != "MidgroundCollision" or hit.shape != i:
					continue
				if hit.normal.dot(normal) < .99:
					continue
				frontage(at, normal, absi(hash(Vector2i(i, 1929))), i, lot[4])
				if inspected_lots.has(i):
					return
	if i >= 2000 and fit_house_bell(lot):
		inspected_lots[i] = true
		return
	if stoops.has(i) and ring_stoop(lot, stoops[i]):
		inspected_lots[i] = true
		return
	inspected_lots[i] = false


# Old houses share their trim material across doors and upper windows.
# Fit a speaking tube on the actual public wall rather than blanking out a bay.
func fit_house_bell(lot):
	# The southern house begins above the arcade. Only try its rear elevation.
	var upstairs = lot[3] == "site_nbr_s2"
	for normal in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT]:
		if upstairs and normal != Vector3.BACK:
			continue
		var across = normal.cross(Vector3.UP)
		var span = absf(across.dot(lot[2])) - 1.
		for offset in [0., .42, -.42, .81, -.81, .22, -.22, .64, -.64, .98, -.98]:
			var probe = lot[1] + normal * lot[2] + across * span * offset
			probe.y = 5.25 if upstairs else 1.55
			var hit = trace(probe + normal * 2.4, probe - normal * 2.)
			if hit.is_empty() or hit.normal.dot(normal) < .99:
				continue
			if not hit.collider.has_meta("retained_city_shell") or str(hit.collider.name).get_slice("__",0) != lot[3]:
				continue
			var wall = hit.position
			# Keep clear of the main entrance, the bar, shop lettering and the arcade.
			if absf(wall.x) < 15. and absf(wall.z) < 17.:
				continue
			var reserved = false
			for sign in preserved:
				if Vector2(wall.x - sign.x,wall.z - sign.z).length() < 3.45:
					reserved = true
					break
			if reserved:
				continue
			var porch = wall + normal * 1.71
			porch.y = 1.55
			var foot = trace(porch + Vector3.UP, porch - Vector3.UP * 4.)
			if foot.is_empty() or foot.normal.y < .94 or foot.position.y > .94:
				continue
			var at = foot.position - normal * 1.45
			var eye = at + Vector3.UP * 1.64
			var anchor_height = 5.25 - at.y if upstairs else 1.64
			if upstairs:
				# No freestanding call box across an open footpath.
				if trace(eye, eye - normal * .75).is_empty():
					continue
				if not trace(eye, eye + normal * 1.5).is_empty():
					continue
				eye = at + Vector3.UP * anchor_height
			hit = trace(eye + normal * .2, eye - normal * .55)
			if hit.is_empty() or str(hit.collider.name).get_slice("__",0) != lot[3]:
				continue
			if not trace(eye + normal * .08, eye + normal * 1.5).is_empty():
				continue
			var base = Transform3D(Basis(Vector3.UP, atan2(normal.x,normal.z)),at)
			var site = calls.offer(self,base,absi(hash(Vector2i(lot[0],1929))),lot[0],lot[4])
			if not site:
				continue
			site["stoop"] = .26
			site["anchor_height"] = anchor_height
			fitted[Vector2i(roundi(at.x/4.),roundi(at.z/4.))] = at
			sockets.append(at + normal*.5 + Vector3.UP*1.88)
			# Ribbed walnut case, brass listening grille and illuminated call button.
			mark(base,0,.4,-.14,.86,.8,.25,0)
			mark(base,0,.08,-.12,1.055,.16,.36,0)
			mark(base,0,.173,-.12,.94,.032,.285,1)
			mark(base,0,.715,-.12,.98,.085,.32,1)
			for i in 7:
				mark(base,(i-3)*.1,.435,-.012,.034,.37,.043,1)
			mark(base,0,1.3,-.16,1.04,1.08,.28,2)
			mark(base,0,1.871,-.117,1.16,.075,.43,0)
			mark(base,0,1.928,-.11,1.09,.04,.37,1)
			if upstairs:
				mark(base,0,3.58,-.19,.065,3.34,.066,1)
				mark(base,0,5.23,-.24,.16,.16,.17,0)
			for side in [-1,1]:
				mark(base,side*.49,1.28,.001,.04,1.07,.05,1)
				mark(base,0,1.29+side*.54,.001,1.01,.04,.05,1)
			for i in 5:
				mark(base,-.17,1.02+i*.064,.017,.42-.048*abs(i-2),.024,.055,1)
			mark(base,.25,1.15,.023,.213,.218,.087,1)
			mark(base,.25,1.15,.075,.117,.123,.037,7)
			visiting_card(base,site)
			return true
	return false


# A porch can fill the whole bay of a narrow house. Keep its existing
# door and rail, with a lighted visiting card at the foot of the stairs.
func ring_stoop(lot, stair):
	var at = stair[0]
	var normal = stair[1]
	var step = at + normal * 1.45
	var floor_hit = trace(step + Vector3.UP * 3., step - Vector3.UP * 3.)
	if floor_hit.is_empty() or floor_hit.normal.y < .94:
		return false
	at.y = floor_hit.position.y
	var eye = at + Vector3.UP * 1.64
	var wall = trace(eye + normal * .2, eye - normal * (stair[2]+1.))
	if wall.is_empty() or wall.collider.name != "HorizonCollision":
		return false
	if wall.collider.get_parent().get_meta("v2_city_horizon_building", "") != lot[3]:
		return false
	var base = Transform3D(Basis(Vector3.UP, atan2(normal.x,normal.z)),at)
	var site = calls.offer(self,base,absi(hash(Vector2i(lot[0],1929))),lot[0],lot[4])
	if not site:
		return false
	site["stoop"] = stair[2]
	fitted[Vector2i(roundi(at.x/4.),roundi(at.z/4.))] = at
	sockets.append(at + normal*.5 + Vector3.UP*1.88)
	mark(base, .71, .81, .026, .053, 1.62, .051, 0)
	visiting_card(base * Transform3D(Basis.IDENTITY,Vector3(.71,0,0)),site)
	return true


func visiting_card(base,site):
	mark(base, 0, 1.52, .026, .97, .44, .065, 1)
	mark(base, 0, 1.52, .065, .926, .396, .025, 6)
	mark(base, 0, 1.791, .026, .23, .082, .067, 7)
	for j in 2:
		var label = Label3D.new()
		label.font = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
		label.text = site.title if j==0 else "OPEN   •   " + site.address
		label.pixel_size = .0021
		label.font_size = 45
		label.modulate = Color("ffde93" if j==0 else "76ffdf")
		label.transform = base * Transform3D(Basis.IDENTITY, Vector3(0,1.62-.18*j,.084))
		label.visibility_range_end = 26.
		add_child(label)
		if j==1:
			site.sign = label


func shutter_trade(at, normal, ident):
	if not v4_streets:
		return ident % TRADE.size()
	# Shop centres are six metres apart. Walk all twelve trades along each
	# street rather than using the even bit that already selected a shutter.
	var along = at.z if absf(normal.x) > .5 else at.x
	var bay = floori(along / 6.)
	if normal.x < -.99 and absf(at.x - 133.54) < .06 and bay >= -12 and bay <= -9:
		# Spine & Son's delivery bays, in order beneath the painted gable.
		return [2, 8, 9, 10][bay + 12]
	return posmod(5 * bay + 7 * roundi(at.dot(normal)), TRADE.size())


func frontage(at, normal, ident, lot = -1, venue = -1):
	var base = Transform3D(Basis(Vector3.UP, atan2(normal.x, normal.z)), at)
	if not on_route(at, normal):
		return
	for x in [-1.46, 1.46]:
		for y in [.21, 3.5]:
			var check = base * Vector3(x, y, 0)
			var other = trace(check + normal * .45, check - normal * (.32 if lot >= 1000 else .23))
			if other.is_empty() or other.position.distance_to(check) > (.31 if lot >= 1000 else .1):
				return
	for sign in preserved:
		if Vector2(at.x - sign.x, at.z - sign.z).length() < 3.45:
			return
	var tag = Vector2i(roundi(at.x / 4.), roundi(at.z / 4.))
	if fitted.has(tag):
		return
	for other in fitted.values():
		if other.distance_squared_to(at) < 11.56:
			return
	var site = calls.offer(self, base, ident, lot, venue)
	if lot >= 0:
		if not site:
			return
		inspected_lots[lot] = true
	fitted[tag] = at
	if bays.fit_side_entry(self,base,site):return
	windows += 1
	sockets.append(at + normal * 1.15 + Vector3.UP * 2.68)
	# Enamel address, cast lintel and sill, amber transom and steel flutes.
	var kind = 1 if site else (0 if ident % 2 == 0 else 2)
	mark(base, 0, 1.45, .075, 2.63, 2.86, .145, 0)
	for side in [-1, 1]:
		mark(base, 1.33 * side, 1.55, .144, .19, 3.1, .24, 3)
		mark(base, 1.33 * side, .34, .178, .28, .67, .31, 3)
		mark(base, 1.33 * side, 2.94, .174, .32, .27, .32, 3)
		mark(base, 1.33 * side, 2.25, .342, .152, .31, .122, 4)
	for j in 6:
		mark(base, -1.01 + j * .405, 2.55, .164, .35, .46, .042, 4 if (ident + j) % 5 < 2 else 6)
	var trade = shutter_trade(at, normal, ident) if kind == 0 else 0
	if kind == 0:
		var finish = [2, 0, 6][trade % 3] if v4_streets else 2
		for j in 13:
			mark(base, 0, .12 + j * .17, .165, 2.36, .15, .064, finish)
		if v4_streets:
			# Corrugated doors with edge rails, a kick strip and paired brass pulls.
			mark(base, 0, .109, .21, 2.36, .123, .033, 0)
			for side in [-1, 1]:
				mark(base, side * 1.118, 1.101, .207, .073, 2.2, .031, 0)
				mark(base, side * .559, .567, .21, .319, .108, .032, 0)
				mark(base, side * .559, .592, .247, .259, .031, .057, 1)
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
	label.text = (
		site.title
		if site
		else (TRADE[trade] if kind == 0 else "№  " + str(ident % 498 + 11))
	)
	label.font = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
	label.modulate = Color("ffdc95")
	label.font_size = 56
	label.outline_size = 6
	label.pixel_size = .0046
	label.transform = base * Transform3D(Basis.IDENTITY, Vector3(0, 3.16, .274))
	label.visibility_range_end = 40.
	add_child(label)
	labels.append(label)
	if site:
		for side in [-1, 1]:
			mark(base, side * 1.17, 1.28, .249, .037, 2.36, .056, 7)
		mark(base, 0, 2.55, .232, 2.19, .42, .071, 0)
		var plate = label.duplicate()
		plate.text = "OPEN   •   " + site.address
		plate.transform = base * Transform3D(Basis.IDENTITY, Vector3(0, 2.55, .284))
		plate.modulate = Color("76ffdf")
		plate.pixel_size = .0038
		add_child(plate)
		site.sign = plate
		var paint = [
			"DYES",
			"ICE",
			"BOOKS",
			"CAFE",
			"POST",
			"SUITS",
			"CLOCKS",
			"STEAM",
			"FILES",
			"PRINT",
			"MUSIC",
			"BAGS",
			"GROW", "DANCE", "PRESS", "FILM"
		][site.kind]
		var emblem = label.duplicate()
		emblem.text = paint
		emblem.transform = base * Transform3D(Basis.IDENTITY, Vector3(-.57, 1.59, .238))
		emblem.modulate = Color("ffcd71")
		emblem.pixel_size = .00293
		emblem.visibility_range_end = 15.
		add_child(emblem)
		for s in [-1, 1]:
			for h in [1.31, 1.84]:
				mark(base, s * .57, h, .234, .7, .013, .012, 1)
			mark(base, s * .57, .56, .22, .73, .39, .078, 2 if site.kind % 2 == 0 else 0)
			mark(base, s * .57, .56, .266, .59, .27, .025, 6)
		for f in 5:
			var rise = .18 * sin((f + 1) * (site.kind + 1) * .67)
			mark(base, .57 + .113 * (f - 2), 1.56, .234, .057, .32 + rise, .016, 1)
	trim(base, ident, site != null)


func sample_tile(t, j):
	if j == 15:
		blocks.dress(t)
		for lot in lots_by_tile.get(t, []):
			open_block(lot)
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
	if (
		str(hit.collider.name)
		in ["GroundCollision", "SourceCollision", "MidgroundCollision", "MidgroundGround"]
	):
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
		if wall.collider.name == "HorizonCollision":
			var identity = wall.collider.get_parent().get_meta("v2_city_horizon_building", "")
			if horizon_ids.has(identity):
				var parcel = horizon_ids[identity]
				if not inspected_lots.get(parcel[0], false):
					frontage(at, wall.normal, seed_id, parcel[0], parcel[1])
					if inspected_lots.get(parcel[0], false):
						break
				# Wide blocks can also house their original ground-floor trades.
		frontage(at, wall.normal, seed_id)
		break


func flush(reach = 58.):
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
		d.visibility_range_end = reach
		add_child(d)
	groups.clear()


func advance():
	var p = to_local(viewer.global_position)
	yard.advance(self,p)
	service.animate(self,p)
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
	bays.dress(self)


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
			l.light_energy = 3.35 * (1. - smoothstep(13., 24., p.distance_to(l.position)))


# The old cross streets carry their own telegraph sets. Extend the service
# down 41st without doubling the existing crooks or bridging empty ground.
func service_run():
	var last = Vector3.INF
	var shaft = StaticBody3D.new()
	add_child(shaft)
	shaft.name = "AvenueLine"
	for x in [-235, -202, -168, -125, -93, -52, -19, 17, 52, 92, 123, 167, 200, 234]:
		var at = Vector3(x, 0, 4.05)
		var hit = trace(at + Vector3.UP * 3., at - Vector3.UP * 5.)
		if hit.is_empty() or hit.normal.y < .97:
			continue
		at = hit.position
		if not trace(at + Vector3.UP * .05, at + Vector3.UP * 9.1).is_empty():
			continue
		var base = Transform3D(Basis.IDENTITY, at)
		mark(base, 0, 4.4, 0, .184, 8.8, .184, 2)
		for height in [.22, .67, 2.7, 6.6, 7.66, 8.52]:
			mark(base, 0, height, 0, .205, .083, .205, 0)
		for y in [7.63, 8.39]:
			mark(base, 0, y, 0, .154, .14, 2.11, 2)
			for z in [-.88, -.46, .46, .88]:
				mark(base, 0, y + .14, z, .076, .21, .076, 5)
				mark(base, 0, y + .18, z, .138, .06, .138, 6)
		var shape = CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(.19, 8.8, .19)
		shape.position = at + Vector3.UP * 4.4
		shaft.add_child(shape)
		if last.is_finite() and last.distance_to(at) < 48.:
			for z in [-.88, -.46, .46, .88]:
				var y = 8.62 if absf(z) > .6 else 7.86
				var start = last + Vector3(0, y, z)
				var finish = at + Vector3(0, y, z)
				if not trace(start, finish).is_empty():
					continue
				var prev = start
				for i in range(1, 13):
					var u = i / 12.
					var p = start.lerp(finish, u) - Vector3.UP * (3.8 + z * .62) * u * (1. - u)
					var xf = Transform3D(
						Basis(Quaternion(Vector3.RIGHT, prev.direction_to(p))), prev.lerp(p, .5)
					)
					mark(xf, 0, 0, 0, prev.distance_to(p) + .012, .027, .027, 0)
					prev = p
		last = at
		if x in [-202, -93, -19, 17, 92, 200]:
			mark(base, .67, 3.28, 0, 1.42, .34, .066, 6)
			mark(base, .67, 3.46, 0, 1.44, .024, .079, 5)
			mark(base, .67, 3.10, 0, 1.44, .024, .079, 5)
			for s in [-1, 1]:
				var blade = Label3D.new()
				blade.text = "41ST AVE"
				blade.position = at + Vector3(.67, 3.28, s * .041)
				blade.rotation.y = 0. if s == 1 else PI
				blade.font = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
				blade.font_size = 56
				blade.pixel_size = .0039
				blade.visibility_range_end = 41.
				add_child(blade)
		if abs(x) > 150:
			mark(base, 0, 4.28, .53, .092, .096, 1.24, 0)
			mark(base, 0, 4.08, 1.07, .48, .115, .48, 0)
			mark(base, 0, 3.862, 1.07, .274, .338, .274, 4)
			mark(base, 0, 3.66, 1.07, .338, .092, .338, 0)
			sockets.append(at + Vector3(0, 3.59, 1.07))
		flush()
	print("WARD avenue poles ", shaft.get_child_count())


# Ground collision also exists within sealed blocks. A fitted entrance
# needs a reachable sample on its public side and an unobstructed approach.
func on_route(at, normal, check_body = false):
	var landing = at + normal * 1.45
	if check_body:
		var pose = Transform3D(Basis.IDENTITY, to_global(landing + Vector3.UP * .15))
		if viewer.test_move(pose, Vector3.UP * .05):
			return false
	var x = roundi(landing.x * .5)
	var z = roundi(landing.z * .5)
	for dx in [0, 1, -1]:
		for dz in [0, 1, -1]:
			var index = (z + dz + 128) * 256 + x + dx + 128
			if (sidewalk[index >> 3] & (1 << (index & 7))) == 0:
				continue
			var point = Vector3(2 * (x + dx), at.y, 2 * (z + dz))
			if normal.dot(point - at) < .42 or point.distance_squared_to(landing) > 7.:
				continue
			if not (
				trace(point + Vector3.UP * 1.16, at + normal * .38 + Vector3.UP * 1.16).is_empty()
			):
				continue
			if check_body:
				var ground = trace(
					point + Vector3.UP * (10. - point.y), point - Vector3.UP * (9. + point.y)
				)
				if ground.is_empty() or absf(ground.position.y - at.y) > .35:
					continue
				var start = Transform3D(
					Basis.IDENTITY, to_global(ground.position + Vector3.UP * .08)
				)
				if viewer.test_move(start, global_basis * (landing - ground.position)):
					continue
			return true
	return false


func trim(base, ident, opened):
	# Canvas valances, pressed metal surrounds, conduit and basement vents.
	var stock = ident % 5
	if opened or stock == 1:
		var top = base * Transform3D(Basis(Vector3.RIGHT, .24), Vector3(0, 2.88, .72))
		for i in 13:
			var c = 5 if i % 2 else (6 if stock % 2 else 2)
			mark(top, (i - 6) * .23, 0, 0, .229, .043, 1.13, c)
			mark(base, (i - 6) * .23, 2.677, 1.26, .229, .147, .034, c)
		for s in [-1, 1]:
			mark(base, s * 1.38, 2.71, .74, .035, .052, 1.13, 1)
	elif stock in [2, 4]:
		mark(base, 1.59, 1.71, .162, .082, 3.46, .078, 0)
		for k in 4:
			mark(base, 1.59, .44 + k * .92, .17, .146, .059, .115, 1)
		mark(base, -1.02, .18, .277, .49, .26, .069, 0)
		for k in 4:
			mark(base, -1.02, .089 + k * .062, .311, .43, .018, .027, 1)
	else:
		for k in 9:
			mark(base, (k - 4) * .33, 3.413, .328, .147, .097, .122, 1)


# Surveyed breaks between the 41st Avenue blocks. Keep clear of crossroads,
# tracks and the main entrances. Skip the court if its grade has changed.
const COURTS = [
	[-106, -138],
	[114, -122],
	[-82, -26],
	[162, 60],
	[-204, -34],
	[120, 30],
	[-98, -200],
	[232, 52],
	[-92, 154],
	[168, -102],
	[56, 172],
	[192, -32],
	[-134, -30],
	[128, -186],
	[38, 58],
	[196, 20],
	[-200, 124],
	[-202, 24],
	[104, 164],
	[40, -156],
	[-176, -120],
	[44, -104],
	[90, -22],
	[48, -206],
	[-54, -154],
	[180, 154],
	[-40, 180],
	[-88, 62],
	[-48, -210],
	[-46, 56],
	[40, 222],
	[88, 214],
	[-172, 156],
	[-174, 56],
	[28, -54],
	[98, -216],
	[104, -64],
	[236, -18],
	[120, 120],
	[-154, -166],
	[-230, 56],
	[82, -156],
	[-38, -42],
	[176, -146],
	[-130, 54],
	[202, 116],
	[92, 62],
	[230, -60]
]


func courts():
	var owner_body = StaticBody3D.new()
	owner_body.name = "WardCourts"
	add_child(owner_body)
	for j in COURTS.size():
		var pt = Vector3(COURTS[j][0], 0, COURTS[j][1])
		var hit = trace(pt + Vector3.UP * 25., pt - Vector3.UP * 6.)
		if hit.is_empty() or str(hit.collider.name) != "GroundCollision":
			continue
		pt = hit.position
		var turn = 0. if pt.z < 0 else PI
		var base = Transform3D(Basis(Vector3.UP, turn), pt)
		var mode = j % 3
		var clear = true
		for x in [-1.6, 1.6]:
			var side = base * Vector3(x, 0, 0)
			var curb = trace(side + Vector3.UP * 5., side - Vector3.UP * .19)
			if curb.is_empty() or absf(curb.position.y - pt.y) > .13:
				clear = false
		if not clear:
			continue
		var foot = CollisionShape3D.new()
		foot.shape = BoxShape3D.new()
		foot.shape.size = Vector3(3.23, 2.9, 1.06)
		foot.position = pt + Vector3.UP * 1.45
		owner_body.add_child(foot)
		row.post(j,base)
		mark(base, 0, .025, 0, 3.28, .22, 1.18, 3)
		for s in [-1, 1]:
			mark(base, s * 1.49, 1.48, 0, .104, 2.96, .13, 0)
			for y in [.24, 2.5, 2.76]:
				mark(base, s * 1.49, y, 0, .22, .16, .22, 1)
			mark(base, s * 1.49, 2.66, .29, .24, .36, .23, 4)
		sockets.append(base * Vector3(0, 2.49, 1.04))
		mark(base, 0, 2.96, 0, 3.64, .14, 1.65, 6)
		mark(base, 0, 3.056, 0, 3.38, .077, 1.48, 0)
		mark(base, 0, 2.7, 0, 2.86, .39, .11, 0)
		if mode == 0:
			# Timber waiting bench with windbreak and timetable.
			for k in 9:
				mark(base, 0, .65 + k * .115, -.424, 2.84, .088, .094, 2)
			for k in 6:
				mark(base, 0, .58, k * .133 - .29, 2.84, .081, .108, 2)
			for s in [-1, 1]:
				mark(base, 1.23 * s, .38, 0, .161, .51, .75, 0)
			mark(base, 0, 1.97, -.35, 1.85, .74, .096, 6)
			for k in 6:
				mark(base, 0, 1.72 + k * .096, -.286, 1.62, .017, .018, 5)
		elif mode == 1:
			# After-hours paper kiosk, stacked papers and broadsheet display.
			mark(base, 0, .55, 0, 2.9, 1., 1., 6)
			mark(base, 0, 1.06, 0, 3.09, .084, 1.17, 1)
			mark(base, 0, 1.73, -.39, 2.88, 1.42, .095, 2)
			for k in 5:
				var x = (k - 2) * .535
				mark(base, x, 1.94, -.309, .474, .826, .041, 5)
				for r in 7:
					mark(base, x, 2.21 - r * .085, -.279, .38 if r % 3 else .29, .035, .016, 0)
				for r in 3 + k % 3:
					mark(base, x, 1.15 + r * .051, .19, .469, .046, .51, 5)
		else:
			# Twin glazed telephone booths with fluted spandrel and coin boxes.
			mark(base, 0, 1.36, 0, 2.94, 2.52, .96, 6)
			for s in [-1, 1]:
				for x in 3:
					for k in 4:
						mark(
							base,
							s * (.31 + x * .408),
							1.03 + k * .394,
							.498,
							.35,
							.334,
							.035,
							4 if k == 3 else 2
						)
				mark(base, s * .153, 1.18, .55, .055, .43, .071, 1)
		for s in [-1, 1]:
			var blade = Label3D.new()
			blade.text = ["NIGHT BUS", "EVENING STAR", "TELEPHONE"][mode]
			blade.font = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
			blade.font_size = 56
			blade.pixel_size = .0044
			blade.modulate = Color("ffe5aa")
			blade.visibility_range_end = 35.
			blade.transform = (
				base
				* Transform3D(Basis(Vector3.UP, 0. if s == 1 else PI), Vector3(0, 2.7, s * .081))
			)
			add_child(blade)
		flush()
	print("WARD courts ", owner_body.get_child_count())


func relight_corners():
	# The elevated line shades the enamel even when the gas lamp is on.
	# Reuse the nine nearest local light pools for sign and pavement fill.
	for child in frame.get_parent().get_children():
		if child.name not in ["CityNearFurniture", "Midground"]:
			continue
		for sign_data in child.data.get("signs", []):
			var pt = to_local(Vector3(sign_data.x, sign_data.y, sign_data.z))
			if pt.length() > 251.:
				continue
			sockets.append(pt + Vector3(.81, 3.62, .71))
			var base = Transform3D(Basis.IDENTITY, pt)
			mark(base, 0, 3.47, 0, .161, .095, .161, 1)
			mark(base, 0, 3.56, 0, .113, .112, .113, 4)
		for label in child.find_children("*", "Label3D", true, false):
			if label.global_position.y > 4.6 or label.pixel_size > .0022:
				continue
			if label.text.contains(" AVE") or label.text.ends_with(" ST"):
				label.outline_size = 4
				label.modulate = Color("fff1c1")
	flush()


# Preserve the source catalogue and tree bodies. The greenery runtime makes
# its own MultiMeshes. Only its decorative undergrowth is reshaped here.
func index_greenery(green):
	for draw in green.get_children():
		var kind = draw.get_meta("v2_city_greenery","")
		if kind not in ["shrub","weeds"]:continue
		var batch = draw.multimesh
		var local = global_transform.affine_inverse()*draw.global_transform
		for i in batch.instance_count:
			var item = local*batch.get_instance_transform(i)
			var tile_key = Vector2i(floori(item.origin.x/6.),floori(item.origin.z/6.))
			garden.get_or_add(tile_key,[]).append([draw,i,item,kind])


func plant_lane():
	var wall = Transform3D(Basis.IDENTITY,Vector3(21.53,-.02,-219.2))
	tend_sill({"base":wall,"address":"DYE"},true)


func tend_sill(site,lane=false):
	var base = site.base
	var middle = base*Vector3(0,0,1.1)
	var inverse = base.affine_inverse()
	for x in range(floori((middle.x-1.7)/6.),floori((middle.x+1.7)/6.)+1):
		for z in range(floori((middle.z-1.7)/6.),floori((middle.z+1.7)/6.)+1):
			var bucket = garden.get(Vector2i(x,z),[])
			for i in range(bucket.size()-1,-1,-1):
				var spec = bucket[i]
				var at = inverse*spec[2].origin
				if absf(at.x)>=1.09 or absf(at.y)>=.64 or at.z<=0. or at.z>=(1.72 if lane else 2.3):continue
				bucket.remove_at(i)
				var plant = spec[2]
				var side = -1 if at.x<0. else 1
				if spec[3]=="shrub":
					var cx = 0. if lane else 1.13*side
					var depth = .18 if lane else .385
					var y = .83
					mark(base,cx,y,depth,.612,.205,.226,6)
					mark(base,cx,y+.109,depth,.64,.041,.251,1)
					mark(base,cx,y+.122,depth,.578,.032,.195,2)
					for post in [-.22,.22]:
						mark(base,cx+post,y-.145,depth*.54,.045,.078,depth+.16,0)
						mark(base,cx+post,y-.06,depth+.126,.038,.259,.023,1)
					for j in 5:
						mark(base,cx+(j-2)*.079,y,depth+.121,.031,.086,.017,1)
					plant.origin = base*Vector3(cx,y+.116,depth)
					plant.basis = plant.basis.orthonormalized().scaled(Vector3.ONE*.33)
					transplants.append([site.address,plant.origin])
				else:
					plant.origin = base*Vector3(at.x if lane else side*1.28,at.y,.084 if lane else at.z)
					plant.basis = plant.basis.scaled(Vector3.ONE*.32)
					trimmed += 1
				var draw = spec[0]
				draw.multimesh.set_instance_transform(spec[1],draw.global_transform.affine_inverse()*global_transform*plant)
