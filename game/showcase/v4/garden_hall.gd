extends "res://showcase/v4/tower_hall.gd"
## The other end of the observation platform. This terrace shares the station's
## foundry trim and the downstairs nursery's stock. The three central boxes
## and packing table are empty for the live garden to dress and operate.
const PLANTS = preload("res://showcase/ward_conservatory.gd")
const SOIL = 9
const BEDS = [14., 16.5, 19.]
const GATE = Vector3(10.73, 0., -3.865)


func build(rail):
	name = "RooftopGardens"
	var drum = CylinderMesh.new()
	drum.radial_segments = 12
	drum.rings = 0
	drum.top_radius = .5
	drum.bottom_radius = .5
	drum.height = 1.
	_drum = drum.surface_get_arrays(0)
	_terrace(rail)
	_gateway(rail)
	_arbour(rail)
	for x in BEDS:
		_bench(rail, x, -8.8, 2.1, .88, true)
	_bench(rail, 20.7, -5.5, 1.95, .94, false)
	_foliage(rail)
	_bake_soil()
	_bake()


func _terrace(rail):
	# Walk plane matches the platform boards. Fascias and braces hang below it.
	rail.solid(self, Vector3(16.4, -.15, -6.775), Vector3(12., .30, 10.45))
	_bar(16.4, -.165, -6.775, 12., .29, 10.45, IRON)
	for i in 5:
		var x = 10.6 + 2.9 * i
		_bar(x, -.68, -6.775, .21, .79, 10.39, IRON)
		_bar(x, -1.08, -6.775, .38, .07, 10.39, IRON)
		_bar(x, -.34, -6.775, .38, .09, 10.39, GOLD)
		_tie(Vector3(x, -2.21, -3.74), Vector3(x, -.84, -11.87), .22, IRON)
		_tie(Vector3(x, -2.21, -3.74), Vector3(x, -.84, -1.69), .22, IRON)
	for z in [-2.15, -3.74, -9.88]:
		_bar(16.4, -1.26, z, 11.95, .27, .23, IRON)
	_bar(16.4, -2.22, -3.74, 11.95, .27, .32, IRON)
	for i in 4:
		var start = Vector3(10.6 + i * 2.9, -2.22, -3.74)
		_tie(start, start + Vector3(1.45, 1., 0), .133, GOLD)
		_tie(start + Vector3(1.45, 1., 0), start + Vector3(2.9, 0., 0), .133, GOLD)

	# Three bearing pads meet the back of the rowhouse roof. The shorter
	# struts carry the front edge, the long braced truss the garden beds.
	for x in [11.8, 16.3, 21.3]:
		_bar(x, -3.56, -3.1, .56, 4.62, .52, IRON)
		_bar(x, -5.815, -3.1, 1.13, .39, 1.14, STONE)
		_bar(x, -5.588, -3.1, .929, .099, .97, GOLD)
		_bar(x, -1.406, -3.1, .92, .297, 2.16, IRON)
		_tie(Vector3(x, -4.66, -3.1), Vector3(x, -1.25, -9.88), .32, IRON)
		for s in [-1., 1.]:
			_tie(Vector3(x, -3.25, -3.1), Vector3(x + s, -1.25, -2.15), .225, IRON)

	# Vitreous border and inset brass seed diamonds. Leave the path level.
	for i in 16:
		for j in 14:
			var x = 10.775 + i * .75
			var z = -1.925 - j * (10.4 / 14.)
			var border = i in [0, 15] or j in [0, 13]
			_bar(x, -.013, z, .741, .026, .736, LACQUER if border else STONE)
			if i > 0 and j > 0 and (i + j) % 2 == 0:
				_bar(x - .375, .001, z + .375, .115, .004, .115, GOLD, Basis(Vector3.UP, PI / 4.))
	for side in [-1., 1.]:
		_bar(16.4, .002, -6.75 + side * 4.5, 10.52, .005, .028, GOLD)
		_bar(16.4 + side * 5.25, .002, -6.75, .028, .005, 9.03, GOLD)
	_rail(rail, Vector3(10.49, 0., -11.91), Vector3(10.49, 0., -6.18), 4)
	_rail(rail, Vector3(10.49, 0., -11.91), Vector3(22.31, 0., -11.91), 8)
	_rail(rail, Vector3(22.31, 0., -11.91), Vector3(22.31, 0., -1.63), 7)
	_rail(rail, Vector3(10.49, 0., -1.63), Vector3(22.31, 0., -1.63), 8)


