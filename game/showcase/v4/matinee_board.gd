extends RefCounted
## The private club's wired duplicate bills, both read from the same clock.
## The street plate bolts through the blank lintel above the painted name.
## The station plate clips to the last fixed rail bay before the boarding gate.
const FACE = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const TYPE = preload("res://assets/fonts/courier_prime/CourierPrime-Bold.ttf")
const STREET = Vector3(-2.2, 2.98, 28.32)
const PLATFORM = Vector3(76., 18.21, 7.49)
const IRON = 0
const BRASS = 1
const AMBER = 4
const ENAMEL = 6
const CREAM = Color("ffeec6")
const HONEY = Color("ffbd65")
const MINT = Color("84ffdd")

var root: Node3D
var cases = []
var visible := false:
	set(value):
		if value == visible:
			return
		visible = value
		if is_instance_valid(root):
			root.visible = value


func install(w):
	if is_instance_valid(root):
		return
	root = Node3D.new()
	root.name = "HarukiyaMatinees"
	w.add_child(root)
	root.visible = visible
	var bar = w.row.conductor.demo.world.bar_region
	if is_instance_valid(bar):
		_case(w, bar, STREET, false)
	if w.railway.is_inside_tree():
		_case(w, w.railway, PLATFORM, true)


func _case(w, frame, at, platform):
	var unit = Node3D.new()
	unit.name = "PlazaBill" if platform else "StreetBill"
	root.add_child(unit)
	unit.global_transform = frame.global_transform * Transform3D(Basis(Vector3.UP, PI), at)
	unit.hide()
	var scale_x = .74 if platform else 1.
	_housing(w, unit, scale_x, platform)
	_letter(
		unit,
		"HARUKIYA" if platform else "CLUB SET",
		Vector3(-1.29 * scale_x, .292, .134),
		.812 * scale_x,
		.14,
		HONEY
	)
	_letter(
		unit,
		"STREET EXIT" if platform else "ENTER FOR SEATS",
		Vector3(1.27 * scale_x, .292, .134),
		.831 * scale_x,
		.111,
		CREAM
	)
	_letter(unit, "NEXT", Vector3(-1.472 * scale_x, -.258, .138), .414 * scale_x, .114, HONEY)
	var current = _flap(unit, w, 0., .031, 3.426 * scale_x, .267, FACE, CREAM)
	var upcoming = _flap(unit, w, .274 * scale_x, -.258, 2.88 * scale_x, .199, FACE, CREAM)
	var notice = _flap(unit, w, -.324 * scale_x, .291, .972 * scale_x, .17, TYPE, HONEY)
	var clock = _flap(unit, w, .49 * scale_x, .291, .562 * scale_x, .17, TYPE, CREAM)
	cases.append(
		{
			"unit": unit,
			"current": current,
			"upcoming": upcoming,
			"notice": notice,
			"clock": clock,
			"fresh": true
		}
	)


