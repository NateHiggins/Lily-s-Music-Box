extends Node3D
## Outer curb lines surveyed against the two-metre walking graph. Each entry is
## [fixed axis, first station, last station, side facing the carriageway].
const NORTH_SOUTH = [
	[-232, -72, 76, 1],
	[-204, -28, 134, 1],
	[-190, -146, 64, 1],
	[-178, -116, 60, -1],
	[-150, -154, 118, 1],
	[-136, -154, -86, -1],
	[-138, -80, 94, -1],
	[-104, -158, 12, 1],
	[-96, -208, -122, 1],
	[-80, -216, -120, -1],
	[-24, 20, 102, 1],
	[-4, -194, -130, 1],
	[4, -240, -198, -1],
	[-4, -128, -94, 1],
	[-4, 110, 202, 1],
	[6, 192, 238, -1],
	[24, -70, -6, 1],
	[40, -150, -46, 1],
	[66, -212, -88, 1],
	[78, -210, -28, -1],
	[100, -72, 2, 1],
	[136, 18, 120, 1],
	[148, 18, 120, -1],
	[148, -122, -18, -1],
	[172, 0, 170, 1],
	[176, -140, -24, 1],
	[194, -142, -22, 1],
	[206, -120, -22, -1],
	[204, 8, 102, -1],
	[230, -74, 70, -1]
]
const EAST_WEST = [
	[-212, -118, -38, 1],
	[-208, 38, 124, 1],
	[-188, -150, -38, -1],
	[-184, 10, 160, -1],
	[-158, -148, -38, 1],
	[-154, 38, 106, 1],
	[-124, -136, -38, -1],
	[-120, 38, 148, -1],
	[-96, -6, 76, 1],
	[-84, -146, 40, -1],
	[-84, 82, 148, 1],
	[-48, 18, 76, -1],
	[-34, -144, -80, 1],
	[-20, -234, -154, 1],
	[-18, 78, 194, -1],
	[-4, 78, 138, 1],
	[0, -232, -174, -1],
	[24, 78, 142, -1],
	[56, -168, -66, 1],
	[58, 92, 202, 1],
	[64, -202, -58, -1],
	[64, 28, 140, -1],
	[100, -134, 136, 1],
	[160, -178, -38, 1],
	[160, 38, 182, 1],
	[188, -128, -38, -1],
	[192, 10, 130, -1],
	[224, 10, 96, -1]
]
# First is the day driver. Keep the cars on the east lane narrow enough
# for the tree opposite the bend. Kind 14 carries a local pressing.
const SHIFTS = [[2,1,14,0], [0,2,1], [1,0], [0,1,0], [2,14], [1,0], [6,0,1], [1,14]]
const MOTORS = [
	[-184, -148, 54],
	[-143, -150, -18],
	[-143, 32, 100],
	[72, -205, -97],
	[143, 26, 116],
	[200, -116, -30],
	[0, 118, 229],
	[0, -230, -142]
]
# Quiet shop rows with a clear two-way 20 m walk in the player survey.
# Keep these after the original routes so the existing casts keep their beats.
const SIDE_BACK = [
	Vector2i(-170, 124), Vector2i(-36, 178), Vector2i(-38, -190), Vector2i(-36, -148),
	Vector2i(198, 120), Vector2i(-10, 202), Vector2i(140, 184), Vector2i(150, -144),
	Vector2i(-174, 78), Vector2i(226, 84), Vector2i(-208, -62), Vector2i(112, 120),
	Vector2i(-170, -156), Vector2i(-62, -26), Vector2i(-60, -64), Vector2i(-4, 230),
	Vector2i(-226, -86),
]
const SIDE_RIGHT = [
	Vector2i(52, 138), Vector2i(-38, 138), Vector2i(-94, 138), Vector2i(138, 136),
	Vector2i(-42, -46), Vector2i(14, 138), Vector2i(36, -236), Vector2i(-50, 66),
	Vector2i(-22, -118), Vector2i(-132, 138), Vector2i(48, -18), Vector2i(74, 138),
	Vector2i(132, -158), Vector2i(98, -138), Vector2i(102, 214), Vector2i(-198, -124),
	Vector2i(110, -58), Vector2i(-192, 138), Vector2i(-72, 138), Vector2i(190, 94),
	Vector2i(-26, -182), Vector2i(-44, -32), Vector2i(40, 238), Vector2i(-138, 194),
]
# Surveyed hard paving outside both Songposts, the work box and the terrace.
const APRONS = [
	Rect2(-40.8, 36., 13.3, 15.9),
	Rect2(-167.6, 169.1, 13.2, 11.8),
	Rect2(-102.3, -205., 12.6, 16.),
	Rect2(-81., 178., 30., 10.)
]
const EXTRAS = [25, 27, 22, 21, 26, 28, 29]
const Shifts = preload("res://showcase/neighbour_shifts.gd")
var ward
var green
var crook
var stations = {}
var paving = {}
var swept := 0
var posts = []
var tall_fittings = []
var obstacles = []
var routes = []
var walkers = {}
var neighbour = -1
var dancer = -1
var dance_time = 0.
var last_beat = 0.
var next_dance = 0.
var partner_origin = Vector3.ZERO
var mirror = 0.
var dancing_at
var suggestion
var recent_tips = []
var visited = {}
var motors = []
var timetable
var clock = 0.
var refresh = 0.
var beds = 0
var flowers = preload("res://showcase/ward_flowers.gd").new()
var hardware = {}
var castings = preload("res://showcase/ward_castings.gd").new()
var boxes = 0
var poles = {}
var wires = 0
# Keep the approaches to workroom doors free, including across tile seams.
const LANDINGS = [
	Vector2i(-189, -51),
	Vector2i(-149, -45),
	Vector2i(-103, -99),
	Vector2i(-103, -3),
	Vector2i(147, 105),
	Vector2i(205, -97),
	Vector2i(205, -63),
	Vector2i(-113, -85),
	Vector2i(-215, -1),
	Vector2i(129, 161),
	Vector2i(21, 223),
	Vector2i(27, 223)
]
var last = Vector3.INF


