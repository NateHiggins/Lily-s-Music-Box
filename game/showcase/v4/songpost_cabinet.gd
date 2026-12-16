extends Node3D
## Two pneumatic music desks. All coordinates are floor-local. The caller
## owns input, collision, sound and the score clock. Only a stroke animates.
const Joinery = preload("res://showcase/shop_backdrops.gd")
const LETTERS = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const INK = Color("171620")
const EBONY = Color("302129")
const WALNUT = Color("743a23")
const COPPER = Color("a65932")
const BRASS = Color("cf904c")
const GILT = Color("ffce78")
const PAPER = Color("ffebbe")
const LEMON = Color("ffbf49")
const SEA = Color("60ffda")
const RED = Color("9a3137")
const BLUE = Color("15546b")
const STEP = .192
const PITCH = .078
const REST = 1.565
const AXLE = Vector3(0, 1.466, .321)

var _market := false
var _enamel: Color
var _pilot: Color
var _kit
var _finishes := {}
var _caption: Label3D
var _action: Label3D
var _titles: Array[Label3D] = []
var _parts := MultiMesh.new()
var _pieces := []
var _keys := []
var _score := []
var _carriers := [[], []]
var _rim := []
var _shuttle := []
var _signal := []
var _stroke: Tween
var _tune := -1
var _beat := -2
var _down := -1
var _selection := -1
var _armed := false
var _wheel := 0.
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _piston := Vector2.ZERO


func install(is_market: bool) -> void:
	if _caption:
		return
	_market = is_market
	_enamel = Color("0e5049") if _market else Color("682039")
	_pilot = SEA if _market else LEMON
	_kit = Joinery.new()
	add_child(_kit)
	_casework()
	_marquee()
	_recorder()
	_keyboard()
	# The backdrop helper allocates a guard for full rooms. This desk's
	# owner fits its own footprint, so recycle the empty guard with the moulds.
	_kit.add_child(_kit.guards)
	_kit._bake()
	for child in _kit.get_children():
		var finish: StandardMaterial3D = child.material_override
		finish.emission_enabled = true
		finish.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		finish.emission = Color.WHITE
		finish.emission_energy_multiplier = 1.45 if child.name == "Backdrops_glow" else .32
		child.visibility_range_end = 43.
	_finishes.clear()
	_install_mechanism()
	display(0, -1, -1, false)


func set_caption(text: String) -> void:
	_letter(_caption, text.replace("\n", " "), 1.423, .088)


func set_action(text: String) -> void:
	_letter(_action, text, .268, .072)


func _letter(label: Label3D, text: String, width: float, height: float) -> void:
	if label.text == text:
		return
	label.text = text
	var span := LETTERS.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	label.pixel_size = minf(height / 64., width / maxf(1., span))


func _legend(text: String, at: Vector3, width: float, height: float) -> Label3D:
	var label := Label3D.new()
	label.font = LETTERS
	label.font_size = 64
	label.outline_size = 0
	label.double_sided = false
	label.modulate = PAPER
	label.position = at
	label.visibility_range_end = 21.
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_letter(label, text, width, height)
	add_child(label)
	return label


# Use the shop's indexed static batches for mouldings, castings and lamps.
func _paint(color: Color, finish: String) -> Material:
	var key := [color, finish]
	if not _finishes.has(key):
		_finishes[key] = _kit._tone(color, finish)
	return _finishes[key]


func _bar(x, y, z, w, h, d, color, roll := 0., finish := "matte"):
	var part = _kit._box(_kit, Vector3(x, y, z), Vector3(w, h, d), _paint(color, finish))
	part.rotation.z = roll


func _pipe(x, y, z, radius, height, color, axis := Vector3.UP):
	var part = _kit._drum(_kit, Vector3(x, y, z), radius, height, _paint(color, "metal"))
	part.quaternion = Quaternion(Vector3.UP, axis)


