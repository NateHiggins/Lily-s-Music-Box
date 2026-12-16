extends "res://showcase/v4/tower_hall.gd"
## A little pump room at the end of the viaduct. The ironwork shares its
## metal stock and metre charts with the station. All positions are on the
## bath threshold. Water, machinery and the attendants have their own clocks.
const X := -16.4
const Z := -7.9
const END := -11.9
const NEAR_WALL := -1.55
const AXIS := -6.725
const DOOR := -2.88
const IVORY := 9
const NAVY := 10
const MOSAIC := 11
const TERRY := 12
const STOCK = [
	["bath_wall_tile", "fff4d7", "ffeccd", .22],
	["porcelain", "17264f", "1e2854", .52],
	["bath_floor_tile", "b8d7cc", "7fbaaf", .19],
	["monks_cloth", "fff5e4", "ffecc6", .31]
]


func build(rail):
	name = "MunicipalBaths"
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 16
	cylinder.rings = 0
	cylinder.top_radius = .5
	cylinder.bottom_radius = .5
	cylinder.height = 1.
	_drum = cylinder.surface_get_arrays(0)
	_masonry(rail)
	_vault()
	_gates(rail)
	_basin(rail)
	_linen(rail)
	_pumps()
	_opals()
	_tile_stock()
	_bake()
	# Stop the city drawing through the brick and tile, leave all glazing
	# and the landing open. Use inset dimensions to avoid edge popping.
	_screen(Vector3(X, -.158, AXIS), Vector3(11.92, .22, 10.26))
	for side in [-1., 1.]:
		_screen(Vector3(X, 1.56, AXIS + side * 5.085), Vector3(11.92, 3.09, .134))
	_screen(Vector3(X - 5.898, .536, AXIS), Vector3(.156, 1.035, 9.92))
	_screen(Vector3(X + 5.898, .536, AXIS - 2.), Vector3(.156, 1.035, 5.92))
	_screen(Vector3(X, .4, Z), Vector3(6.08, .76, 3.37))


func _screen(at, extent):
	var proxy = OccluderInstance3D.new()
	var box = BoxOccluder3D.new()
	box.size = extent
	proxy.occluder = box
	add_child(proxy)
	proxy.position = at


func _tile_stock():
	for i in STOCK.size():
		var id = i + IVORY
		var spec = STOCK[i]
		var mat := MatLib.get_mat(spec[0], Color(spec[1])).duplicate() as StandardMaterial3D
		mat.uv1_triplanar = false
		mat.emission_enabled = true
		mat.emission = Color(spec[2])
		mat.emission_energy_multiplier = spec[3]
		var draw := MeshInstance3D.new()
		draw.name = "BathFinish%d" % i
		draw.mesh = _batches[id].bake()
		draw.material_override = mat
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		draw.visibility_range_end = 24. if id == TERRY else 88.
		add_child(draw)
		_batches.erase(id)