func setup(owner_ward):
	ward = owner_ward
	var world = ward.row.conductor.demo.world
	fittings(world)
	castings.survey(self,world)
	green = world.find_child("CityGreenery", true, false)
	var lamps = world.find_child("StreetLamps", true, false)
	if lamps:
		for lamp in lamps.get_children():
			if lamp is MeshInstance3D:
				crook = lamp.mesh
				posts.append(to_local(lamp.global_position))
				tall_fittings.append(posts.back())
	for line in NORTH_SOUTH:
		plan(line, false)
	for line in EAST_WEST:
		plan(line, true)
	# Use the raised, existing pavements of 41st. Stay behind the curb stock.
	for x in [-120, -95, -53, -32, 51, 93, 119]:
		for z in [2.72, 16.48]:
			routes.append([Vector3(x, 0, z), Vector3.RIGHT])
	for point in SIDE_BACK:
		routes.append([Vector3(point.x,0,point.y),Vector3.BACK])
	for point in SIDE_RIGHT:
		routes.append([Vector3(point.x,0,point.y),Vector3.RIGHT])
	var traffic = world.period_traffic
	if traffic and traffic._kinds.size() >= 3:
		for i in MOTORS.size():
			motor(traffic, MOTORS[i], i, SHIFTS[i][0])
		# Stagger a second shift and put an extra car on longer service blocks.
		# Keep the first eight indices stable for lights, poses and route probes.
		for i in MOTORS.size():
			var line = MOTORS[i]
			var span = line[2]-line[1]
			var count = SHIFTS[i].size()
			var loop = (span+PI*lane_radius(line))*2.
			for j in range(1,count):
				motor(traffic,line,motors.size(),SHIFTS[i][j])
				motors.back().travel = motors[i].travel + j*loop/count
		for car in motors:
			for other in motors:
				if car.index!=other.index and car.line==other.line:
					car.peers.append(other.index)


# Append after the surveyed service routes to preserve their casting and timing.
# The shorter western walk turns before the solid side of the subway kiosk.
var centre_routes = []
var shift_walks = {}
var window_gaze = {}


func add_centre_routes():
	for lane in [[-15.45, 6.5, 2.72], [29.5, 9.44, 16.48]]:
		for offset in [0., -.36, .36]:
			var middle = Vector3(lane[0], 0., lane[2] + offset)
			if clear_pavement(middle, lane[1]):
				centre_routes.append(routes.size())
				routes.append([middle, Vector3.RIGHT, lane[1]])
				break


# Fit short counterflow walks after stands and service lanes have been placed.
# Append only. Earlier indices choose outfits, schedules and the music partner.
func add_shift_walks():
	shift_walk("farNorth", -226., 8.6, [-4.15, -3.77, -4.53], Vector3.LEFT)
	shift_walk("backLane", 171., 7.4, [-38.8, -39.7, -40.8], Vector3.RIGHT)
	shift_walk("backLane", 180., 8., [-46.2, -44.6, -43.1], Vector3.LEFT)
	shift_walk("farEast", 75., 6.8, [231., 230.6, 231.4], Vector3.RIGHT)
	shift_walk("farEast", 72., 7.7, [223.6, 222.7, 224.4], Vector3.LEFT)


func shift_walk(block, z, length, tracks, gaze):
	for reach in [length, length - 2.]:
		for x in tracks:
			var centre = Vector3(x, 0., z)
			# Keep a full stride to spare before the outer turning line.
			if Vector2(x, absf(z) + reach).length() >= 246.:
				continue
			if not clear_pavement(centre, reach, Vector3.BACK):
				continue
			var free = true
			for route in routes:
				if absf(route[1].z) < .9 or absf(route[0].x - x) > 1.2:
					continue
				if absf(route[0].z - z) < reach + 10.:
					free = false
					break
			if free:
				var index = routes.size()
				shift_walks.get_or_add(block, []).append(index)
				window_gaze[index] = gaze
				routes.append([centre, Vector3.FORWARD, reach])
				return


func clear_pavement(middle, reach, axis = Vector3.RIGHT):
	var end = axis * reach
	for y in [.35, 1.44]:
		var at = middle + Vector3.UP * y
		if ward.trace(at - end, at + end):
			return false
	for j in range(-20, 21):
		if not ground(middle + end * (j / 20.)):
			return false
	var side = axis.cross(Vector3.UP)
	for fixture in obstacles + posts + ward.galleries.supports:
		var offset = fixture - middle
		if absf(side.dot(offset)) < .61 and absf(axis.dot(offset)) < reach + .61:
			return false
	if axis == Vector3.BACK:
		# Also check both shoulders against curb rails, windows and awning posts.
		for sign_of_side in [-1., 1.]:
			var shoulder = middle + side * (.37 * sign_of_side) + Vector3.UP
			if ward.trace(shoulder - end, shoulder + end):
				return false
	return true


func plan(line, across):
	var forward = Vector3.RIGHT if across else Vector3.BACK
	var facing = (Vector3.BACK if across else Vector3.RIGHT) * line[3]
	var start = facing * line[0] * line[3]
	var length = 0
	for t in range(line[1], line[2], 2):
		var p = start + forward * (t + 1)
		var key = Vector2i(int(p.x), int(p.z))
		var clear = p.length() < 245. and not (absf(p.z - 9.5) < 6. and p.x > -150. and p.x < 147.)
		for road in MOTORS:
			if absf(p.x - road[0]) < 3.95 and p.z > road[1] - 4. and p.z < road[2] + 4.:
				clear = false
		for end in [p - forward, p + forward]:
			var index = (int(end.z * .5) + 128) * 256 + int(end.x * .5) + 128
			if (ward.sidewalk[index >> 3] & (1 << (index & 7))) == 0:
				clear = false
		for offset in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if paving.has(key + offset):
				clear = false
		if not clear:
			length = 0
			continue
		paving[key] = true
		var tile = Vector2i(floori(p.x / 24.), floori(p.z / 24.))
		var n = floori(t * .5) + absi(line[0])
		stations.get_or_add(tile, []).append([p, facing, n])
		length += 2
		if length == 24:
			var middle = p - forward*11.
			# The timber upright outside Sunday Best cuts across the old
			# centreline. Pass on the sheltered side of the iron columns.
			if middle == Vector3(-116,0,188):
				middle.z = 190.65
			routes.append([middle, forward])
			length = 0


func ground(at):
	var hit = ward.trace(at + Vector3.UP * 1.8, at - Vector3.UP * 5.)
	if hit.is_empty() or hit.normal.y < .96 or hit.position.y > .22:
		return {}
	return hit