func _casework():
	# Ventilated walnut chassis. Carry the dentils, bands and feet around
	# all four sides so the desk reads as a free-standing street fixture.
	_bar(0, 1.32, -.09, 1.69, 2.44, .738, WALNUT)
	for cut in [
		[.058, 1.846, .116, 1.132, INK], [.123, 1.816, .036, 1.09, BRASS],
		[.168, 1.777, .064, 1.043, EBONY], [.429, 1.722, .47, .981, WALNUT],
		[.68, 1.802, .051, 1.072, BRASS], [.723, 1.786, .05, 1.04, INK],
		[1.253, 1.815, .048, 1.057, BRASS], [1.29, 1.773, .033, .945, EBONY],
		[2.307, 1.82, .061, .915, BRASS], [2.638, 1.84, .053, .944, BRASS],
		[2.687, 1.776, .049, .884, INK]
	]:
		_bar(0, cut[0], 0, cut[1], cut[2], cut[3], cut[4])
	_bar(0, 1.495, -.467, 1.465, 1.47, .04, EBONY)
	_bar(0, 1.49, -.492, 1.396, 1.407, .022, _enamel)
	for i in 8:
		_bar(0, 1.578 + i * .066, -.516, .876, .024, .047, INK)
	for s in [-1., 1.]:
		for z in [-.409, .201]:
			_pipe(s * .842, 1.524, z, .059, 2.123, BRASS)
			for y in [.817, 1.183, 1.434, 2.159, 2.517]:
				_pipe(s * .842, y, z, .077, .053, EBONY)
		_bar(s * .846, 1.758, -.098, .029, .827, .431, EBONY)
		for j in 5:
			_bar(s * .872, 1.751, -.098 + (j - 2) * .073, .028, .65 - abs(j - 2) * .113, .036, BRASS)
		_bar(s * .518, .428, .499, .565, .37, .029, EBONY)
		_bar(s * .518, .428, .518, .532, .322, .017, _enamel)
		for j in 5:
			_bar(s * .518, .428 + (j - 2) * .058, .537, .46 - abs(j - 2) * .086, .023, .035, BRASS)
	_pipe(0, .417, .52, .216, .05, BRASS, Vector3.BACK)
	_pipe(0, .417, .549, .187, .027, INK, Vector3.BACK)
	# Ribbed loudspeaker grille beneath the pneumatic keys.
	for j in range(-4, 5):
		_bar(j * .038, .417, .566, .014, 2. * sqrt(.17 ** 2 - (j * .038) ** 2), .018, GILT)


func _marquee():
	_bar(0, 2.47, 0, 1.771, .293, .863, _enamel, 0., "gloss")
	_bar(0, 2.47, .436, 1.649, .248, .028, GILT)
	_bar(0, 2.47, .455, 1.616, .215, .018, INK)
	var nameplate := _legend("SONGPOST", Vector3(0, 2.474, .47), 1.18, .209)
	nameplate.visibility_range_end = 43.
	# Market fanlight and yard skyline share a raised winged letter.
	for s in [-1., 1.]:
		for k in 3:
			_bar(s * (.648 + k * .059), 2.47, .471, .027, .139 - .032 * k, .021, _pilot, -.26 * s, "glow")
		for j in 5:
			var x: float = (.293 + .108 * j) * s
			if _market:
				_bar(x, 2.742, .17, .079, .301 - .029 * j, .178, BRASS, -.144 * (j + 1) * s)
				_bar(x, 2.742, .264, .046, .262 - .029 * j, .015, _enamel, -.144 * (j + 1) * s)
			else:
				var h := .197 - .029 * j
				_bar(x, 2.71 + h * .5, .039, .105, h, .332, _enamel)
				_bar(x, 2.715 + h * .5, .212, .033, h * .71, .02, LEMON, 0., "glow")
		for k in 3:
			_bar(s * (.316 + k * .039), 2.745 + .048 * k, .326, .172 + k * .071, .034, .08, GILT, s * .09)
	_pipe(0, 2.712, 0, .236, .664, BRASS, Vector3.BACK)
	_pipe(0, 2.712, .338, .215, .069, _enamel, Vector3.BACK)
	_bar(0, 2.762, .389, .321, .185, .04, INK)
	for s in [-1., 1.]:
		_bar(s * .071, 2.788, .429, .173, .018, .009, INK, s * .535)
	_moving(_signal, Vector3(0, 2.762, .413), Vector3(.292, .156, .014), PAPER)