func _rail(rail, a: Vector3, b: Vector3, count: int):
	var length = a.distance_to(b)
	var along = a.direction_to(b)
	var mid = (a + b) * .5
	var frame = Basis(along, Vector3.UP, along.cross(Vector3.UP))
	rail.solid(self, mid + Vector3.UP, (b - a).abs() + Vector3(.16, 2., .16))
	for trim in [[.135, .27, IRON], [.293, .053, GOLD], [.995, .035, IRON], [1.1, .071, GOLD]]:
		_bar(mid.x, trim[0], mid.z, length, trim[1], .123, trim[2], frame)
	for i in count:
		var at = a.lerp(b, (i + .5) / count)
		var span = length / count
		var root = at + Vector3.UP * .321
		for side in [-1., 1.]:
			var p = at + along * span * side * .496
			_bar(p.x, .69, p.z, .052, .9, .052, IRON)
			_bar(p.x, 1.158, p.z, .093, .073, .093, LACQUER)
			for offset in [.17, .38]:
				_tie(root, at + Vector3.UP + along * offset * span * side, .032, IRON)
		_bar(at.x, .735, at.z, .14, .14, .059, GOLD, frame * Basis(Vector3.BACK, PI * .25))


func _gateway(rail):
	# A two-sided enamel blade above the promenade, visible from both platforms.
	var frame = Basis(Vector3.UP, -PI * .5)
	var z = GATE.z
	for side in [-1., 1.]:
		var post_z = z + 2.084 * side
		_column(rail, GATE.x, post_z, 3.25)
		for step in 3:
			var edge = 1.63 + step * .123
			_bar(GATE.x, 2.69, z + edge * side, .28, .86 - step * .147, .099, GOLD)
		_tie(Vector3(GATE.x, 1.91, post_z), Vector3(GATE.x, 2.45, z + 1.47 * side), .088, LACQUER)
		_lantern(GATE.x - .34, 2.02, post_z, .86)
		_bar(GATE.x - .18, 2.297, post_z, .55, .044, .06, GOLD)
	_bar(GATE.x, 2.78, z, .217, .917, 4.2, IRON)
	_bar(GATE.x, 2.78, z, .239, .82, 3.16, GOLD)
	_bar(GATE.x, 2.78, z, .26, .756, 3.097, LACQUER)
	_bar(GATE.x, 3.275, z, .297, .064, 4.43, GOLD)
	for side in [-1., 1.]:
		var wording = "ROOFTOP GARDENS" if side < 0 else "OVERLOOK   •   LOCAL"
		_words(wording, Vector3(GATE.x + side * .14, 2.78, z), 2.9, Color("fff0bf"))
		var tablet = get_child(-1) as Label3D
		tablet.rotation.y = side * PI * .5
	# Five fins form the brass crown of a fan palm.
	for i in range(-2, 3):
		var height = .625 - absf(i) * .139
		_bar(GATE.x, 3.29 + height * .5, z + i * .181, .171, height, .129, LACQUER)
		_bar(GATE.x, 3.29 + height * .5, z + i * .181, .192, height, .041, COOL)
	_bar(GATE.x, 3.38, z, .249, .249, .24, GOLD, frame * Basis(Vector3.BACK, PI / 4.))
	_spill(GATE + Vector3(-.96, 2.43, 0), Color("ffcd87"), 2.3, 4.7)


func _column(rail, x, z, height):
	rail.solid(self, Vector3(x, height * .5, z), Vector3(.323, height, .323))
	_tube(x, height * .5, z, .094, height, LACQUER)
	for y in [.203, height - .216]:
		_bar(x, y, z, .294, .403, .294, IRON)
		_tube(x, y, z, .172, .137, GOLD)
		for step in [-1., 1.]:
			_bar(x, y + step * .188, z, .343, .046, .343, GOLD)
	for i in 6:
		var p = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6.) * .092
		_bar(x + p.x, height * .5, z + p.z, .021, height - .75, .021, GOLD)


