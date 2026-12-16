extends RefCounted
## North court. The arch opens east, so +Z on the drawing is ward +X.
## The deck is real floor. Only the sides, seats and scenery block the guide.
const SITE := Vector3(49, 0, -139)
const IRON := 0
const BRASS := 1
const OAK := 2
const STONE := 3
const AMBER := 4
const BONE := 5
const GREEN := 6
const JADE := 7
const SPRING := 2.66
const ARCH := 4.1
const PARTS := 32
const INKS := ["684038", "ff733a", "ffb41a", "fff481", "9bf36b", "38ffe5", "6eafff", "fb8be3"]

var installed := false
var deck_y := 0.
var _lamps := MultiMesh.new()
var _hit := -1
var _pitch := 0
var _fall := 0.


func install(w):
	if installed:
		return
	var ground = w.blocks.ground(SITE)
	if not ground:
		return
	var f := Transform3D(Basis(Vector3.UP, PI * .5), ground.position)
	# Between the surveyed pavements at X40 and X66. The traffic lane is
	# at X72. Check the apron and spring piers against live geometry too.
	for i in range(-4, 5):
		for z in [-2.15, 0., 2.35]:
			var at := f * Vector3(i * 1.05, 0, z)
			if not _clear(w, at, 6.9):
				return
	# A partial streamed street tile can still be in the ward's staging pool.
	var pending = w.groups
	w.groups = {}
	deck_y = f.origin.y + .22
	_deck(w, f)
	_shell(w, f)
	_audience(w, f)
	_lights(w, f)
	w.flush(89.)
	w.groups = pending
	installed = true


func _clear(w, at: Vector3, height: float) -> bool:
	var g = w.blocks.ground(at)
	if not g or absf(g.position.y - at.y) > .072:
		return false
	return w.galleries.clear_of_walkers(w, at) and not w.trace(
		at + Vector3.UP * .10, at + Vector3.UP * height
	)


func _deck(w, f: Transform3D):
	var floor_body := StaticBody3D.new()
	floor_body.name = "MusicShellDais"
	w.add_child(floor_body)
	floor_body.transform = f
	# Two 11 cm rises. The player's step limit is 30 cm. Extend the shoes
	# through the paving so the stage never floats on the edge of the court.
	for step in [[8.46, .22, 4.4, 0.], [7.28, .11, .48, 2.44]]:
		var size := Vector3(step[0], step[1] + .09, step[2])
		var shoe := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shoe.shape = box
		shoe.position = Vector3(0, size.y * .5 - .09, step[3])
		floor_body.add_child(shoe)
		w.mark(f, 0, shoe.position.y - .012, step[3], size.x, size.y, size.z, IRON)
		w.mark(f, 0, step[1] - .009, step[3], size.x, .018, size.z, OAK)
		w.mark(f, 0, step[1] - .034, step[3] + size.z * .5, size.x, .025, .021, BRASS)
	for i in 22:
		w.mark(f, 0, .221, (i - 10.5) * .196, 8.39, .003, .007, IRON)
	for side in [-1., 1.]:
		for x in [3.49, 3.56]:
			w.mark(f, x * side, .223, 0, .021, .004, 4.22, BRASS)
	# The steps stay open. The central four metres are a clear dance floor.
	w.service.guard(w, f.translated_local(Vector3(0, 0, -2.07)), Vector3(8.32, 4.25, .26))
	for side in [-1., 1.]:
		var rail := f.translated_local(Vector3(side * 4., 0, 0))
		w.service.guard(w, rail, Vector3(.422, 2.89, 4.3))
		for z in [-1.95, 1.95]:
			var leg := rail.translated_local(Vector3(0, 0, z))
			w.mark(leg, 0, 1.54, 0, .286, 2.66, .286, IRON)
			for x in [-.071, .071]:
				w.mark(leg, x, 1.5, .152, .031, 1.82, .034, BRASS)
			for h in [.348, .529, 2.38, 2.61]:
				w.mark(leg, 0, h, 0, .429, .13, .423, GREEN)
				w.mark(leg, 0, h + .059, 0, .458, .033, .455, BRASS)
		for h in [.38, 1.13, 2.69]:
			w.mark(rail, 0, h, 0, .136, .099, 3.86, BRASS)
		for j in range(-6, 7):
			w.mark(rail, 0, .748, j * .273, .037, .713, .037, IRON)
			var jewel := rail * Transform3D(Basis(Vector3.RIGHT, PI * .25), Vector3(0, .84, j * .273))
			w.mark(jewel, 0, 0, 0, .067, .124, .124, BRASS)