func _recorder():
	# The paper is ruled from the silent baseline upward. One die per
	# column punches an oblong hole, with a short dash for a rest.
	_bar(0, 1.338, .32, 1.735, .132, .17, _enamel)
	_bar(0, 1.338, .409, 1.545, .119, .027, INK)
	_caption = _legend("", Vector3(0, 1.338, .427), 1.423, .088)
	_bar(0, 1.838, .294, 1.755, .895, .087, INK)
	_bar(0, 1.837, .342, 1.536, .682, .026, PAPER)
	for i in 8:
		_bar(0, REST + i * PITCH, .355, 1.53, .004, .003, Color("bd9061"))
		var x := (i - 3.5) * STEP
		if i:
			_bar(x - STEP * .5, 1.839, .356, .006 if i == 4 else .003, .625, .004, COPPER)
		var punch := []
		_moving(punch, Vector3(x, REST, .363), Vector3(.106, .046, .011), INK)
		_moving(punch, Vector3(x, REST, .364), Vector3(.124, .03, .012), INK)
		_score.append(punch)
	for y in [AXLE.y, 2.211]:
		_pipe(0, y, AXLE.z, .064, 1.531, BRASS, Vector3.RIGHT)
		for s in [-1., 1.]:
			_pipe(.736 * s, y, AXLE.z, .076, .043, GILT, Vector3.RIGHT)
			_pipe(.699 * s, y, AXLE.z, .071, .024, EBONY, Vector3.RIGHT)
	# The lower roller indexes by one flute on every sounded or silent beat.
	for j in 12:
		var angle := j * TAU / 12.
		var grip := Transform3D(Basis(Vector3.RIGHT, angle), AXLE).translated_local(Vector3(0, 0, .065))
		_moving(_rim, grip.origin, Vector3(1.358, .013, .008), GILT if j % 3 else INK, grip.basis)
	for side in 2:
		var s := -1. if side == 0 else 1.
		var x := s * .843
		# Two return tubes carry striped brass capsules in opposite phases.
		for edge in [-1, 1]:
			_bar(x + edge * .061, 1.836, .416, .009, .825, .011, GILT)
		for y in [1.451, 2.221]:
			_pipe(x, y, .36, .077, .131, BRASS)
			_pipe(x, y, .36, .079, .041, _enamel)
		for k in range(-2, 3):
			var color := BRASS if abs(k) == 2 else (_pilot if k else INK)
			_moving(_carriers[side], Vector3(x, 1.839 + .031 * k, .38), Vector3(.096, .031, .078), color)
		_moving(_shuttle, Vector3(s * .084, 1.839, .372), Vector3(.017, .633, .016), RED)
		_moving(_shuttle, Vector3(0, 1.839 + s * .313, .383), Vector3(.183, .027, .021), RED)
		_moving(_shuttle, Vector3(0, 1.839 + s * .326, .401), Vector3(.118, .046, .022), _pilot)


func _keyboard():
	_bar(0, .983, .377, 1.741, .509, .249, EBONY)
	for y in [.752, .98, 1.225]:
		_bar(0, y, .505, 1.716, .022, .025, BRASS)
	var names := ["PLAY", "NEXT", "BUY", "LAST"] if _market else ["PLAY", "ROLL", "FILE", "LAST"]
	for i in 12:
		var top := i < 8
		var x := (i - 3.5) * STEP if top else (i - 9.5) * .386
		var y := 1.12 if top else .84
		var width := .149 if top else .342
		var cap := []
		_bar(x, y, .509, width + .031, .166, .021, INK)
		_moving(cap, Vector3(x, y, .544), Vector3(width, .137, .051), BRASS)
		var colour := PAPER if top else _enamel
		if top and _market:
			colour = BLUE if i < 4 else RED
		_moving(cap, Vector3(x, y, .571), Vector3(width - .018, .113, .01), colour)
		if top:
			if _market:
				_bank_letter(cap, x, y, i >= 4)
			else:
				_numeral(cap, x, y, i + 1)
		else:
			var title := _legend(names[i - 8], Vector3(x, y, .579), .268, .072)
			_titles.append(title)
			if i == 10:
				_action = title
		_keys.append(cap)


func _numeral(cap, x, y, number):
	# Enamelled Roman hour marks on the eight ivory keys.
	var stamp: String = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"][number - 1]
	var at: float = x - .012 * (stamp.length() - 1) - (.011 if number >= 4 else 0.)
	for letter in stamp:
		if letter == "V":
			for s in [-1, 1]:
				_moving(cap, Vector3(at + .011 + .009 * s, y, .578), Vector3(.009, .064, .003), INK, Basis(Vector3.BACK, -.29 * s))
			at += .046
		else:
			_moving(cap, Vector3(at, y, .578), Vector3(.009, .061, .003), INK)
			at += .024