func _lantern(x, y, z, scale_factor):
	# Brass ribs hold a stepped milk-glass shade.
	var f = scale_factor
	for tier in [
		[.242, .192, .081, IRON],
		[.197, .244, .043, GOLD],
		[.109, .207, .158, WARM],
		[-.06, .158, .192, WARM],
		[-.171, .176, .043, GOLD],
		[-.211, .133, .062, LACQUER],
		[-.267, .05, .075, WARM]
	]:
		_tube(x, y + tier[0] * f, z, tier[1] * f, tier[2] * f, tier[3])
	for side in [-1., 1.]:
		_bar(x + side * .119 * f, y, z + .114 * f, .017, .396 * f, .018, IRON)


func _arbour(rail):
	# Three scalloped iron spans, open between the rafters. No posts in
	# the working aisle in front of the seed boxes or the route behind them.
	for x in [12.75, 20.25]:
		for z in [-10.87, -7.98]:
			_column(rail, x, z, 3.14)
	for z in [-10.87, -7.98]:
		_bar(16.5, 3.07, z, 7.98, .163, .192, LACQUER)
		_bar(16.5, 2.975, z, 7.95, .047, .224, GOLD)
		for x in BEDS:
			for side in [-1., 1.]:
				var foot = Vector3(x + side * 1.211, 2.371, z)
				var tip = Vector3(x, 3.532, z)
				var last = foot
				for j in range(1, 7):
					var f = float(j) * PI / 12.
					var next = tip + Vector3(cos(f) * side * 1.211, sin(f) * 1.161 - 1.161, 0.)
					_tie(last, next, .055, GOLD)
					last = next
				_tie(foot, Vector3(foot.x, 3.051, z), .067, IRON)
			_bar(x, 3.532, z, .16, .16, .149, COOL, Basis(Vector3.BACK, PI / 4.))
	for j in 22:
		var x = 12.725 + j * .36
		_bar(x, 3.194, -9.418, .085, .121, 3.98, WOOD)
	for x in BEDS:
		_bar(x, 3.535, -9.423, .084, .086, 3.095, LACQUER)
		_tube(x, 3.19, -8.41, .018, .696, GOLD)
		_lantern(x, 2.633, -8.41, .883)
	# A return above the packer's table. The front rail hangs clear of the view.
	_column(rail, 22.12, -6.46, 3.15)
	_bar(21.178, 3.107, -6.46, 2.17, .138, .18, LACQUER)
	_tie(Vector3(22.1, 2.41, -6.46), Vector3(21.4, 3.107, -6.46), .092, GOLD)
	_tube(20.6, 2.942, -6.46, .021, .397, IRON)
	_lantern(20.6, 2.52, -6.46, 1.)
	_spill(Vector3(20.56, 2.31, -5.21), Color("ffad71"), 2.64, 4.39)
	_spill(Vector3(14.19, 2.33, -7.77), Color("ffe0a2"), 2.51, 4.49)
	_spill(Vector3(18.77, 2.39, -7.76), Color("ffd28f"), 2.13, 4.45)
	_spill(Vector3(16.49, 2.54, -10.64), Color("6affba"), 1.45, 5.36)


func _bench(rail, x, z, width, height, bed):
	rail.solid(self, Vector3(x, height * .5, z), Vector3(width, height, 1.))
	_bar(x, height * .5, z, width - .037, height - .081, .963, WOOD)
	_bar(x, .477, z + .478, width - .093, .509, .044, LACQUER)
	_bar(x, .083, z, width, .166, 1., IRON)
	for y in [.19, height - .097]:
		_bar(x, y, z, width, .043, 1., GOLD)
	for side in [-1., 1.]:
		for i in 3:
			var edge = x + side * (width * .5 - .055 - i * .042)
			_bar(edge, .473, z + .48, .024, .553, .035, GOLD)
		_bar(x + width * side * .47, .471, z, .104, .544, .98, LACQUER)
	if bed:
		_bar(x, height - .024, z, width - .11, .048, .867, SOIL)
		for side in [-1., 1.]:
			_bar(x, height - .041, z + side * .464, width, .082, .072, WOOD)
			_bar(x + side * (width * .5 - .036), height - .041, z, .072, .082, .86, WOOD)
	else:
		_bar(x, height - .043, z, width, .086, 1., WOOD)
		for side in [-1., 1.]:
			_bar(x + side * (width * .5 - .029), height - .033, z, .056, .066, 1., GOLD)