# North and south pitches between intersections, away from the venue doors.
# Positive entries are market stands, negatives are planters, zero is ironwork.
const PITCHES = [
	[-129, 1, -1], [-112, -1, 1], [-104, 1, 0], [-91, 1, -1], [-86, -1, 0],
	[-61, 1, 2], [-55, -1, -1], [-46, 1, 0], [-38, 1, -1], [-31, -1, 0],
	[39, 1, -1], [46, -1, 0], [56, -1, 3], [60, 1, -1], [85, 1, 0],
	[91, -1, -1], [101, 1, 4], [109, -1, 0], [123, 1, -1], [131, -1, -1]
]
var stands = 0
var boards = []
var listing
var edition = 0


func avenue(tile):
	for pitch in PITCHES:
		var x = pitch[0]
		var side = pitch[1]
		var pos = Vector3(x, 0, 4. if side > 0 else 15.15)
		if Vector2i(floori(pos.x / 24.), floori(pos.z / 24.)) != tile:
			continue
		var hit = ground(pos)
		if hit.is_empty() or posts.any(func(q): return q.distance_squared_to(hit.position) < 2.25):
			continue
		obstacles.append(hit.position)
		var foot = Transform3D(Basis(Vector3.UP, 0. if side > 0 else PI), hit.position)
		var clear = true
		for dx in [-.92, 0., .92]:
			var at = foot * Vector3(dx, 0., 0.)
			var surface = ground(at)
			if surface.is_empty() or absf(surface.position.y - at.y) > .06 or not ward.trace(at + Vector3.UP*.12, at + Vector3.UP*2.55).is_empty():
				clear = false
				break
		if not clear:
			continue
		if pitch[2] > 0:
			stand(foot, pitch[2])
		elif pitch[2] == 0:
			street_box(foot, absi(x))
		elif green:
			planter(foot, x)


func stand(base, style):
	stands += 1
	for side in [-1, 1]:
		for music in [false, true]:
			var board = base * Transform3D(Basis(Vector3.UP, PI if side < 0 else 0.), Vector3(0, 1.71 if music else .52, side*.394))
			ward.mark(board, 0, 0, 0, 1.56, .35, .05, 1)
			ward.mark(board, 0, 0, .025, 1.51, .31, .025, 6 if music else 0)
			var label = ward.row.title(self, "", Vector3.ZERO, 1.)
			label.transform = board * Transform3D(Basis.IDENTITY, Vector3(0, 0, .043))
			label.visibility_range_end = 16.
			label.modulate = Color("ffda92" if music else "fff3d7")
			boards.append({"base": board, "music": music, "label": label, "site": null, "edition": -1, "stock_size": -1})
	var paint = [6, 2, 0, 6][style-1]
	# Enamel case, corner stiles, two pitched canvas leaves with scalloped trim.
	ward.mark(base, 0, .53, 0, 1.76, .82, .72, paint)
	for x in [-.82, .82]:
		for z in [-.31, .31]:
			ward.mark(base, x, 1.04, z, .059, 2.08, .059, 1)
	for side in [-1, 1]:
		for y in [.19, .85, .96]:
			ward.mark(base, 0, y, .37*side, 1.82, .04, .049, 1)
		var slope = base * Transform3D(Basis(Vector3.RIGHT, side*.36),Vector3(0,2.21,side*.29))
		for i in 11:
			var x = (i-5)*.19
			var color = paint if i%2 else 5
			ward.mark(slope, x, 0, 0, .19, .05, .64, color)
			ward.mark(base, x, 2.04, .574*side, .19, .16, .035, color)
			ward.mark(base, x, 1.95, .574*side, .135, .046, .035, color)
		ward.mark(base, 0, 1.87, .29*side, .59, .065, .06, 4)
	# Tiered display trays. Greens and cut foliage alternate with bound papers.
	for i in [-1, 0, 1]:
		var rise = .96 + (.10 if i==0 else 0.)
		ward.mark(base, i*.56, rise, 0, .53, .14, .65, 2)
		if style%2 and green:
			stock(green.leaf_meshes[green.data.stock_names.shrub[0]], base * Transform3D(Basis(Vector3.UP, float(i)).scaled(Vector3.ONE*.58), Vector3(i*.56, rise+.06, 0)))
		else:
			for j in range(3 + posmod(i + style, 4)):
				ward.mark(base, i*.56, rise+.09+.041*j, 0, .45, .038, .5, 5 if j%2 else 3)
			ward.mark(base, i*.56, rise+.17, .252, .039, .18, .01, 0)


# Native undergrowth predates the added sidewalks and motor routes.
func _hardstanding(at):
	var point = Vector2(at.x, at.z)
	for apron in APRONS:
		if apron.has_point(point):
			return true
	for lane in MOTORS:
		if absf(at.x - lane[0]) < 3.1 and at.z > lane[1] - 3. and at.z < lane[2] + 3.:
			return true
	var key = Vector2i(roundi(at.x), roundi(at.z))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			if paving.has(key + Vector2i(dx, dz)):
				return true
	return false


func _sweep(tile):
	# Six-metre garden buckets divide a streamed tile exactly. Only the
	# local draw changes. A later shop can still claim the original shrub
	# for its window box in tend_sill. Trees and planted beds are separate.
	for x in range(tile.x * 4, tile.x * 4 + 4):
		for z in range(tile.y * 4, tile.y * 4 + 4):
			for spec in ward.garden.get(Vector2i(x, z), []):
				if not _hardstanding(spec[2].origin):
					continue
				var batch = spec[0].multimesh
				var root = batch.get_instance_transform(spec[1])
				root.origin.y -= .06
				root.basis = root.basis.scaled(Vector3.ONE * .001)
				batch.set_instance_transform(spec[1], root)
				swept += 1