func _masonry(rail):
	rail.solid(self, Vector3(X, -.15, AXIS), Vector3(12., .3, 10.35))
	_bar(X, -.226, AXIS, 12., .288, 10.35, IRON)
	_bar(X, -.044, AXIS, 12., .088, 10.35, MOSAIC)
	# Broad band of green tiles and a double pinstripe running around the bath.
	for side in [-1., 1.]:
		_bar(X, .001, Z + side * 2.088, 6.97, .003, .256, LACQUER)
		_bar(X + side * 3.356, .001, Z, .256, .003, 3.92, LACQUER)
		for r in [-1., 1.]:
			var edge = r * .109
			_bar(X, .003, Z + side * (2.088 + edge), 6.79 + edge * 2., .003, .024, GOLD)
			_bar(X + side * (3.356 + edge), .003, Z, .024, .003, 4.17 + edge * 2., GOLD)
		for i in range(-8, 9):
			_bar(
				X + i * .39,
				.003,
				Z + side * 2.088,
				.104,
				.004,
				.104,
				IVORY,
				Basis(Vector3.UP, PI * .25)
			)
	# Flanged girders. The void between them carries the return pipes.
	for x in [X - 5.79, X - 2.98, X, X + 2.98, X + 5.79]:
		_bar(x, -.56, AXIS, .186, .42, 10.25, IRON)
		_bar(x, -.789, AXIS, .32, .055, 10.25, IRON)
	for z in [AXIS - 4.97, AXIS + 4.97]:
		_bar(X, -.57, z, 11.92, .46, .287, IRON)
		_bar(X, -.468, z, 11.98, .035, .344, GOLD)
	for z in [END + .09, NEAR_WALL - .09]:
		rail.solid(self, Vector3(X, 1.6, z), Vector3(12., 3.2, .18))
		_bar(X, 1.58, z, 11.98, 3.16, .18, IVORY)
		_bar(X, .484, z, 11.99, .968, .196, LACQUER)
		for y in [.147, .98, 2.905, 3.138]:
			_bar(X, y, z, 12., .063, .226, GOLD)
		_bar(X, .079, z, 12., .141, .261, NAVY)
		for i in range(-8, 9):
			_bar(X + i * .67, .608, z, .239, .239, .211, NAVY, Basis(Vector3.BACK, PI * .25))
	# The door between platforms is permanently open at walk level.
	for side in [-1., 1.]:
		var x = X + 5.898 * side
		for k in 5:
			var z = AXIS - 4. + k * 2.
			if side > 0 and k >= 3:
				continue
			rail.solid(self, Vector3(x, 1.56, z), Vector3(.202, 3.12, 2.02))
			_bar(x, .543, z, .198, 1.086, 2., NAVY)
			_bar(x, 2.032, z, .044, 1.91, 2., PANE)
			for h in [.181, 1.086, 2.458]:
				_bar(x, h, z, .235, .054, 2., GOLD)
			for d in [-.5, 0., .5]:
				_bar(x, 2.028, z + d, .126, 1.893, .034, LACQUER)
			for d in [-1., 1.]:
				_tie(Vector3(x, 2.479, z + d * .632), Vector3(x, 2.99, z), .038, GOLD)
		_bar(x, 3.075, AXIS, .225, .233, 10.314, IRON)
		for k in 6:
			if side > 0 and k == 4:
				continue
			var z = AXIS - 5. + k * 2.
			_bar(x, 1.566, z, .203, 3.132, .166, LACQUER)
			for y in [.166, 2.855]:
				_bar(x, y, z, .247, .31, .214, NAVY)
				_bar(x, y + .175, z, .257, .053, .222, GOLD)


# A laminated glass barrel vault over a smaller concentric brass arch.
func _rib(j: int, radius: float, z: float) -> Vector3:
	var u := PI * (j / 16. - .5)
	return Vector3(X + radius * sin(u), 3.161 + .321 * radius * cos(u), z)


func _vault():
	for k in 6:
		var z = AXIS - 5. + 2. * k
		var prev = _rib(0, 5.9, z)
		var lower = _rib(0, 5.15, z)
		for j in range(1, 17):
			var p = _rib(j, 5.9, z)
			var foot = _rib(j, 5.15, z)
			_tie(prev, p, .097, IRON)
			_tie(lower, foot, .046, GOLD)
			_tie(foot if j % 2 else lower, prev if j % 2 else p, .033, LACQUER)
			if k == 0:
				var mid = (p + prev) * .5
				var tilt = atan2(p.y - prev.y, p.x - prev.x)
				_bar(
					mid.x,
					mid.y,
					AXIS,
					p.distance_to(prev),
					.022,
					10.154,
					PANE,
					Basis(Vector3.BACK, tilt)
				)
				_bar(p.x, p.y, AXIS, .042, .064, 10.20, LACQUER)
			if k == 0 or k == 5:
				var rise = p.y - 3.137
				_bar(p.x, p.y - rise * .5, z, .046, rise, .069, GOLD)
				var h = minf(prev.y, p.y) - 3.12
				_bar((p.x + prev.x) * .5, 3.12 + h * .5, z, p.x - prev.x, h, .033, PANE)
			prev = p
			lower = foot
		_bar(X, 3.137, z, 11.909, .096, .117, LACQUER)
		for side in [-1., 1.]:
			_tie(Vector3(X + side * 5.845, 2.461, z), Vector3(X + side * 4.92, 3.16, z), .071, GOLD)
	for side in [-1., 1.]:
		_bar(X + side * 1.13, 3.101, AXIS, .071, .055, 10.035, GOLD)
		_bar(X + side * 1.13, 3.064, AXIS, .037, .025, 10.025, COOL)