func _arc(i: float, radius: float, z: float) -> Vector3:
	var a := PI * i / PARTS
	return Vector3(-cos(a) * radius, SPRING + sin(a) * radius, z)


func _bar(w, f: Transform3D, a: Vector3, b: Vector3, width: float, depth: float, colour: int):
	var chord := Transform3D(Basis(Vector3.BACK, atan2(b.y - a.y, b.x - a.x)), (a + b) * .5)
	w.mark(f * chord, 0, 0, 0, a.distance_to(b) + .013, width, depth, colour)


func _shell(w, f: Transform3D):
	# A fluted acoustic fan with a keyboard dado, nested rolled ribs and
	# a deep copper-green barrel vault. Continue the ribs around the back.
	w.mark(f, 0, 1.397, -2.093, 8.24, 2.565, .21, GREEN)
	for i in range(-23, 24):
		var x := i * .174
		var h := sqrt(ARCH * ARCH - x * x)
		w.mark(f, x, SPRING + h * .5, -2.094, .174, h + .05, .21, GREEN)
		var rise := 1.13 + .57 * (1. + cos(i * .332))
		w.mark(f, x, .31 + rise * .5, -1.929, .131, rise, .125, OAK)
		w.mark(f, x, rise + .307, -1.908, .135, .044, .18, BRASS)
		w.mark(f, x, .618, -1.831, .162, .496, .066, BONE)
		if posmod(i, 7) in [0, 1, 3, 4, 5]:
			w.mark(f, x + .087, .736, -1.786, .088, .273, .066, IRON)
	for i in PARTS:
		_bar(w, f, _arc(i, ARCH, 0), _arc(i + 1, ARCH, 0), .246, 4.52, GREEN)
		for layer in [[4.229, 2.295, .144, BRASS], [4.095, 2.295, .149, IRON],
				[3.963, 2.295, .092, AMBER], [3.884, 2.295, .088, BRASS],
				[4., -2.234, .151, BRASS], [3.951, .592, .186, IRON], [3.951, -.675, .186, IRON]]:
			_bar(w, f, _arc(i, layer[0], layer[1]), _arc(i + 1, layer[0], layer[1]), layer[2], .137, layer[3])
		if i % 2:
			_bar(w, f, _arc(i, .56, -1.89), _arc(i, 3.98, -1.89), .078, .082, BRASS)
			_bar(w, f, _arc(i, .85, -1.833), _arc(i, 3.41, -1.833), .026, .034, AMBER)
			var crown := f * Transform3D(Basis(Vector3.BACK, -PI * i / PARTS), _arc(i, ARCH, 2.377))
			w.mark(crown, 0, 0, 0, .093, .093, .07, BONE)
	# The central seal is drawn as two linked eighth notes.
	for i in 24:
		var a := Vector3(cos(i * TAU / 24.), sin(i * TAU / 24.), 0.)
		var b := a.rotated(Vector3.BACK, TAU / 24.)
		var hub := Vector3(0, 2.72, -1.756)
		_bar(w, f, hub + a * .779, hub + b * .779, .094, .076, BRASS)
	for i in 2:
		var x := -.204 + i * .442
		var y := 2.41 + i * .137
		w.mark(f, x, y + .359, -1.69, .071, .743, .08, BONE)
		for j in range(-2, 3):
			w.mark(f, x - .11 + j * .01, y + j * .04, -1.69, .275 - .036 * absi(j), .045, .087, BONE)
	_bar(w, f, Vector3(-.217, 3.108, -1.69), Vector3(.266, 3.249, -1.69), .135, .09, BONE)
	# Gilt hanging nameboard. The smaller cue is visible from the central walk.
	for side in [-1., 1.]:
		w.mark(f, side * 1.656, 5.73, 2.06, .042, 1.192, .042, BRASS)
		for i in 3:
			w.mark(f, side * (2.141 + .123 * i), 5.014, 2.064, .071, .432 - i * .119, .171, BRASS)
	w.mark(f, 0, 4.982, 2.04, 4.15, 1.069, .178, BRASS)
	w.mark(f, 0, 4.982, 2.135, 4.032, .96, .056, IRON)
	w.mark(f, 0, 4.809, 2.165, 3.61, .02, .01, BRASS)
	for line in [["MUSIC SHELL", 5.096, 3.67], ["STEP UP TO PLAY", 4.655, 2.38]]:
		var label = w.row.title(w, line[0], Vector3.ZERO, line[2])
		label.transform = f.translated_local(Vector3(0, line[1], 2.18))
		label.modulate = Color("ffe5a1")
		label.double_sided = false
		label.visibility_range_end = 43.
	for x in [-2.76, 0., 2.76]:
		w.sockets.append(f * Vector3(x, 3.3, .975))