func dress(tile):
	if ward.v4_streets:
		_sweep(tile)
	avenue(tile)
	for piece in castings.stock.get(tile, []):
		castings.fit(ward,piece[0],piece[1])
	for entry in stations.get(tile, []):
		var p = entry[0]
		var facing = entry[1]
		var n = entry[2]
		var hit = ground(p)
		if hit.is_empty():
			continue
		var up = hit.normal
		var side = up.cross(facing).normalized()
		var base = Transform3D(Basis(side, up, side.cross(up)), hit.position)
		# Scored flags, light granite nosing and cast drain grilles.
		ward.mark(base, 0, -.014, 0, 1.985, .085, 2.24, 3)
		ward.mark(base, 0, -.012, 1.19, 1.987, .10, .15, 5)
		if posmod(n, 4) == 1:
			ward.mark(base, 0, .032, .84, .69, .016, .33, 0)
			for j in 8:
				ward.mark(base, j * .08 - .28, .044, .84, .03, .014, .31, 3)
		var beat = posmod(n, 10)
		if beat not in [0, 2, 4, 7]:
			continue
		var footing = base * Vector3(0, .03, .88)
		if Vector2i(roundi(footing.x), roundi(footing.z)) in LANDINGS:
			continue
		if not ward.trace(footing + Vector3.UP * .1, footing + Vector3.UP * 4.6).is_empty():
			continue
		obstacles.append(footing)
		var foot = Transform3D(Basis(Vector3.UP, atan2(facing.x, facing.z)), footing)
		if beat == 0 and crook:
			if posts.any(func(q): return q.distance_squared_to(footing) < 60.):
				continue
			stock(crook, foot)
			posts.append(footing)
			tall_fittings.append(footing)
			ward.sockets.append(foot * Vector3(0, 3.68, .84))
			# Enamel direction paddles with a brass rim and porcelain arrow.
			ward.mark(foot, .43, 2.59, 0, .91, .23, .05, 1)
			ward.mark(foot, .43, 2.59, 0, .88, .20, .06, 6)
			ward.mark(foot, .44, 2.59, 0, .61, .031, .07, 5)
			for tilt in [-.64, .64]:
				var arrow = foot * Transform3D(Basis(Vector3.BACK, tilt), Vector3(.68, 2.59, 0))
				ward.mark(arrow, 0, 0, 0, .19, .03, .075, 5)
		elif beat == 2:
			if posmod(n, 20) == 2 and absf(p.x) > 35.:
				utility(foot)
			else:
				street_box(foot, n)
		elif beat == 4 and green:
			planter(foot, n)
		elif beat == 7 and posmod(n, 30) != 7:
			street_box(foot, n + 10)
		elif beat == 7:
			# Slatted bench, iron legs and back rail.
			for j in [-.61, .61]:
				ward.mark(foot, j, .22, 0, .078, .44, .41, 0)
				ward.mark(foot, j, .63, .20, .067, .51, .066, 0)
			for j in 4:
				ward.mark(foot, 0, .45, j * .115 - .18, 1.65, .06, .105, 2)
			for j in 2:
				ward.mark(foot, 0, .69 + .13 * j, .16, 1.65, .11, .05, 2)


func planter(foot, n):
	ward.mark(foot, 0, .18, 0, 1.49, .36, .59, 6)
	ward.mark(foot, 0, .34, 0, 1.56, .06, .64, 1)
	ward.mark(foot, 0, .38, 0, 1.48, .04, .56, 2)
	for j in [-1, 0, 1]:
		var plant = green.leaf_meshes[green.data.stock_names.shrub[0]]
		stock(
			plant,
			(
				foot
				* Transform3D(
					Basis(Vector3.UP, float(j + n)).scaled(Vector3.ONE * .59),
					Vector3(.45 * j, .37, 0)
				)
			)
		)
	flowers.scatter(self,foot,n)
	beds += 1


func stock(mesh, pose):
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.transform = pose
	node.visibility_range_end = 57.
	add_child(node)
	return node


func motor(traffic, line, i, kind):
	var spec = traffic._kinds[kind if kind<traffic._kinds.size() else 0]
	var car = Node3D.new()
	add_child(car)
	car.hide()
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = traffic._batches[spec.stock].multimesh.mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_color(0, Color("ad6022") if i % 2 == 0 else Color("234442"))
	var shell = MultiMeshInstance3D.new()
	shell.multimesh = mm
	car.add_child(shell)
	for wheel in spec.wheels:
		var tyre = MeshInstance3D.new()
		tyre.mesh = traffic._batches[wheel.stock].multimesh.mesh
		tyre.position = Vector3(wheel.at[0], wheel.at[1], wheel.at[2])
		tyre.scale = Vector3(1, 1, wheel.width) * wheel.radius * 2.
		car.add_child(tyre)
	for seat in spec.get("figures",[]):
		var rider = MeshInstance3D.new()
		rider.mesh = traffic._batches.figure.multimesh.mesh
		rider.position = Vector3(seat[0],seat[1],seat[2])
		car.add_child(rider)
	var shoulder = spec.signal_arm
	var arm = MeshInstance3D.new()
	arm.mesh = traffic._batches.signal_arm.multimesh.mesh
	arm.position = Vector3(shoulder[0],shoulder[1],shoulder[2])
	arm.hide()
	car.add_child(arm)
	var voice = AudioStreamPlayer3D.new()
	voice.stream = traffic._streams[spec.voice]
	voice.bus = "World"
	voice.unit_size = 7.
	voice.max_distance = 36.
	voice.position.y = .94
	car.add_child(voice)
	var beam = SpotLight3D.new()
	var lights = preload("res://scripts/building/orison_v2_street_vehicle_lights.gd")
	var profile = lights.character(57+i)
	beam.position = Vector3(spec.extent[1],lights.HEADLAMP.height,profile[2])
	beam.rotation = Vector3(-lights.HEADLAMP.dip,-PI*.5+profile[1],0.)
	beam.light_color = lights.HEADLAMP.colour
	beam.spot_range = lights.HEADLAMP.range
	beam.spot_angle = lights.HEADLAMP.angle
	beam.light_specular = .3
	beam.hide()
	car.add_child(beam)
	motors.append({
		"peers":[],"queued":false,"radio":null,
		"car":car,"spec":spec,"line":line,"travel":(line[2]-line[1])*.36,"speed":4.,
		"voice":voice,"beam":beam,"arm":arm,"energy":profile[0]*lights.HEADLAMP.energy,
		"traffic":traffic,"warned":false,"brake":false,"signal":"","index":i
	})
	if spec.id=="broadcast_car":
		var horn = AudioStreamPlayer3D.new()
		horn.bus = "World"
		horn.unit_size = 5.
		horn.max_distance = 16.
		horn.volume_db = -9.
		horn.position.y = 2.1
		car.add_child(horn)
		motors.back().radio = horn


func lane_radius(line):
	# Parked cabs leave only 2.48 m each side of the central avenue.
	# The sidecar's outer tyre runs 1.05 m to the right of its frame.
	if line[0]==0:return 1.23
	# Keep the west fender inside the tree at (69.433, -194.249).
	return 1.40 if line[0]==72 else 1.65