func _bank_letter(cap, x, y, second):
	if second:
		for i in range(-1, 2):
			_moving(cap, Vector3(x, y + i * .031, .578), Vector3(.044, .009, .003), PAPER)
		for s in [-1, 1]:
			_moving(cap, Vector3(x + s * .021, y, .578), Vector3(.011, .058, .003), PAPER)
	else:
		for s in [-1, 1]:
			_moving(cap, Vector3(x + .012 * s, y, .578), Vector3(.011, .071, .003), PAPER, Basis(Vector3.BACK, s * .32))
		_moving(cap, Vector3(x, y - .008, .578), Vector3(.033, .01, .003), PAPER)


# One moving batch. A key, its bevel and its stamped marks all share travel.
func _moving(group: Array, at: Vector3, size: Vector3, hue: Color, turn := Basis.IDENTITY):
	group.append(_pieces.size())
	_pieces.append([Transform3D(turn.scaled_local(size), at), hue])


func _install_mechanism():
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.metallic = .13
	finish.roughness = .34
	finish.emission_enabled = true
	finish.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	finish.emission = Color.WHITE
	finish.emission_energy_multiplier = .58
	_parts.transform_format = MultiMesh.TRANSFORM_3D
	_parts.use_colors = true
	_parts.mesh = BoxMesh.new()
	_parts.mesh.material = finish
	_parts.instance_count = _pieces.size()
	for i in _pieces.size():
		_parts.set_instance_transform(i, _pieces[i][0])
		_parts.set_instance_color(i, _pieces[i][1])
	var draw := MultiMeshInstance3D.new()
	draw.name = "PneumaticAction"
	draw.multimesh = _parts
	draw.visibility_range_end = 43.
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(draw)


func _shift(ids: Array, offset: Vector3):
	for i in ids:
		var home: Transform3D = _pieces[i][0]
		_parts.set_instance_transform(i, home.translated(offset))


func _press(index: int, down: bool):
	if index < 0:
		return
	var travel := -.043 if down else 0.
	_shift(_keys[index], Vector3(0, 0, travel))
	if index >= 8:
		_titles[index - 8].position.z = .579 + travel


func display(tune: int, beat: int, pushed: int, armed: bool, selection: int = -1) -> void:
	if not _caption:
		return
	if pushed != _down:
		_press(_down, false)
		_down = pushed if pushed >= 0 and pushed < 12 else -1
		_press(_down, true)
	if armed != _armed or selection != _selection:
		_armed = armed
		_selection = selection
		_parts.set_instance_color(_signal[0], SEA if armed else PAPER)
		for i in 12:
			var lit := i == selection
			if _market and i < 8 and selection in [0, 4]:
				lit = (i < 4) == (selection == 0)
			var rim := SEA if lit else BRASS
			if i == 10 and armed:
				rim = LEMON if lit else SEA
			_parts.set_instance_color(_keys[i][0], rim)
	var moved := beat != _beat
	if not moved and tune == _tune:
		return
	_tune = tune
	_beat = beat
	for i in 8:
		var note := (tune >> (3 * i)) & 7
		for part in _score[i]:
			var pose: Transform3D = _pieces[part][0]
			pose.origin.y += PITCH * note
			if note == 0:
				pose.basis = pose.basis.scaled_local(Vector3(.62, .31, 1.))
			_parts.set_instance_transform(part, pose)
			_parts.set_instance_color(part, RED if i == beat else INK)
	if not moved:
		return
	_shift(_shuttle, Vector3((beat - 3.5) * STEP, 0, 0) if beat >= 0 else Vector3(0, 0, -.3))
	if _stroke:
		_stroke.kill()
	_from = _piston
	_to = Vector2.ZERO
	var start := _wheel
	if beat >= 0:
		var pitch := (tune >> (3 * beat)) & 7
		_to = Vector2(.201 if beat % 2 else -.201, (pitch - 3.5) * .062)
	_stroke = create_tween()
	_stroke.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_stroke.tween_method(_feed.bind(start), 0., 1., .105)


func _feed(t: float, start: float):
	_piston = _from.lerp(_to, t)
	for side in 2:
		_shift(_carriers[side], Vector3.UP * _piston[side])
	_wheel = fposmod(start + (t * TAU / 12. if _beat >= 0 else 0.), TAU)
	var turn := Basis(Vector3.RIGHT, _wheel)
	for i in _rim:
		var pose: Transform3D = _pieces[i][0]
		pose.origin = AXLE + turn * (pose.origin - AXLE)
		pose.basis = turn * pose.basis
		_parts.set_instance_transform(i, pose)