func _foliage(rail):
	var plants = PLANTS.new()
	plants.room = self
	plants.leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	plants.petals.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Climbing roses along the back parapet. The wet side of the beds has
	# a full-width maintenance path, reachable around either end.
	for i in 5:
		var x = 11.97 + i * 2.23
		rail.solid(self, Vector3(x, .497, -11.525), Vector3(2.141, .994, .624))
		_bar(x, .391, -11.525, 2.14, .782, .612, WOOD)
		_bar(x, .784, -11.525, 2.075, .064, .557, SOIL)
		for y in [.144, .746]:
			_bar(x, y, -11.525, 2.149, .049, .628, GOLD)
		# Timber espaliers have a tall spine and two tiered fans.
		for side in [-1., 1.]:
			for j in 3:
				var root = Vector3(x, .818 + j * .367, -11.72)
				var tip = root + Vector3(side * .927, 1.03, 0)
				_tie(root, tip, .046, LACQUER)
				plants.spray(tip.lerp(root, .207), .293, 6 + j + int(side))
		for k in range(-1, 2):
			_bar(x + k * .926, 1.64, -11.737, .046, 1.74, .058, GOLD)
		for j in 6:
			var index = i * 6 + j
			var start = Vector3(x + .339 * (j - 2.5), .814, -11.46)
			plants.spray(start, .387 + .105 * cos(index * 1.84), index)
			var stem = Vector3(.119 * sin(index), .649 + .199 * cos(index * 2.14), .094)
			_tie(start, start + stem, .015, LACQUER)
			plants.flower(start + stem, .139 + .021 * sin(index), index)
			if j % 2:
				var pos = start + Vector3(.059, 1.313 + .229 * sin(index * 1.23), -.166)
				plants.flower(pos, .157, index + 1)
	# Bracketed baskets break up the side rails without narrowing the walk.
	for i in 4:
		var x = [10.811, 10.811, 21.982, 21.982][i]
		var z = [-7.38, -9.61, -9.49, -2.53][i]
		rail.solid(self, Vector3(x, .547, z), Vector3(.661, 1.094, .682))
		_tube(x, .497, z, .293, .994, LACQUER)
		_tube(x, .992, z, .317, .089, GOLD)
		_tube(x, 1.027, z, .293, .072, SOIL)
		_tube(x, .095, z, .317, .111, IRON)
		plants.fern(Vector3(x, 1.062, z), .704, i)
		plants.spray(Vector3(x, 1.062, z), .547, i + 7)
	# Hanging vines on the two end columns cast an asymmetric silhouette.
	for x in [12.75, 20.25]:
		for i in 8:
			var at = Vector3(x + sin(i * 1.23) * .056, 1.02 + i * .245, -8.01)
			plants.spray(at, .211 + .11 * sin(i * 2.46), i)
	plants.finish(plants.leaves, "plant")
	var canopy = get_child(-1) as MeshInstance3D
	canopy.name = "Greenery"
	canopy.visibility_range_end = 68.
	var leaf_paint = canopy.material_override as StandardMaterial3D
	leaf_paint.emission_energy_multiplier = .96
	plants.finish(plants.petals, "porcelain")
	var flowers = get_child(-1) as MeshInstance3D
	flowers.name = "Roses"
	flowers.visibility_range_end = 54.
	plants.room = null


# Centres of the nursery's blossoms. Both petals and leaves keep their
# downstairs metre charts and vertex colours.
func block(x, y, z, w, h, d, _lamp, angle):
	_bar(x, y, z, w, h, d, WARM, Basis(Vector3.UP, angle))


func _bake_soil():
	var dirt = MeshInstance3D.new()
	dirt.name = "RaisedSoil"
	dirt.mesh = _batches[SOIL].bake()
	_batches.erase(SOIL)
	var mat = MatLib.get_mat("soil").duplicate()
	mat.uv1_triplanar = false
	dirt.material_override = mat
	dirt.visibility_range_end = 52.
	add_child(dirt)