func road_pose(line,travel):
	var radius = lane_radius(line)
	var span = line[2]-line[1]
	var half = span+PI*radius
	var u = fposmod(travel,half*2.)
	var sign_ = 1. if u<half else -1.
	u = fposmod(u,half)
	var turn = maxf(0.,u-span)/radius
	var x = line[0]-sign_*radius*cos(turn)
	var z = (line[1] if sign_>0. else line[2])+sign_*(minf(u,span)+radius*sin(turn))
	return Transform3D(Basis(Vector3.UP,(-PI*.5 if sign_>0. else PI*.5)+turn),Vector3(x,0,z))


func drive(m, delta, p, shared = false):
	var line = m.line
	var car = m.car
	var voice = m.voice
	if absf(p.x-line[0])>65. or p.z<line[1]-65. or p.z>line[2]+65.:
		car.hide()
		if m.radio and m.radio.stream:m.radio.stream = null
		if voice.playing:voice.stop()
		return
	# Evaluate against the actual lane even on the first frame in range.
	# Check the swept nose on the bends as well as the straight ahead.
	var before = road_pose(line,m.travel)
	var gap = before.affine_inverse()*p
	var front = float(m.spec.extent[1])
	var radius = lane_radius(line)
	var span = line[2]-line[1]
	var remaining = span-fposmod(m.travel,span+PI*radius)
	var brake = m.brake if shared else false
	if not shared and absf(p.y)<2.2 and before.origin.distance_squared_to(p)<49.:
		if remaining>5.:
			brake = gap.x>0. and gap.x<front+3.6 and absf(gap.z)<1.62
		else:
			for j in 8:
				var future = road_pose(line,m.travel+j*.46).affine_inverse()*p
				if future.x>0. and future.x<front+.44 and absf(future.z)<1.62:
					brake = true
					break
	if brake and not m.warned and m.speed>1. and (not shared or gap.length_squared()<81.):
		var policy = get_node_or_null("/root/AudioPolicy")
		if policy and policy.has_method("present_3d"):
			var cue = m.traffic._classes[m.spec["class"]].warning
			policy.present_3d(StringName(cue),to_global(before.origin+Vector3.UP),.54,StringName("outer_car_%d"%m.index))
		m.warned = true
	if gap.length_squared()>81.:m.warned=false
	if shared:
		_show_motor(m, p, remaining)
		return
	m.brake = brake
	var target = 0. if brake else clampf(2.+remaining*.48,2.,5.)
	# Use distance along the circuit, so a vehicle in the opposite lane
	# never becomes the leader just because it passes the driver's window.
	var room = INF
	var loop = (span+PI*radius)*2.
	for index in m.peers:
		var leader = motors[index]
		var clear = fposmod(leader.travel-m.travel,loop) - front + leader.spec.extent[0]
		room = minf(room,clear-1.65)
	m.queued = room<2.8
	target = minf(target,maxf(0.,room*1.34))
	m.speed = move_toward(m.speed,target,delta*(7. if brake or m.queued else 2.))
	m.travel += minf(m.speed*delta,maxf(0.,room))
	_show_motor(m, p, remaining)


func _show_motor(m, p, remaining):
	var car = m.car
	var voice = m.voice
	var pose = road_pose(m.line,m.travel)
	var distance = p.distance_to(pose.origin)
	var hit = ground(pose.origin) if distance<64. else {}
	car.visible = not hit.is_empty()
	if not car.visible or distance>=36.:
		if voice.playing:voice.stop()
	if m.radio:
		var song = ward.calls.pressing.stream
		if not car.visible or distance>=16. or not song or ward.calls.roost.active or castings.line:
			if m.radio.stream:m.radio.stream = null
		elif m.radio.stream!=song:
			m.radio.stream = song
			m.radio.play()
	if not car.visible:return
	car.transform = Transform3D(Basis(Quaternion(Vector3.UP,hit.normal))*pose.basis,hit.position)
	for i in m.spec.wheels.size():
		var wheel = m.spec.wheels[i]
		var steer = .42 if remaining<=0. and wheel.at[0]>.2 else 0.
		var roll = m.travel / wheel.radius
		if timetable and timetable.authoritative:
			# Keep the wheel phase precise even in a club that has run for days.
			roll = fposmod(roll, TAU)
		car.get_child(i+1).rotation = Vector3(0.,steer,-roll)
	m.signal = "stop" if m.brake or m.queued else ("left" if remaining<6. else "")
	m.arm.visible = m.signal!=""
	if m.arm.visible:m.arm.rotation.x = m.traffic.SIGNAL_POSES[m.signal]
	if distance<36.:
		voice.pitch_scale = lerpf(.53,1.02,m.speed/5.)
		voice.volume_db = lerpf(-24.,-14.,m.speed/5.)
		if not voice.playing:voice.play()
	var schedule = m.traffic.data.schedule
	var light = m.traffic.lamp_factor(m.traffic._now,schedule.dusk,schedule.dawn)
	m.beam.light_energy = light*m.energy*(1.-smoothstep(30.,46.,distance))
	m.beam.visible = m.beam.light_energy>.01


func crowd(p):
	for i in walkers.keys():
		if p.distance_squared_to(routes[i][0]) > 49. * 49.:
			walkers[i].node.queue_free()
			walkers.erase(i)
	var nearby = []
	for i in routes.size():
		if p.distance_squared_to(routes[i][0]) < 42. * 42.:
			nearby.append(i)
	nearby.sort_custom(
		func(a, b): return p.distance_squared_to(routes[a][0]) < p.distance_squared_to(routes[b][0])
	)
	var company = ward.row.conductor.neighbours
	for i in nearby:
		if walkers.size() >= 10:
			break
		if walkers.has(i):
			continue
		var k = EXTRAS[i % EXTRAS.size()]
		var node = ward.row.cast(
			self, "toon_" + company.TYPES[k], routes[i][0], company.resident_scale(k)
		)
		if not node.get_child_count():
			node.queue_free()
			continue
		var draw = node.get_child(0)
		draw.set_instance_shader_parameter("manner", float(k))
		draw.set_instance_shader_parameter("variation", float(i % 3))
		draw.extra_cull_margin = 1.
		walkers[i] = {
			"node": node, "draw": draw, "time": clock + i * 7.28, "speed": 1., "reply": 0., "yield_to": 0., "slide": 0., "blocked": 0.
		}