func _housing(w, unit, sx, platform):
	# Reparent only these local MultiMeshes, leaving no independent lights
	# or bodies behind when the player closes the club.
	if not w.groups.is_empty():
		w.flush()
	var before = w.get_child_count()
	var f = Transform3D(Basis.from_scale(Vector3(sx, 1., 1.)), Vector3.ZERO)
	w.mark(f, 0, 0, .044, 3.934, .899, .106, IRON)
	w.mark(f, 0, 0, .098, 3.837, .862, .031, BRASS)
	w.mark(f, 0, 0, .114, 3.794, .829, .024, ENAMEL)
	for y in [-.118, .181]:
		w.mark(f, 0, y, .132, 3.487, .014, .017, BRASS)
	for side in [-1, 1]:
		var outer = side * 1.845
		# Stepped moulding, warm footlights and ribbed corner posts.
		w.mark(f, 0, side * .447, .093, 3.983, .058, .157, BRASS)
		w.mark(f, 0, side * .453, .171, 3.614, .022, .026, IRON)
		w.mark(f, side * 1.759, 0, .141, .027, .797, .026, BRASS)
		w.mark(f, side * 1.926, 0, .133, .031, .813, .041, BRASS)
		for i in range(-2, 3):
			var y = i * .153
			var socket = f * Transform3D(Basis(Vector3.BACK, PI * .25), Vector3(outer, y, .135))
			w.mark(socket, 0, 0, 0, .091, .091, .025, BRASS)
			w.mark(socket, 0, 0, .017, .056, .056, .02, AMBER)
		if platform:
			# Existing rails at 17.75 and 16.99. Keep x=77.7 to 80.3 clear.
			w.mark(f, outer, -.848, .018, .104, .835, .093, IRON)
			for y in [-.46, -1.22]:
				w.mark(f, outer, y, -.014, .177, .081, .185, BRASS)
		else:
			for y in [-.418, .418]:
				w.mark(f, side * 1.902, y, .181, .047, .046, .018, AMBER)
	# Turning west appears to the right when facing out over the rails.
	# The bar stairs appear on the left when looking at the street facade.
	var dir = 1. if platform else -1.
	var arrow_x = 1.267 + dir * .219
	w.mark(f, arrow_x, .212, .14, .426, .012, .018, AMBER)
	for tilt in [-.55, .55]:
		var tip = (
			f * Transform3D(Basis(Vector3.BACK, tilt), Vector3(arrow_x + dir * .197, .212, .14))
		)
		w.mark(tip, 0, 0, 0, .077, .012, .019, AMBER)
	w.flush(47.)
	for _index in range(before, w.get_child_count()):
		w.get_child(before).reparent(unit, false)


func _letter(parent, words, at, width, height, ink):
	var label = Label3D.new()
	parent.add_child(label)
	label.font = FACE
	label.font_size = 96
	label.outline_size = 3
	label.double_sided = false
	label.modulate = ink
	label.position = at
	label.visibility_range_end = 40.
	if words:
		_fit(label, words, width, height)
	return label


func _fit(label, words, width, height):
	var advance = (
		label.font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
	)
	label.pixel_size = minf(height / label.font_size, width / maxf(1., advance))
	label.text = words


func _flap(parent, w, x, y, width, h, font, ink):
	var carrier = MeshInstance3D.new()
	parent.add_child(carrier)
	carrier.position = Vector3(x, y, .145)
	carrier.mesh = BoxMesh.new()
	carrier.mesh.size = Vector3(width, h, .028)
	carrier.material_override = w.materials[IRON]
	carrier.visibility_range_end = 42.
	carrier.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label = _letter(carrier, "", Vector3(0, 0, .019), width, h, ink)
	label.font = font
	return {
		"carrier": carrier, "label": label, "width": width - .067, "height": h * .87, "time": 0.
	}


func _turn(flap, words, animate, delta):
	if flap.label.text != words:
		_fit(flap.label, words, flap.width, flap.height)
		flap.time = .19
	if flap.time <= 0.:
		return
	# A single split-flap drops, hits its stop, and bounces once. Travel
	# out by its swept radius so its bottom edge never goes into the case.
	flap.time = maxf(0., flap.time - delta) if animate else 0.
	var t = 1. - flap.time / .19
	# Limit the leading edge to 29 cm so it stays behind a player leaning on the rail.
	var angle = .49 * (1. - smoothstep(0., .64, t)) - .115 * sin(PI * smoothstep(.64, 1., t))
	flap.carrier.rotation.x = angle
	flap.carrier.position.z = .145 + absf(sin(angle)) * flap.carrier.mesh.size.y * .5


func update(_w, p, current_title, next_title, status, is_live, delta):
	if not visible:
		return
	for board in cases:
		var d = board.unit.position.distance_squared_to(p)
		if d > 48. * 48. or not current_title:
			if not board.fresh:
				board.unit.hide()
				board.fresh = true
			continue
		if board.fresh:
			board.unit.show()
		var pieces = status.strip_edges().rsplit(" ", false, 1)
		var has_clock = pieces.size() == 2 and ":" in pieces[1]
		var notice = pieces[0].strip_edges() if has_clock else status
		var time = pieces[1] if has_clock else ""
		var animate = not board.fresh and d < 16. * 16.
		board.notice.label.modulate = MINT if is_live else HONEY
		_turn(board.current, current_title, animate, delta)
		_turn(board.upcoming, next_title, animate, delta)
		_turn(board.notice, notice, animate, delta)
		_turn(board.clock, time, animate, delta)
		board.fresh = false
