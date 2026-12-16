extends "res://showcase/v4/tower_hall.gd"
## A single stair from the Overlook benches to the baths. The incline and
## the station meet in deck space, independent of the hall's raised origin.

const FOOT = -10.42
const SPAN = 10.
const RISE = 4.4
const TREADS = 30
const MID = Vector3(-15.42, 2.2, -2.85)
const SIDES = [-4.024, -1.676]


func build(rail):
	name = "PumpHouseStair"
	var cylinder = CylinderMesh.new()
	cylinder.radial_segments = 14
	cylinder.rings = 0
	cylinder.top_radius = .5
	cylinder.bottom_radius = .5
	cylinder.height = 1.
	_drum = cylinder.surface_get_arrays(0)
	var slope = Basis(Vector3.BACK, -atan2(RISE, SPAN))
	var length = Vector2(SPAN, RISE).length()
	_flight(rail, slope, length)
	# The opaque stair blocks a view of the entire city underneath the
	# incline. Mount the occluder slightly inside its steel base.
	var stair = OccluderInstance3D.new()
	var plate = BoxOccluder3D.new()
	plate.size = Vector3(length - .085, .19, 2.38)
	stair.occluder = plate
	add_child(stair)
	stair.transform = Transform3D(slope, MID - slope.y * .14)
	for z in SIDES:
		_railing(rail, z, slope, length)
	_landing(rail)
	_bake()


func _flight(rail, slope, length):
	# Offset along the normal. This places the top corners at y=0 and 4.4
	# instead of leaving a lip at either end. Both landings overlap the box.
	var centre = MID - slope.y * .14
	rail.solid(self, centre, Vector3(length, .28, 2.46))
	var ramp = get_child(-1) as StaticBody3D
	ramp.name = "Incline"
	ramp.basis = slope
	_bar(centre.x, centre.y, MID.z, length, .253, 2.46, IRON, slope)
	var run = SPAN / TREADS
	var rise = RISE / TREADS
	for i in TREADS:
		var x = FOOT - (i + .5) * run
		var y = (i + .5) * rise
		# The brass nosing and paired anti-slip grooves sit on the tread.
		_bar(x, y - .117, MID.z, run, .234, 2.421, STONE)
		_bar(x + run * .5 - .016, y - .023, MID.z, .043, .049, 2.417, GOLD)
		for strip in [.057, .082]:
			_bar(x + run * .5 - strip, y + .001, MID.z, .012, .003, 2.22, IRON)
		for side in [-1., 1.]:
			var z = MID.z + side * .885
			_bar(x, y + .002, z, run, .005, .15, LACQUER)
			_bar(x, y + .006, z, run, .005, .031, GOLD)
			if i % 3 == 0:
				_bar(x + run * .5 + .006, y - .074, z, .011, .041, .137, WARM)
	# Flanged stringers and a riveted zigzag truss under each side.
	for z in SIDES:
		_bar(MID.x, MID.y - .152, z, length, .34, .12, LACQUER, slope)
		_bar(MID.x, MID.y - .345, z, length, .054, .197, IRON, slope)
		_bar(MID.x, MID.y - .793, z, length, .151, .208, IRON, slope)
		for i in 10:
			var end = Vector3(FOOT - i, RISE * i / SPAN - .74, z)
			var tip = end + Vector3(-.5, .67, 0.)
			_tie(end, tip, .082, IRON)
			_tie(tip, end + Vector3(-1., RISE / SPAN, 0.), .082, IRON)
			_tube(tip.x, tip.y, z, .086, .12, GOLD)
	# The caps close the small optical gap below the final polished tile.
	_bar(FOOT - SPAN + .067, RISE - .058, MID.z, .196, .116, 2.46, GOLD)