# One passerby takes four beats, in place on their own path. Face them and
# sidestep to lead the sway. Asking the way still wins the hand gesture.
func hear_session(roost, delta, p):
	if dancer >= 0:
		# A post between the camera and the birds should not end a duet.
		# The listener already has a clear view of the sign.
		var nearby = p.distance_squared_to(dancing_at.base.origin)<12.*12.
		if nearby and dancing_at.voices and walkers.has(dancer) and (not roost.active or roost.active == dancing_at):
			var beat = ward.row.b if ward.row.busy else roost.phase(dancing_at)
			var elapsed = beat-last_beat
			dance_time -= elapsed if elapsed>0. and elapsed<.5 else delta*1.84
			last_beat = beat
			var actor = walkers[dancer]
			var at = actor.node.position
			var together = at.distance_squared_to(p)<10.24 and neighbour==dancer and actor.reply<=0.
			if together and partner_origin == Vector3.ZERO:
				partner_origin = p
			if not together:
				partner_origin = Vector3.ZERO
			var lead = 0.
			if together:
				var side = Vector3.UP.cross(at-partner_origin).normalized()
				lead = clampf((p-partner_origin).dot(side)*2.1,-1.,1.)
			mirror = move_toward(mirror, lead, 6.*delta)
			if actor.node.visible and (dance_time>0. or together) and actor.reply<=0.:
				return
		if walkers.has(dancer):
			walkers[dancer].draw.rotation.z = 0.
		dancer = -1
		dancing_at = null
		mirror = 0.
		partner_origin = Vector3.ZERO
		next_dance = clock + 3.
	if not roost.active or clock<next_dance:
		return
	next_dance = clock + .24
	var stage = roost.active
	var best = 6.3
	for i in walkers:
		var a = walkers[i]
		if not a.node.visible or a.reply>0.:
			continue
		var at = a.node.position
		var d = at.distance_to(stage.base.origin)
		if d>=best or stage.base.basis.z.dot(at-stage.base.origin)<.85:
			continue
		# Keep the dancer visible from the street side. These fixtures are
		# render-only, so a normal physics ray cannot see them.
		var obstructed = false
		for fixture in tall_fittings:
			if fixture.distance_squared_to(at)>9.:
				continue
			var local = stage.base.basis.inverse()*(fixture-at)
			if absf(local.x)<.75 and local.z>-.28 and local.z<2.65:
				obstructed = true
				break
		if obstructed or not ward.trace(at+Vector3.UP,stage.sign.position+stage.base.basis.z*.26).is_empty():
			continue
		best = d
		dancer = i
	if dancer>=0:
		dancing_at = stage
		dance_time = 4.
		last_beat = ward.row.b if ward.row.busy else roost.phase(stage)


# Choose a side once per encounter. Hold it until the player has passed,
# so two people trying to give way do not mirror one another forever.
func passing_side(start, side, p):
	var sign_first = -1. if side.dot(p-start)>0. else 1.
	for sign_dir in [sign_first,-sign_first]:
		var edge = start + side*sign_dir*.87
		if clear_step(start, edge):
			return sign_dir*.87
	return 0.


func clear_step(start, edge):
	if Vector2(edge.x,edge.z).length()>=246.:
		return false
	var floor_hit = ground(edge)
	if not floor_hit or absf(floor_hit.position.y-start.y)>.19:
		return false
	if ward.trace(start+Vector3.UP,edge+Vector3.UP):
		return false
	if ward.trace(edge+Vector3.UP*.15,edge+Vector3.UP*1.85):
		return false
	for group in [obstacles,posts,ward.galleries.supports]:
		for item in group:
			if Vector2(item.x-edge.x,item.z-edge.z).length_squared()<.81:
				return false
	return true


# An idle player can watch a passerby walk past. Hold the chosen lane,
# not the walking clock. Check space ahead at walking intervals rather
# than paying for a street survey every frame. At a dead end, turn back.
func wait_for_gap(a, forward, p, delta):
	var heading = forward * (1. if fposmod(a.time, 36.) < 18. else -1.)
	var gap = p - a.node.position
	var ahead = gap.dot(heading)
	if ahead <= 0. or gap.length_squared() > 4.41:
		a.blocked = 0.
		return false
	if absf(a.yield_to - a.slide) > .02:
		return true
	var blocked = gap.length_squared() < 2.56 and absf(forward.cross(Vector3.UP).dot(gap)) < .63
	if not blocked and absf(a.slide) > .02:
		if a.blocked < 0.:
			a.blocked = minf(0., a.blocked + delta)
			return false
		var at = a.node.position - Vector3.UP * .032
		blocked = not clear_step(at, at + heading * .56)
		if not blocked:
			a.blocked = -.17
			return false
	if not blocked:
		a.blocked = 0.
		return false
	a.blocked = maxf(a.blocked, 0.) + delta
	if a.blocked < .75:
		return true
	# Mirror the phase about a route end, preserving the current position.
	a.time += 36. - 2. * fposmod(a.time, 36.)
	a.blocked = 0.
	return false