func _audience(w, f: Transform3D):
	# A low terrazzo island with radial keys and an open central approach.
	# Lay each tile at the local grade, avoiding the existing curb flags.
	for i in range(-5, 6):
		for j in range(-3, 4):
			if absi(i) + absi(j) > 7:
				continue
			var at := f * Vector3(i * 1.32, 0, 7.35 + j * 1.32)
			var hit = w.blocks.ground(at)
			if not hit or absf(hit.position.y - at.y) > .09:
				continue
			var tile := Transform3D(Basis(Quaternion(Vector3.UP, hit.normal)) * f.basis, hit.position)
			var border := absi(i) == 5 or absi(j) == 3 or absi(i) + absi(j) == 7
			w.mark(tile, 0, -.014, 0, 1.32, .04, 1.32, IRON)
			w.mark(tile, 0, -.013, 0, 1.292, .047, 1.292, GREEN if border else STONE)
			if border:
				var jewel := tile * Transform3D(Basis(Vector3.UP, PI * .25), Vector3.ZERO)
				w.mark(jewel, 0, .013, 0, .398, .007, .398, BRASS)
				w.mark(jewel, 0, .017, 0, .301, .008, .301, IRON)
	var disk := f.translated_local(Vector3(0, .016, 7.35))
	for i in 48:
		var ring := disk.rotated_local(Vector3.UP, TAU * i / 48.)
		w.mark(ring, 0, 0, 1.48, .168, .009, .336, BRASS)
		w.mark(ring, 0, .006, 1.48, .126, .008, .299, IRON if posmod(i, 12) in [1,3,6,8,10] else BONE)
		if i % 6 == 0:
			w.mark(ring, 0, .005, .888, .076, .011, .63, GREEN)
	# Two seating banks, the centre lane open to performers and pedestrians.
	for side in [-1., 1.]:
		for depth in [5., 9.]:
			var seat := f.translated_local(Vector3(side * 4., 0, depth))
			var ground = w.blocks.ground(seat.origin)
			if ground and _clear(w, seat.origin, 1.31):
				seat.origin = ground.position
				_bench(w, seat)
		for depth in [3., 11.]:
			var post := f.translated_local(Vector3(side * 6., 0, depth))
			var ground = w.blocks.ground(post.origin)
			if ground and _clear(w, post.origin, 4.014):
				post.origin = ground.position
				_boulevard(w, post)