func _gates(rail):
	# Raised porcelain nameboard. Light sticks mark the jamb from both sides.
	var jamb = X + 5.898
	rail.solid(self, Vector3(jamb, 1.54, -4.89), Vector3(.201, 3.08, 1.68))
	_bar(jamb, 1.54, -4.89, .196, 3.08, 1.68, IVORY)
	_bar(jamb, .505, -4.89, .215, 1.01, 1.68, LACQUER)
	for h in [.16, 1.012, 2.336, 2.979]:
		_bar(jamb, h, -4.89, .264, .057, 1.684, GOLD)
	_bar(jamb, 1.529, -4.131, .254, 3.058, .162, NAVY)
	for i in range(-3, 4):
		var line_z = -4.925 + i * .19
		_bar(jamb, 1.658, line_z, .222, .914 - absf(i) * .17, .092, NAVY)
		_bar(jamb, 1.658, line_z, .229, .845 - absf(i) * .17, .046, COOL)
	for face in [-1., 1.]:
		var x = X + 5.91 + face * .145
		_bar(x, 2.715, DOOR, .125, .73, 2.63, GOLD)
		_bar(x + face * .053, 2.715, DOOR, .047, .639, 2.526, NAVY)
		var txt = "MUNICIPAL  BATHS" if face > 0. else "OVERLOOK   •   LOCAL"
		_words(txt, Vector3(x + face * .085, 2.71, DOOR), 2.005, Color("fff4b8"))
		var label = get_child(-1) as Label3D
		label.rotation.y = face * PI * .5
		for side in [-1., 1.]:
			for i in 3:
				_bar(
					x + face * .079,
					2.691,
					DOOR + side * (1.071 + .069 * i),
					.035,
					.155 + i * .131,
					.035,
					COOL
				)
	_bar(X + 5.91, 2.715, DOOR, .192, .698, 2.643, LACQUER)
	_bar(X + 5.91, .008, DOOR, .297, .014, 2.255, GOLD)
	for i in 9:
		_bar(X + 5.808 + i * .029, .016, DOOR, .011, .004, 2.253, NAVY)
	# Waterline fan with a jade-enamel sunburst above the pool.
	var z = END + .201
	_bar(X, 2.203, z, 5.971, 1.678, .117, NAVY)
	_bar(X, 2.203, z + .062, 5.879, 1.592, .019, LACQUER)
	for i in range(-7, 8):
		var angle = float(i) * .177
		var span = 1.284 + absf(i) * .129
		var tip = Vector3(X + 1.25 * span * sin(angle), 1.59 + span * cos(angle), z + .084)
		_tie(Vector3(X, 1.59, z + .084), tip, .054, GOLD)
		_bar(tip.x, tip.y, tip.z, .071, .071, .071, WARM, Basis(Vector3.BACK, PI * .25))
	for ring in [[.671, .113, GOLD], [.623, .121, COOL]]:
		_tube(X, 1.589, z + .116, ring[0], ring[1], ring[2], Basis(Vector3.RIGHT, PI * .5))
	_bar(X, 1.543, z + .227, 6.11, .611, .131, GOLD)
	_bar(X, 1.543, z + .273, 6.028, .548, .074, NAVY)
	_words("THE   PLUNGE", Vector3(X, 1.54, z + .317), 3.036, Color("ffe7a6"))
	for side in [-1., 1.]:
		for i in 3:
			_bar(X + side * (2.08 + .085 * i), 1.414 + .116 * i, z + .317, .854, .037, .03, GOLD)