func advance(delta, p):
	clock += delta
	refresh -= delta
	if refresh <= 0. or last.distance_squared_to(p) > 36.:
		refresh = .55
		last = p
		crowd(p)
		flowers.tend(green)
	var demo = ward.row.conductor.demo
	var now = demo.neighbourhood_seconds() if ward.v4_streets else -1.
	var visitors = []
	if now >= 0.:
		for person in demo.neighbourhood_walkers():
			visitors.append(to_local(person))
		if not timetable:
			timetable = load("res://showcase/v4/traffic_timetable.gd").new(self)
		if demo.stand.dedicated:
			timetable.advance_club(self, now, p, visitors, demo.stand.jam)
		else:
			timetable.advance(self, now, p, visitors)
	else:
		timetable = null
	for m in motors:
		drive(m, delta, p, now >= 0.)
	var roost = ward.calls.roost
	hear_session(roost,delta,p)
	for i in walkers:
		var a = walkers[i]
		# Streamed-in residents take the same leg of the walk regardless
		# of when someone got here. Keep direct greetings and dances local.
		var scheduled = now + i * 7.28
		var arriving = now >= 0. and not a.get("scheduled", false)
		a.scheduled = now >= 0.
		if arriving:
			a.time = scheduled
		var close = i == neighbour or a.reply > 0.
		var waiting_for = p
		if not close and i != dancer and not arriving:
			waiting_for = Shifts.closest(a.node.position, p, visitors)
			close = wait_for_gap(a, routes[i][1], waiting_for, delta)
		if a.reply > 0.:
			a.reply = maxf(0., a.reply - delta)
			a.draw.set_instance_shader_parameter("response", a.reply / 1.45)
		a.speed = move_toward(a.speed, 0. if close or i==dancer else 1., delta * 4.)
		if now >= 0. and a.speed == 1.:
			a.time = Shifts.rejoin(a.time, scheduled, 36., delta)
		else:
			a.time += delta * a.speed
		var phase = fposmod(a.time, 36.)
		var direction = routes[i][1] * (1. if phase < 18. else -1.)
		var u = fposmod(phase, 18.)
		var step_size = routes[i][2] / 8. if routes[i].size() > 2 else 1.18
		var at = routes[i][0] + direction * (clampf(u - 1., 0., 16.) - 8.) * step_size
		var hit = ground(at)
		a.node.visible = not hit.is_empty()
		if not a.node.visible:
			continue
		var centre = hit.position
		var side = routes[i][1].cross(Vector3.UP)
		var near = Shifts.closest(centre, p, visitors)
		var gap = centre.distance_squared_to(near)
		if gap>4.41:
			a.yield_to = 0.
		elif gap<2.56 and a.yield_to==0. and i!=dancer and absf(side.dot(near-centre))<.63:
			a.yield_to = passing_side(centre,side,near)
			# A narrow dead end has no safe sidestep. Avoid repeated queries.
			if a.yield_to==0.:a.yield_to=.001
		a.slide = move_toward(a.slide,a.yield_to,delta*3.1)
		if absf(a.slide)>.002:
			var shifted = ground(centre+side*a.slide)
			if shifted and absf(shifted.position.y-centre.y)<.2:
				hit = shifted
		a.node.position = hit.position + Vector3.UP * .032
		# A spawn inside the lens or a sprint into a corner can bypass the
		# sidestep. Keep the view clear until there is room for the figure.
		if a.node.position.distance_squared_to(p)<.41*.41:
			a.node.hide()
			continue
		if close:
			direction = waiting_for - at
		elif i==dancer:
			direction = dancing_at.base.origin-at
		elif window_gaze.has(i) and minf(u, 18. - u) < .83:
			# Pause to look in a window before turning back. Conversation wins.
			direction = window_gaze[i]
		a.node.rotation.y = lerp_angle(
			a.node.rotation.y, atan2(direction.x, direction.z), minf(1., delta * 6.)
		)
		var pace = smoothstep(.8, 1.3, minf(u, 18. - u)) * a.speed
		a.node.position.y += .04 * absf(sin(a.time * 9.)) * pace
		var stride = sin(a.time * 9.) * pace
		var cadence = now if now >= 0. else clock
		if absf(a.slide-a.yield_to)>.02:stride = .6*sin(cadence*16.)
		if i==dancer:
			cadence = last_beat
			var sway = sin(PI*cadence)
			var kick = sin(PI*cadence*(2. if i%3==1 else 1.))
			var weight = 1.-a.speed
			stride += weight*clampf(kick+.48*mirror,-1.,1.)
			a.draw.rotation.z = weight*(.073*sway+.18*mirror)
			a.node.position.y += weight*(.052*absf(kick)+.032*absf(mirror))
		a.draw.set_instance_shader_parameter("stride", stride)
		a.draw.set_instance_shader_parameter("cadence", floor(cadence * 12.) / 12.)
	for board in boards:
		if p.distance_squared_to(board.base.origin) < 400. and (board.edition != edition or board.stock_size != ward.calls.sites.size()):
			print_board(board, ward.calls)
			board.stock_size = ward.calls.sites.size()
	castings.signal_nearby(self,delta)
	castings.listen(ward.calls,p)
	look_for_neighbour(ward.calls)


# Print from streamed doors. Refresh on another selection or on entering a site.
# The two faces of each board show the same address.
func print_board(board, calls):
	var best = INF
	var pick
	for site in calls.sites:
		if site == calls.letter_to or (site.venue >= 0) != board.music:
			continue
		var cost = board.base.origin.distance_to(site.base.origin)
		if cost > 105.:
			continue
		if site.key in recent_tips:
			cost += 170.
		if visited.has(site.key):
			cost += 80.
		if calls.paid.has(site.key):
			cost += 300.
		if cost < best:
			best = cost
			pick = site
	board.site = pick
	board.edition = edition
	var words = "SHOWS" if board.music else "WORK"
	if pick:
		words = listing_text(calls, board)
	# Fit the widest line in the actual lettering face. The little gallery
	# signs sit under a low canopy and need a second line for fare and address.
	if pick and board.base.basis.x.length() < .8:
		var fare = "FREE" if board.music else ("AGAIN" if calls.paid.has(pick.key) else "2¢")
		words = pick.title + "\n" + fare + "   ·   " + pick.address
		board.label.line_spacing = -5.
		board.label.outline_size = 9
		board.label.modulate = Color("fff6dc")
	var width = 1.
	for row in words.split("\n"):
		width = maxf(width,board.label.font.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x)
	board.label.text = words
	board.label.pixel_size = minf(.00179 if words.contains("\n") else .00331,1.39/width)


func listing_text(calls, board):
	var site = board.site
	var offer = "AGAIN" if calls.paid.has(site.key) else "2¢"
	if board.music:
		offer = "FREE"
	return offer+"   ·   "+site.title+"   "+site.address


func read_board(calls, eye):
	for board in boards:
		var offset = eye - board.base.origin
		if not board.site or offset.length_squared() > 3.8*3.8:
			continue
		var direction = ward.row.watching
		var facing = board.base.basis.z
		if facing.dot(offset) < .04 or facing.dot(direction) > -.08:
			continue
		var point = eye - direction * (offset.dot(facing) / direction.dot(facing))
		var local = board.base.affine_inverse() * point
		if absf(local.x) > .92 or absf(local.y) > .39 or not ward.trace(eye, point).is_empty():
			continue
		listing = board
		suggestion = board.site
		return true
	return false