func _railing(rail, z, slope, length):
	# Plain side colliders sit within the rail line. Keep the whole width
	# unobstructed between the two sides even where the slope ends.
	rail.solid(self, Vector3(MID.x, RISE * .5 + .84, z), Vector3(SPAN + .052, RISE + 2.14, .15))
	# Enamel kickplates behind the lower returns of the rail.
	_bar(MID.x, MID.y + .256, z, length - .052, .472, .052, LACQUER, slope)
	var screen = OccluderInstance3D.new()
	var solid = BoxOccluder3D.new()
	solid.size = Vector3(length - .112, .436, .036)
	screen.occluder = solid
	add_child(screen)
	screen.transform = Transform3D(slope, Vector3(MID.x, MID.y + .256, z))
	for band in [[.162, .061, IRON], [.535, .042, GOLD], [.944, .062, IRON], [1.061, .083, GOLD]]:
		_bar(MID.x, MID.y + band[0], z, length, band[1], band[1], band[2], slope)
	for i in 21:
		var x = FOOT - .5 * i
		var y = .5 * RISE * i / SPAN
		_tube(x, y + .536, z, .022, 1.054, IRON)
		_tube(x, y + .537, z, .043, .094, GOLD)
		if i % 5 == 0:
			_newel(x, y, z)
		if i == 20:
			break
		# Staggered brass lozenges trace the rising waterline.
		var joint = Vector3(x - .25, y + .641, z)
		var a = joint + Vector3(.184, -.081, 0.)
		var c = joint + Vector3(0., .316, 0.)
		var d = joint * 2. - a
		var e = joint * 2. - c
		_tie(a, c, .024, GOLD)
		_tie(c, d, .024, GOLD)
		_tie(d, e, .024, GOLD)
		_tie(e, a, .024, GOLD)
		_bar(joint.x, joint.y, z, .114, .114, .066, LACQUER, Basis(Vector3.BACK, PI * .25))


func _newel(x, y, z):
	_tube(x, y + .62, z, .071, 1.24, LACQUER)
	for h in [.155, .924, 1.192]:
		_tube(x, y + h, z, .094, .089, GOLD)
	_tube(x, y + 1.31, z, .107, .167, WARM)
	for h in [1.234, 1.402]:
		_tube(x, y + h, z, .125, .038, IRON)
	for side in [-1., 1.]:
		_bar(x + side * .104, y + 1.32, z, .017, .162, .018, GOLD)
	_tube(x, y + 1.462, z, .072, .065, GOLD)


func _landing(rail):
	# Close the portion of the old cross rail beyond the new opening.
	var stop = -5.095
	rail.solid(self, Vector3(FOOT, 1., stop), Vector3(.178, 2., 2.09))
	_bar(FOOT, .622, stop, .165, 1.244, 2.09, LACQUER)
	for y in [.137, .996, 1.231]:
		_bar(FOOT, y, stop, .198, .058, 2.094, GOLD)
	for j in range(-4, 5):
		var z = stop + j * .194
		var h = .623 - .093 * absf(j)
		_bar(FOOT + .081, .6, z, .057, h, .084, IRON)
		_bar(FOOT + .113, .6, z, .024, h - .081, .028, COOL)
	_newel(FOOT, 0., -6.073)
	# Paired pilasters and a backlit sign, readable along the bench aisle.
	var x = FOOT + .074
	for z in SIDES:
		_bar(x, 1.815, z, .183, 1.429, .163, IRON)
		_bar(x + .094, 1.965, z, .021, .997, .036, GOLD)
		for k in 3:
			_bar(x, 2.284 + .074 * k, z, .194 + .036 * k, .051, .191 + .045 * k, GOLD)
	_bar(x, 2.872, MID.z, .247, .776, 2.659, GOLD)
	_bar(x, 2.872, MID.z, .281, .694, 2.577, LACQUER)
	rail.solid(self, Vector3(x, 2.872, MID.z), Vector3(.281, .776, 2.58))
	for face in [-1., 1.]:
		var wording = "MUNICIPAL BATHS" if face > 0. else "OVERLOOK  LOCAL"
		_words(wording, Vector3(x + face * .151, 2.897, MID.z), 2.266, Color("ffecab"))
		var tablet = get_child(-1) as Label3D
		tablet.rotation.y = face * PI * .5
		for side in [-1., 1.]:
			_bar(x + face * .143, 2.623, MID.z + side * .58, .021, .022, 1.016, GOLD)
	# Three plumes in a porcelain fan over the cornice.
	for k in range(-2, 3):
		var height = .482 - .077 * absf(k)
		_bar(x, 3.21 + height * .5, MID.z + k * .208, .138, height, .153, IRON)
		_bar(x, 3.21 + height * .5, MID.z + k * .208, .159, height - .064, .084, COOL)
	_spill(Vector3(x + .382, 2.33, MID.z), Color("ffd393"), 1.84, 3.82)
	_spill(MID + Vector3(-.74, 1.944, 0.), Color("8cffe6"), 1.42, 3.69)
