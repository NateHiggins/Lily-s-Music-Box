extends RefCounted
## Five bays of the east brick works face the five bells. A timber bass
## answers the treble across the courtyard. Both instruments play by foot.
const FIRST = Vector3(88.4, -.02, 35.)
const CENTRE = Vector3(88.4, -.02, 41.)
const CASE = Vector3(86., -.02, 41.)
const EBONY = 0
const BRASS = 1
const WALNUT = 2
const AMBER = 4
const BONE = 5
const MALACHITE = 6
const BLUE = 7
var installed = false
var keys = []
var reeds = []
var lights = []
var stops = []
var maestro
var hands = []
var eyebrows = []
var runners = []
var mouth
var gaze


func voice():
	# A stopped flute with a breathy chiff and a pair of beating reeds.
	# Pitch all five taps from one short sample.
	var pipe = AudioStreamWAV.new()
	pipe.format = AudioStreamWAV.FORMAT_16_BITS
	pipe.mix_rate = 24000
	var data = PackedByteArray()
	data.resize(54000)
	for i in 27000:
		var t = float(i) / 24000.
		var p = TAU * 164.814 * t
		var air = sin(p) + .21 * sin(p * 1.006) + .27 * sin(p * 3.) + .108 * sin(p * 5.)
		air += .093 * sin(p * 8.04) * exp(-27. * t)
		air *= smoothstep(0., .047, t) * (1. - smoothstep(.29, 1.11, t))
		data.encode_s16(2 * i, roundi(air * 15500.))
	pipe.data = data
	return pipe


func install(w):
	# Stay clear of town doors. Fit only if all window jambs and the lane
	# below them are still present on this version of the native block.
	var base = Transform3D(Basis(Vector3.UP, PI * .5), CASE)
	for i in 5:
		var at = FIRST + Vector3.BACK * (3. * i)
		var floor_hit = w.blocks.ground(at)
		if not floor_hit or absf(floor_hit.position.y - FIRST.y) > .045:
			return
		var start = at + Vector3(.0, 1.41, .99)
		var wall = w.trace(start, start - Vector3.RIGHT * 2.7)
		if not wall or absf(wall.position.x - CASE.x) > .045:
			return
	var sample = voice()
	for i in 5:
		var bay = base.translated_local(Vector3(3. * (2 - i), 0, 0))
		w.preserved.append(bay.origin)
		cabinet(w, bay, i)
		pedal(w, bay, i, sample)
		# Twin lozenges travel along the corresponding line of the
		# pavement score and resolve at either instrument.
		var line = Transform3D(
			Basis(Vector3.UP, PI * .25), Vector3(98.55, .024, 42. + (i - 2) * .16)
		)
		for side in 2:
			runners.append(glow(w, line, Vector3.ZERO, Vector3(.135, .016, .135)))
	for i in 6:
		pier(w, base.translated_local(Vector3(3. * i - 7.5, 0, 0)))
	for trim in [
		[.17, .34, .64, EBONY],
		[.363, .061, .67, BRASS],
		[2.845, .119, .57, BRASS],
		[2.96, .117, .625, EBONY],
		[3.04, .047, .697, BRASS]
	]:
		w.mark(base, 0, trim[0], trim[2] * .5, 15.46, trim[1], trim[2], trim[3])
	w.service.guard(w, base.translated_local(Vector3(0, 0, .344)), Vector3(15.46, 3.05, .69))
	w.mark(base, 0, 3.324, .316, 8.96, .621, .483, MALACHITE)
	for y in [3.06, 3.609]:
		w.mark(base, 0, y, .59, 9.11, .055, .09, BRASS)
	var title = w.row.title(w, "THE   ORCHESTRION", base * Vector3(0, 3.328, .574), 7.86)
	title.rotation.y = PI * .5
	title.modulate = Color("ffd791")
	title.visibility_range_end = 52.
	for side in [-1., 1.]:
		var end = base.translated_local(Vector3(side * 4.29, 3.32, .623))
		for j in 3:
			w.mark(end, side * .186 * j, 0, 0, .089, .65 - .16 * j, .077, BRASS)
		w.sockets.append(base * Vector3(side * 4.4, 2.68, 1.72))
	conductor(w, base)
	w.flush(64.)
	installed = true