func look_for_neighbour(calls):
	listing = null
	var old = neighbour
	neighbour = -1
	if calls.room or calls.nearby or calls.guide.band >= 0 or calls.shop.zoom:
		return
	if calls.shop.get_parent().errands.bag.visible or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var eye = ward.row.eye
	if read_board(calls, eye):
		return
	# Give the core entrances, counter prompts and regular cast their space.
	if Vector2(eye.x, eye.z).length() < 42.:
		return
	if not calls.letter_to:
		var box=castings.select_box(ward,eye)
		if box and castings.offer(self,box,calls):
			listing=box
			suggestion=box.site
			return
	var best = .96
	for i in walkers:
		var actor = walkers[i].node
		if not actor.visible:
			continue
		var mark = actor.position + Vector3.UP * actor.scale.y * .97
		var ray = mark - eye
		if ray.length_squared() > 10.24:
			continue
		var score = ward.row.watching.dot(ray.normalized())
		if score <= best or not ward.trace(eye, mark).is_empty():
			continue
		best = score
		neighbour = i
	if neighbour >= 0 and (neighbour != old or not suggestion):
		suggestion = recommend(calls, neighbour, eye)


func recommend(calls, index, eye):
	var tune = ward.galleries.piano.phrase
	var best = INF
	var pick
	for site in calls.sites:
		if site == calls.letter_to:
			continue
		var step = site.base * Vector3(0, 0, 1.45)
		var d = eye.distance_to(step)
		var invitation = site.venue>=0 and ward.galleries.piano.seeking and site.get("tune",[])!=tune
		if d < 5. or d > (100. if invitation else 52.):
			continue
		var cost = d
		if invitation and not site.key in recent_tips:
			cost -= 250.
		if site.key in recent_tips:
			cost += 200.
		if visited.has(site.key):
			cost += 70.
		if calls.paid.has(site.key) or calls.discoveries.has(site.key):
			cost += 50.
		if site.base.basis.z.dot(eye - step) < 0.:
			cost += 18.
		var taste = 0 if site.venue >= 0 else (1 if site.lot < 0 else 2)
		if index % 3 == taste:
			cost -= 11.
		if cost >= best:
			continue
		if not ward.trace(eye, step + Vector3.UP * 1.25).is_empty():
			cost += 21.
		if cost < best:
			pick = site
			best = cost
	return pick


func tip_ready():
	return suggestion != null and (listing != null or (neighbour >= 0 and walkers.has(neighbour)))


func tip_text(calls):
	var extra = "   •   Note for "+calls.letter_to.address if calls.letter_to else ""
	if listing:
		if listing.has("at"):return castings.caption(listing,calls)
		return "Follow   ·   "+listing_text(calls, listing)+extra
	if neighbour == dancer and dancer >= 0:
		extra += "   /   Sidestep to dance"
	var site = suggestion
	var offer = "Job pays 2¢" if not calls.paid.has(site.key) else "Play again"
	if site.venue >= 0:
		offer = "Free music"
		var tune = ward.galleries.piano.phrase
		if not tune.is_empty() and site.get("tune",[])!=tune:
			offer = "Play your tune"
	elif site.lot < 0:
		offer = "Travelling show"
	elif calls.paid.has(site.key) and not calls.discoveries.has(site.key):
		offer = "Hidden find"
	return "Ask the way to " + site.title + "   ·   " + offer + extra


func accept_tip(calls):
	if not tip_ready() or calls.guide.band >= 0 or calls.nearby:
		return false
	if listing:
		if listing.has("at"):castings.dial(self,listing,calls)
		listing = null
	else:
		walkers[neighbour].reply = 1.45
	edition += 1
	var tip_target = suggestion
	recent_tips.append(tip_target.key)
	if recent_tips.size() > 5:
		recent_tips.pop_front()
	calls.guide.playhouse = tip_target
	calls.guide.band = calls.guide.COMPANY
	calls.guide.cooldown = 0.
	calls.sound.pitch_scale = 1.24
	calls.sound.play()
	neighbour = -1
	suggestion = null
	return true


func fittings(world):
	var source = world.find_child("CityNearFurniture", true, false)
	if source:
		for draw in source.get_children():
			if draw is MultiMeshInstance3D and draw.name.begins_with("Near_furn_"):
				var kind = str(draw.name).trim_prefix("Near_furn_").get_slice("__", 0)
				hardware.get_or_add(kind, []).append([draw.multimesh.mesh, draw.material_override])


func street_box(foot, n):
	var kind = ["mailbox", "hydrant", "ashcan", "callbox"][posmod(floori(n * .1), 4)]
	for part in hardware.get(kind, []):
		var piece = stock(part[0], foot)
		piece.material_override = part[1]
	if hardware.has(kind):
		castings.fit(ward,foot,kind)
		if kind in ["mailbox","callbox"]:
			tall_fittings.append(foot.origin)
		boxes += 1


func utility(foot):
	var p = foot.origin
	if not ward.trace(p + Vector3.UP * .15, p + Vector3.UP * 8.5).is_empty():
		return
	tall_fittings.append(p)
	ward.mark(foot, 0, 4.1, 0, .16, 8.2, .16, 2)
	for y in [.4, 2.7, 7.6, 8.]:
		ward.mark(foot, 0, y, 0, .20, .08, .20, 0)
	ward.mark(foot, 0, 7.7, 0, .14, .15, 2.12, 2)
	for z in [-.87, -.36, .36, .87]:
		ward.mark(foot, 0, 7.9, z, .086, .24, .086, 5)
		ward.mark(foot, 0, 7.95, z, .128, .06, .128, 6)
	for s in [-1., 1.]:
		var q = p + foot.basis.x * s * 40.
		var key = Vector2i(roundi(q.x), roundi(q.z))
		if not poles.has(key):
			continue
		var other = poles[key]
		if not other.basis.is_equal_approx(foot.basis):
			continue
		for z in [-.87, -.36, .36, .87]:
			var a = foot * Vector3(0, 7.98, z)
			var b = other * Vector3(0, 7.98, z)
			var mid = a.lerp(b, .5) - Vector3.UP * (1. + z * .19)
			if not ward.trace(a, mid).is_empty() or not ward.trace(mid, b).is_empty():
				continue
			var prev = a
			for j in range(1, 13):
				var t = j / 12.
				var end = a.lerp(b, t) - Vector3.UP * (4. + .76 * z) * t * (1. - t)
				var xf = Transform3D(
					Basis(Quaternion(Vector3.RIGHT, prev.direction_to(end))), prev.lerp(end, .5)
				)
				ward.mark(xf, 0, 0, 0, prev.distance_to(end) + .015, .027, .027, 0)
				prev = end
			wires += 1
	poles[Vector2i(roundi(p.x), roundi(p.z))] = foot