func _basin(rail):
	rail.solid(self, Vector3(X, .43, Z), Vector3(6.2, .86, 3.5))
	_bar(X, .084, Z, 6.192, .168, 3.492, NAVY)
	_bar(X, .397, Z, 6.131, .536, 3.431, IVORY)
	_bar(X, .712, Z, 6.175, .116, 3.475, LACQUER)
	for y in [.162, .663, .769]:
		_bar(X, y, Z, 6.195, .034, 3.495, GOLD)
	# Inner faces stop precisely at the water's edge. Dark grout shows
	# through the coping joints without making a hole in the tank.
	for side in [-1., 1.]:
		for i in 31:
			var x = X - 3. + .2 * i
			_bar(x, .817, Z + side * 1.65, .197, .086, .2, IVORY if i % 5 else LACQUER)
			if i % 2:
				_bar(x, .435, Z + side * 1.721, .166, .166, .022, NAVY, Basis(Vector3.BACK, .785))
		for i in 15:
			var z = Z - 1.4 + .2 * i
			_bar(X + side * 3., .817, z, .2, .086, .197, IVORY if i % 5 else LACQUER)
			if i % 2:
				_bar(X + side * 3.071, .435, z, .022, .166, .166, NAVY, Basis(Vector3.RIGHT, .785))


func _linen(rail):
	# Dry side. A row of ventilated enamel lockers and teak benches stands
	# opposite the pool, with a double stack of towels ready for use.
	var z = NEAR_WALL - .334
	for bank in [-1., 1.]:
		var centre = X + 2.39 * bank
		rail.solid(self, Vector3(centre, 1.047, z), Vector3(3.79, 2.094, .424))
		_bar(centre, 1.031, z, 3.79, 2.057, .413, NAVY)
		_bar(centre, 2.08, z, 3.839, .071, .443, GOLD)
		for j in 8:
			var x = centre + (j - 3.5) * .467
			_bar(x, 1.096, z - .211, .447, 1.851, .041, LACQUER if j % 3 else IVORY)
			for i in 3:
				_bar(x, 1.839 - .061 * i, z - .234, .244, .029, .025, IRON)
				_bar(x, .297 + .061 * i, z - .234, .244, .029, .025, IRON)
			_bar(x, 1.471, z - .242, .222, .151, .026, GOLD)
			_bar(x, 1.471, z - .257, .188, .112, .014, NAVY)
			_tube(x + .147, 1.026, z - .264, .038, .083, GOLD, Basis(Vector3.RIGHT, PI * .5))
			_bar(x + .147, .953, z - .298, .029, .141, .032, GOLD)
			_words(
				"%02d" % (j + (9 if bank < 0 else 1)),
				Vector3(x, 1.471, z - .268),
				.108,
				Color("ffc67d"),
				true
			)
		# Keep the path in from the train clear even for a wide turn.
		var edge = z - .395
		var bx = centre - .727 * bank
		rail.solid(self, Vector3(bx, .228, edge), Vector3(2.327, .456, .34))
		for i in 4:
			_bar(bx, .425, edge + .085 * (i - 1.5), 2.327, .062, .079, WOOD)
		for side in [-1., 1.]:
			var leg = bx + side * .835
			_bar(leg, .39, edge, .068, .047, .34, GOLD)
			_tube(leg, .211, edge, .041, .321, IRON)
			_tube(leg, .037, edge, .115, .074, GOLD)
		for i in 3:
			var tx = bx + bank * (.701 - .020 * i)
			var ty = .494 + .074 * i
			_bar(tx, ty, edge, .378, .074, .237, TERRY)
			_tube(tx, ty, edge - .117, .037, .378, TERRY, Basis(Vector3.BACK, PI * .5))
			for dx in [-.127, -.084]:
				_bar(tx + dx, ty, edge, .022, .078, .238, LACQUER)
				_tube(tx + dx, ty, edge - .117, .039, .022, LACQUER, Basis(Vector3.BACK, PI * .5))
	_words("T O W E L S", Vector3(X, 1.656, z - .135), .802, Color("f6ebb1"), true)
	_bar(X, 1.656, z - .081, .94, .348, .061, NAVY)