func _bench(w, f: Transform3D):
	w.service.guard(w, f, Vector3(2.4, .97, .678))
	for x in [-1.113, 1.113]:
		for z in [-.222, .222]:
			w.mark(f, x, .248, z, .098, .50, .083, IRON)
			w.mark(f, x, .068, z, .143, .12, .141, BRASS)
		w.mark(f, x, .636, .251, .085, .667, .097, IRON)
		w.mark(f, x, .569, -.211, .082, .227, .077, IRON)
		w.mark(f, x, .683, .027, .093, .06, .552, BRASS)
	for i in 4:
		w.mark(f, 0, .453, i * .123 - .216, 2.161, .057, .112, OAK)
		w.mark(f, 0, .606 + i * .096, .224 + i * .025, 2.161, .083, .062, OAK)
	w.mark(f, 0, .948, .297, 2.36, .041, .067, BRASS)


func _boulevard(w, f: Transform3D):
	w.service.guard(w, f, Vector3(.797, 3.4, .797))
	for layer in [[.137, .75, .277, IRON], [.285, .82, .056, BRASS], [.392, .622, .173, GREEN],
			[.523, .68, .096, IRON], [.646, .412, .178, BRASS], [1.671, .176, 2.28, GREEN],
			[2.479, .298, .154, BRASS], [2.614, .375, .099, IRON], [2.9, .374, .496, AMBER],
			[3.188, .524, .098, IRON], [3.261, .419, .052, BRASS], [3.356, .245, .157, GREEN],
			[3.474, .115, .132, BRASS]]:
		w.mark(f, 0, layer[0], 0, layer[1], layer[2], layer[1], layer[3])
	for x in [-.184, .184]:
		for z in [-.184, .184]:
			w.mark(f, x, 2.893, z, .039, .53, .039, IRON)
	w.sockets.append(f * Vector3(0, 2.815, -.438))


# The upper bulbs are mirrored by eight flush footlights facing the player
# on the boards. One score clock drives both, including rests and loop wrap.
func _lights(w, f: Transform3D):
	var glass := StandardMaterial3D.new()
	glass.vertex_color_use_as_albedo = true
	glass.vertex_color_is_srgb = true
	glass.emission_enabled = true
	glass.emission = Color.WHITE
	glass.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	glass.emission_energy_multiplier = 2.25
	var lens := SphereMesh.new()
	lens.radial_segments = 14
	lens.rings = 6
	lens.material = glass
	_lamps.transform_format = MultiMesh.TRANSFORM_3D
	_lamps.use_colors = true
	_lamps.mesh = lens
	_lamps.instance_count = 16
	for i in 8:
		var p := _arc(2. + 4. * i, 4.123, 2.427)
		var x := (i - 3.5) * .82
		w.mark(f, p.x, p.y, 2.369, .267, .267, .101, IRON)
		w.mark(f, x, .232, 2.022, .486, .026, .262, BRASS)
		w.mark(f, x, .243, 2.022, .437, .018, .227, IRON)
		_lamps.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(.239, .239, .186)), p))
		_lamps.set_instance_transform(i + 8, Transform3D(
			Basis.from_scale(Vector3(.38, .077, .183)), Vector3(x, .245, 2.022)))
		_lit(i, Color("ff9b44"))
	var bulbs := MultiMeshInstance3D.new()
	bulbs.name = "ShellFootlights"
	bulbs.multimesh = _lamps
	bulbs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bulbs.visibility_range_end = 79.
	w.add_child(bulbs)
	bulbs.transform = f


func _lit(i: int, color: Color):
	_lamps.set_instance_color(i, color)
	_lamps.set_instance_color(i + 8, color)


func pulse(index: int, pitch: int):
	if not installed:
		return
	if _hit >= 0:
		_lit(_hit, Color("ff9b44"))
	_hit = index if index >= 0 and index < 8 else -1
	_pitch = clampi(pitch, 0, 7)
	_fall = 0.
	if _hit >= 0:
		_lit(_hit, Color(INKS[_pitch]).lerp(Color.WHITE, .46 if _pitch else 0.))


func advance(_w, _p, delta):
	if _hit < 0 or _fall >= 1. or not _pitch:
		return
	_fall = minf(1., _fall + delta * 5.)
	_lit(_hit, Color(INKS[_pitch]).lerp(Color.WHITE, .46 * (1. - _fall)))