func pier(w, f):
	w.mark(f, 0, 1.58, .266, .315, 2.69, .502, EBONY)
	for j in range(-2, 3):
		w.mark(f, .048 * j, 1.57, .528, .022, 2.35, .054, BRASS)
	for y in [.49, 2.651]:
		w.mark(f, 0, y, .34, .395, .187, .586, BRASS)
		w.mark(f, 0, y, .57, .45, .066, .142, WALNUT)
	w.mark(f, 0, 2.379, .552, .207, .353, .123, AMBER)
	for side in [-1., 1.]:
		w.mark(f, side * .125, 2.379, .558, .031, .421, .142, EBONY)


func cabinet(w, f, i):
	w.mark(f, 0, 1.477, .018, 3., 2.84, .15, WALNUT)
	w.mark(f, 0, 1.573, .11, 2.57, 2.219, .102, MALACHITE)
	for y in [.51, .684, 2.656]:
		w.mark(f, 0, y, .27, 2.611, .065, .33, BRASS)
	# A scalloped sunburst, thirteen graduated flues and a black slot
	# cut across each lip. The centre bay leaves room for the conductor.
	for j in range(-6, 7):
		var arch = f * Transform3D(Basis(Vector3.BACK, .212 * j), Vector3(0, 1.397, .182))
		w.mark(arch, 0, .887, 0, .038, .687, .028, BONE)
		if i == 2 and absi(j) < 4:
			continue
		var x = j * .184
		var h = 1.58 - absf(j) * .128 if i % 2 == 0 else .884 + absf(j) * .116
		w.mark(f, x, .733 + h * .5, .261, .149, h, .155, BRASS)
		w.mark(f, x - .036, .733 + h * .5, .343, .033, h, .021, BONE)
		w.mark(f, x, .733 + h, .276, .17, .064, .198, BONE)
		w.mark(f, x, .895, .334, .143, .066, .04, EBONY)
		w.mark(f, x, .845, .359, .166, .038, .069, BRASS)
	for j in range(-8, 9):
		w.mark(f, j * .144, .54, .468, .127, .184, .074, BONE)
		if (j + 8) % 7 not in [2, 6]:
			w.mark(f, j * .144 + .071, .588, .523, .069, .129, .083, EBONY)
	for j in range(-5, 6):
		w.mark(f, j * .227, 2.766, .371, .056, .056, .056, AMBER)
	stops.append(glow(w, f, Vector3(0, .714, .457), Vector3(2.515, .051, .079)))


func glow(w, f, pos, size):
	var node = MeshInstance3D.new()
	node.mesh = BoxMesh.new()
	node.mesh.size = size
	node.mesh.material = w.materials[BLUE]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.transform = f.translated_local(pos)
	node.visibility_range_end = 39.
	node.hide()
	w.add_child(node)
	return node