func _pumps():
	# Intake risers disappear through the end wall into paired brass headers.
	# A hot/cold pair of capillaries winds around the back of each gauge.
	var z = END + .317
	var horizontal = Basis(Vector3.BACK, .5 * PI)
	var forward = Basis(Vector3.RIGHT, .5 * PI)
	for sign_x in [-1., 1.]:
		var x = X + sign_x * 4.113
		var colour = WARM if sign_x > 0 else COOL
		_bar(x, 1.49, z - .093, 1.62, 2.718, .127, NAVY)
		for dx in [-.554, 0., .554]:
			_tube(x + dx, 1.501, z, .086, 2.93, GOLD)
			for y in [.175, .857, 2.46, 2.708]:
				_tube(x + dx, y, z, .115, .069, IRON)
			_tube(x + dx, 1.662, z, .096, .612, colour)
		for y in [1.039, 2.187]:
			_tube(x, y, z, .102, 1.369, GOLD, horizontal)
			for dx in [-.602, .602]:
				_tube(x + dx, y, z, .129, .101, IRON, horizontal)
		for dx in [-.283, .283]:
			var at = x + dx
			_tube(at, 1.552, z, .043, 1.179, GOLD)
			for y in [1.713, 1.782, 1.851, 1.92]:
				_tube(at, y, z, .059, .043, IRON)
			_tube(at, 1.357, z + .043, .191, .139, GOLD, forward)
			_tube(at, 1.357, z + .118, .151, .045, WARM, forward)
			for i in range(-3, 4):
				var u = i * .519
				_bar(
					at + .113 * sin(u),
					1.357 + .113 * cos(u),
					z + .147,
					.011,
					.037,
					.018,
					NAVY,
					Basis(Vector3.BACK, -u)
				)
			_bar(
				at + .031 * sign_x,
				1.409,
				z + .156,
				.014,
				.141,
				.019,
				NAVY,
				Basis(Vector3.BACK, -sign_x * .548)
			)
			_tube(at, 1.357, z + .15, .036, .053, IRON, forward)


func _opals():
	# Suspended fluted, stepped glass. The lower bands have a narrower seam.
	for xx in [-4., 0., 4.]:
		for zz in [-9.746, -3.706]:
			var x = X + xx
			_tube(x, 2.987, zz, .023, .333, GOLD)
			for band in [
				[2.776, .113, .125, NAVY],
				[2.693, .176, .061, GOLD],
				[2.627, .226, .084, WARM],
				[2.523, .267, .139, WARM],
				[2.471, .282, .029, GOLD],
				[2.399, .232, .111, WARM],
				[2.316, .177, .069, WARM],
				[2.256, .097, .053, GOLD]
			]:
				_tube(x, band[0], zz, band[1], band[2], band[3])
			for i in 6:
				var ray = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.)
				_tie(
					Vector3(x, 2.696, zz) + .174 * ray,
					Vector3(x, 2.483, zz) + .277 * ray,
					.021,
					GOLD
				)
	_spill(Vector3(X, 2.62, -3.936), Color("ffd595"), 2.21, 5.01)
	_spill(Vector3(X - 2.497, 2.42, -9.12), Color("66e4f3"), 1.92, 5.46)
	_spill(Vector3(X + 2.497, 2.42, -9.12), Color("ffbf8a"), 1.92, 5.46)