func pedal(w, f, i, sample):
	var key = Transform3D(Basis.IDENTITY, FIRST + Vector3.BACK * (i * 3.))
	var pitch = w.service.commons.NOTES[i]
	keys.append([key, pitch])
	w.mark(f, 0, -.009, 1.966, 2.998, .039, 3.64, 3)
	for z in [.801, 3.556]:
		w.mark(f, 0, .018, z, 2.995, .013, .043, BRASS)
	for z in [1.1, 1.3, 1.5]:
		w.mark(f, 0, .027, z, .052, .015, .104, BRASS)
	w.mark(key, 0, .024, 0, 1.96, .027, 1.12, EBONY)
	w.mark(key, 0, .044, 0, 1.889, .021, 1.058, BRASS)
	w.mark(key, 0, .062, 0, 1.805, .018, .979, BONE)
	for j in range(-2, 3):
		var diamond = key * Transform3D(Basis(Vector3.UP, PI * .25), Vector3(0, .079, j * .157))
		w.mark(diamond, 0, 0, 0, .098, .011, .098, AMBER if j + 2 == i else EBONY)
	for side in [-1., 1.]:
		w.mark(key, side * .711, .085, 0, .139, .033, .862, EBONY)
	lights.append(glow(w, key, Vector3(0, .094, 0), Vector3(1.25, .011, .938)))
	var reed = AudioStreamPlayer3D.new()
	reed.stream = sample
	reed.pitch_scale = pow(2., pitch / 12.)
	reed.max_distance = 12.
	reed.volume_db = -11.
	reed.unit_size = 3.
	if AudioServer.get_bus_index("Music") >= 0:
		reed.bus = "Music"
	reed.position = f * Vector3(0, 1.72, .67)
	w.add_child(reed)
	reeds.append(reed)


func conductor(w, base):
	var r = w.row
	maestro = Node3D.new()
	w.add_child(maestro)
	maestro.transform = base.translated_local(Vector3(0, 1.465, .436))
	r.ball(maestro, 0, .012, 0, 1.074, 1.079, .462, "Pearl")
	r.ball(maestro, 0, .005, -.073, 1.173, 1.178, .384, "Black")
	gaze = r.face(maestro, 0, .104, .251, 3.64)
	r.ball(maestro, 0, -.037, .263, .171, .103, .171, "Black")
	mouth = r.ball(maestro, 0, -.229, .227, .184, .074, .093, "Black")
	for s in [-1, 1]:
		eyebrows.append(r.ball(maestro, .156 * s, .278, .188, .208, .047, .056, "Black"))
		# Split moustache and cufflinks, visible from the five pedals.
		r.ball(maestro, .118 * s, -.101, .267, .242, .063, .067, "Black").rotation.z = s * .19
		r.ball(maestro, .241 * s, -.067, .262, .064, .067, .066, "Black")
		r.ball(maestro, s * .14, -.548, .149, .298, .166, .103, "Black").rotation.z = s * .32
		hands.append(r.arm(maestro, Vector3(s * .423, -.116, .127), s, .721))
	r.bar(hands[1], Vector3.ZERO, Vector3(.29, .789, 0), .052, "Black")
	r.ball(hands[1], .29, .789, 0, .104, .104, .104, "Pearl")
	maestro.hide()


func animate(w, pulses, near):
	maestro.visible = near
	var peak = 0.
	var lift = [0., 0.]
	for i in 5:
		var a = pulses[i]
		peak = maxf(peak, a)
		lift[0 if i > 2 else 1] += a * .31
		lights[i].visible = a > .08
		stops[i].visible = a > .08
		for side in 2:
			var note = runners[i * 2 + side]
			note.visible = near and a > .08
			if note.visible:
				note.position.x = 98.55 + (1. - a) * 9.4 * (side * 2 - 1)
		if a > .08:
			lights[i].scale.x = .25 + a * .75
			stops[i].scale.x = .33 + a * .67
	if not near:
		return
	var swing = sin(w.row.age * 3.12)
	maestro.rotation.z = .043 * swing + .164 * (lift[1] - lift[0])
	var expression = minf(1., peak * 1.7)
	mouth.scale.y = .059 + .172 * expression
	mouth.scale.x = .236 - .074 * expression
	gaze.rotation.z = .13 * (lift[1] - lift[0])
	for i in 2:
		var side = i * 2 - 1
		eyebrows[i].rotation.z = side * (.19 - .56 * expression)
		eyebrows[i].position.y = .268 + minf(.074, lift[i] * .5) + .017 * swing
		hands[i].position = Vector3(
			side * (.836 - .092 * peak), .072 + minf(.33, lift[i]) + .103 * side * swing, .291
		)
		hands[i].rotation.z = .22 * swing + side * (.18 + minf(.55, lift[i]))
		if i == 1:
			hands[i].rotation.z -= .92 * peak
