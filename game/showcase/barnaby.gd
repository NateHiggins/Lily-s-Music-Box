extends Node3D
## BARNABY: the bodega's mechanical salesman. A brass register-style head
## whose face is a 32 x 12 field of real spinning vanes, black on one side
## and signal yellow on the other.
##
## Local frame: faces +Z, origin at the centre of the head, which is also the
## centre of the 1.38 m x 0.54 m screen. No collision, no HUD, no sound and
## no files beyond this script. Call setup() once after add_child().
##
##   emote(mood)            neutral, amused, worried, shocked, sly, hearts.
##                          A mood other than neutral holds, then relaxes.
##                          Over a board, the face shows for the hold and the
##                          board comes back.
##   display_board(levels)  384 bytes, row major from the top left, 0-4.
##                          An empty array returns to the face.
##   show_face()            leave board mode.
##   vane_point(col,row)    global centre of one vane, for hands.
##   is_settled()           true when no vane is turning.

const COLUMNS := 32
const ROWS := 12
const COUNT := 384
const SCREEN := Vector2(1.38, .54)
const MOODS := ["neutral", "amused", "worried", "shocked", "sly", "hearts"]
## Hand-acted parts are posed on twos of a 24 frame second.
const ACTING_FPS := 12.

const BLACK := Color(.035, .033, .03)
const YELLOW := Color(.98, .80, .09)
const BRASS := Color(.80, .58, .22)
const BRASS_DARK := Color(.46, .31, .11)
const ENAMEL := Color(.07, .065, .06)
const MARBLE := Color(.86, .83, .76)
const STRAW := Color(.87, .74, .44)
const RIBBON := Color(.42, .06, .07)
const PAPER := Color(.94, .90, .78)

var mood := "neutral"

var _built := false
var _vanes := MultiMesh.new()
var _angle := PackedFloat32Array()
var _speed := PackedFloat32Array()
var _goal := PackedFloat32Array()
var _wait := PackedFloat32Array()
var _shown := PackedByteArray()
var _next := PackedByteArray()
var _turning := PackedByteArray()
var _moving := 0
var _board := PackedByteArray()
var _face := PackedByteArray()
var _hold := 0.
var _over_board := 0.
var _clock := 0.
var _acted := 0.
var _blink_at := 3.
var _glance := 0
var _glance_at := 2.
var _twitch := 0
var _random := RandomNumberGenerator.new()

var _body := Node3D.new()
var _brows: Array[Node3D] = []
var _hat := Node3D.new()
var _tie := Node3D.new()
var _crank := Node3D.new()
var _flags: Array[Node3D] = []
var _receipt: MeshInstance3D
# Sprung values for the acted parts: [value, velocity, target].
var _parts := {}


func setup() -> void:
	if _built:
		return
	_built = true
	_random.seed = 1929
	add_child(_body)
	_case()
	_screen()
	_features()
	for key: String in ["brow_l", "brow_r", "lift_l", "lift_r", "hat_tilt", "hat_lift", "tie", "droop", "crank", "flags", "lean", "receipt"]:
		_parts[key] = [0., 0., 0.]
	_face.resize(COUNT)
	_pose("neutral")
	_compose()
	_show(_face, false)
	_act(0.)


func emote(next_mood: String, hold := 2.6) -> void:
	if not _built:
		return
	if next_mood not in MOODS:
		push_warning("Barnaby has no mood named %s" % next_mood)
		next_mood = "neutral"
	mood = next_mood
	_hold = hold if mood != "neutral" else 0.
	if not _board.is_empty():
		_over_board = maxf(hold, .6)
	_pose(mood)
	if mood == "shocked":
		_parts.hat_lift[1] = .7
		_parts.crank[1] = 9.
	_compose()
	_show(_face, true)


func display_board(levels: PackedByteArray) -> void:
	if not _built:
		return
	if levels.is_empty():
		show_face()
		return
	if levels.size() != COUNT:
		push_warning("Barnaby's board needs %d levels, got %d" % [COUNT, levels.size()])
		return
	_board = levels.duplicate()
	if _over_board <= 0.:
		_show(_board, true)


func show_face() -> void:
	if not _built:
		return
	_board = PackedByteArray()
	_over_board = 0.
	_compose()
	_show(_face, true)


func vane_point(column: int, row: int) -> Vector3:
	return to_global(_cell(clampi(column, 0, COLUMNS - 1), clampi(row, 0, ROWS - 1)))


func is_settled() -> bool:
	return _moving == 0


func _process(delta: float) -> void:
	if not _built:
		return
	_clock += delta
	if _hold > 0.:
		_hold -= delta
		if _hold <= 0.:
			mood = "neutral"
			_pose(mood)
			if _board.is_empty() or _over_board > 0.:
				_compose()
				_show(_face, false)
	var showing_face := _board.is_empty() or _over_board > 0.
	if _over_board > 0.:
		_over_board -= delta
		if _over_board <= 0. and not _board.is_empty():
			_show(_board, true)
			showing_face = false
	if showing_face:
		_idle()
	_spin(delta)
	# The gestures tick on twos. The vanes keep their own continuous clock.
	_acted += delta
	var frame := 1. / ACTING_FPS
	if _acted >= frame:
		var step := floorf(_acted / frame) * frame
		_acted -= step
		_act(minf(step, .25))


# ---------------------------------------------------------------- the face

func _idle() -> void:
	var changed := false
	if _clock >= _glance_at:
		_glance = _random.randi_range(-1, 1)
		_glance_at = _clock + _random.randf_range(1.8, 4.6)
		_twitch = _random.randi_range(0, 1)
		changed = true
	var blinking := _clock >= _blink_at
	if blinking and _clock >= _blink_at + .15:
		_blink_at = _clock + _random.randf_range(2.8, 6.2)
		blinking = false
		changed = true
	if changed or blinking != _was_blinking:
		_was_blinking = blinking
		_compose()
		_show(_face, false)

var _was_blinking := false


func _compose() -> void:
	_face.fill(0)
	var blink := _was_blinking and mood in ["neutral", "worried", "sly"]
	for side: int in [-1, 1]:
		var x := 9 if side < 0 else 22
		match mood:
			"amused":
				_dots([Vector2i(x - 2, 4), Vector2i(x - 1, 3), Vector2i(x, 3), Vector2i(x + 1, 4)], 4)
				_dots([Vector2i(x - 2, 5), Vector2i(x + 1, 5)], 2)
			"shocked":
				_block(x - 2, 1, 5, 5, 4)
				_dots([Vector2i(x - 2, 1), Vector2i(x + 2, 1), Vector2i(x - 2, 5), Vector2i(x + 2, 5)], 1)
				_dots([Vector2i(x, 3)], 0)
			"hearts":
				# Two lobes, a full middle and a point.
				_dots([Vector2i(x - 2, 1), Vector2i(x - 1, 1), Vector2i(x + 1, 1), Vector2i(x + 2, 1)], 4)
				_block(x - 3, 2, 7, 2, 4)
				_block(x - 2, 4, 5, 1, 4)
				_block(x - 1, 5, 3, 1, 4)
				_dots([Vector2i(x, 6)], 4)
				_dots([Vector2i(x - 2, 2)], 2)
			"sly":
				# A suspicious squint: two heavy lids with the pupil hard
				# over to one side. The brass brows do the rest.
				_block(x - 2, 3, 5, 2, 4)
				_block(x - 2, 2, 5, 1, 1)
				_block(x + 1, 4, 1, 1, 0)
			"worried":
				if blink:
					_block(x - 2, 4, 5, 1, 3)
				else:
					_block(x - 2, 3, 5, 3, 4)
					_block(x + _glance, 4, 1, 2, 0)
				# Inner ends of the brows climb.
				var inner := 1 if side < 0 else -1
				_dots([Vector2i(x - inner * 2, 1), Vector2i(x - inner, 1), Vector2i(x, 0), Vector2i(x + inner, 0)], 3)
			_:
				if blink:
					_block(x - 2, 4, 5, 1, 3)
				else:
					# Five wide, so the pupil keeps a lit rim on both sides and
					# a sideways glance never opens the eye into a letter C.
					_block(x - 2, 2, 5, 4, 4)
					_dots([Vector2i(x - 2, 2), Vector2i(x + 2, 2), Vector2i(x - 2, 5), Vector2i(x + 2, 5)], 2)
					_block(x + _glance, 3, 1, 2, 0)
	# A salesman's waxed moustache. It jumps with the eyebrows.
	var whisker := 6 if mood == "shocked" else 7
	if mood != "hearts":
		_block(11, whisker, 4, 1, 2)
		_block(17, whisker, 4, 1, 2)
		_dots([Vector2i(10, whisker - 1 - _twitch), Vector2i(21, whisker - 1 - (1 - _twitch))], 2)
	match mood:
		"amused":
			_block(10, 8, 12, 1, 4)
			_block(11, 9, 10, 1, 4)
			_block(13, 10, 6, 1, 3)
		"worried":
			for column in range(11, 21):
				_dots([Vector2i(column, 9 + ((column >> 1) & 1))], 3)
		"shocked":
			_dots([Vector2i(15, 8), Vector2i(16, 8), Vector2i(14, 9), Vector2i(17, 9), Vector2i(14, 10), Vector2i(17, 10), Vector2i(15, 11), Vector2i(16, 11)], 4)
		"sly":
			_block(12, 9, 6, 1, 3)
			_dots([Vector2i(18, 9), Vector2i(19, 8), Vector2i(20, 8), Vector2i(21, 7)], 4)
		"hearts":
			_block(11, 8, 10, 1, 4)
			_block(12, 9, 8, 1, 4)
			_block(14, 10, 4, 1, 3)
			_dots([Vector2i(10, 7), Vector2i(21, 7)], 3)
		_:
			_block(12, 9, 8, 1, 3)
			_dots([Vector2i(11, 8), Vector2i(20, 8)], 3)


func _dots(points: Array, level: int) -> void:
	for point: Vector2i in points:
		if point.x >= 0 and point.x < COLUMNS and point.y >= 0 and point.y < ROWS:
			_face[point.y * COLUMNS + point.x] = level


func _block(x: int, y: int, wide: int, high: int, level: int) -> void:
	for row in range(y, y + high):
		for column in range(x, x + wide):
			_dots([Vector2i(column, row)], level)


# --------------------------------------------------------------- the vanes

func _cell(column: int, row: int) -> Vector3:
	return Vector3((column - 15.5) * SCREEN.x / COLUMNS, (5.5 - row) * SCREEN.y / ROWS, .152)


func _screen() -> void:
	var slat := BoxMesh.new()
	slat.size = Vector3(SCREEN.x / COLUMNS - .006, SCREEN.y / ROWS - .007, .005)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = .62
	paint.metallic = .05
	slat.material = paint
	_vanes.transform_format = MultiMesh.TRANSFORM_3D
	_vanes.use_colors = true
	_vanes.mesh = slat
	_vanes.instance_count = COUNT
	var field := MultiMeshInstance3D.new()
	field.multimesh = _vanes
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(field)
	_angle.resize(COUNT)
	_speed.resize(COUNT)
	_goal.resize(COUNT)
	_wait.resize(COUNT)
	_shown.resize(COUNT)
	_next.resize(COUNT)
	_turning.resize(COUNT)
	for i in COUNT:
		_place(i)


func _place(i: int) -> void:
	var at := _cell(i % COLUMNS, floori(float(i) / COLUMNS))
	_vanes.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, _angle[i]), at))
	_vanes.set_instance_color(i, BLACK.lerp(YELLOW, _shown[i] / 4.).srgb_to_linear())


# Every changed vane makes one half turn. A sweep runs across the columns.
func _show(levels: PackedByteArray, sweep: bool) -> void:
	for i in COUNT:
		var level := mini(levels[i], 4)
		if level == _next[i]:
			continue
		_next[i] = level
		_goal[i] += PI
		if _turning[i] == 0:
			_turning[i] = 1
			_moving += 1
			_wait[i] = (i % COLUMNS) * .011 + _random.randf() * .05 if sweep else _random.randf() * .04


func _spin(delta: float) -> void:
	if _moving == 0:
		return
	var step := minf(delta, .05)
	for i in COUNT:
		if _turning[i] == 0:
			continue
		if _wait[i] > 0.:
			_wait[i] -= step
			continue
		# An underdamped spindle: it overshoots, flutters once and seats.
		var before := _angle[i]
		_speed[i] += (-260. * (before - _goal[i]) - 13. * _speed[i]) * step
		_angle[i] = before + _speed[i] * step
		if _shown[i] != _next[i] and _angle[i] >= _goal[i] - PI * .5:
			_shown[i] = _next[i]
		if absf(_angle[i] - _goal[i]) < .004 and absf(_speed[i]) < .05:
			_angle[i] = 0.
			_goal[i] = 0.
			_speed[i] = 0.
			_shown[i] = _next[i]
			_turning[i] = 0
			_moving -= 1
		_place(i)


# ------------------------------------------------------- the acted features

func _pose(next_mood: String) -> void:
	var targets := {"brow_l": 0., "brow_r": 0., "lift_l": 0., "lift_r": 0., "hat_tilt": .06, "hat_lift": 0.,
		"tie": 0., "droop": 0., "flags": 0., "lean": 0., "receipt": 0.}
	match next_mood:
		"amused":
			targets.merge({"brow_l": -.16, "brow_r": -.16, "lift_l": .02, "lift_r": .02, "hat_tilt": .24, "lean": .03, "flags": .5}, true)
		"worried":
			targets.merge({"brow_l": .4, "brow_r": .4, "lift_l": .012, "lift_r": .012, "hat_tilt": -.05, "hat_lift": -.012, "droop": .55, "lean": -.03}, true)
		"shocked":
			targets.merge({"lift_l": .07, "lift_r": .07, "hat_lift": .05, "flags": 1.}, true)
		"sly":
			targets.merge({"brow_l": -.34, "brow_r": -.1, "lift_l": -.012, "lift_r": .05, "hat_tilt": .3, "tie": .4, "lean": .05, "receipt": 1.}, true)
		"hearts":
			targets.merge({"brow_l": -.1, "brow_r": -.1, "lift_l": .045, "lift_r": .045, "hat_tilt": -.2, "hat_lift": .02, "tie": TAU, "lean": -.04, "flags": 1.}, true)
	for key: String in targets:
		_parts[key][2] = targets[key]


func _act(step: float) -> void:
	# The springs integrate in steps of a sixtieth at most. A long frame, as
	# in a capture run, would otherwise throw the brows and hat off the head.
	var slices := maxi(1, ceili(step * 60.))
	var slice := step / slices
	for key: String in _parts:
		var part: Array = _parts[key]
		var stiff := 60. if key in ["hat_lift", "flags"] else 90.
		for _pass in slices:
			part[1] += (stiff * (part[2] - part[0]) - 9. * part[1]) * slice
			part[0] += part[1] * slice
	# The crank winds whenever vanes are turning and coasts to a stop.
	_parts.crank[2] = _parts.crank[0]
	if _moving > 0:
		_parts.crank[1] = maxf(_parts.crank[1], 5.)
	var bob := .008 * sin(_clock * 1.3)
	_body.rotation.z = _parts.lean[0] + bob
	_body.position.y = .004 * sin(_clock * 2.6)
	for i in _brows.size():
		var side := -1. if i == 0 else 1.
		var key := "l" if i == 0 else "r"
		_brows[i].position.y = .33 + _parts["lift_" + key][0]
		_brows[i].rotation.z = -side * _parts["brow_" + key][0]
	_hat.rotation.z = _parts.hat_tilt[0]
	_hat.position.y = .455 + maxf(_parts.hat_lift[0], -.02)
	_tie.rotation.z = _parts.tie[0] + (.18 * sin(_clock * 9.) if mood == "amused" else 0.)
	_tie.rotation.x = _parts.droop[0]
	_crank.rotation.x = _parts.crank[0]
	for i in _flags.size():
		var raised := clampf(_parts.flags[0] * 1.3 - i * .12, 0., 1.)
		_flags[i].position.y = .365 + .11 * raised
	_receipt.scale.y = maxf(.02, _parts.receipt[0])
	_receipt.position.y = -.335 - .09 * _receipt.scale.y


func _metal(color: Color, rough := .32) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.metallic = .85
	finish.roughness = rough
	return finish


func _flat(color: Color, rough := .7) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = rough
	return finish


func _box(parent: Node3D, at: Vector3, size: Vector3, finish: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(parent, mesh, at, finish)


func _drum(parent: Node3D, at: Vector3, radius: float, height: float, finish: Material, top := -1.) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0. else top
	mesh.height = height
	mesh.radial_segments = 24
	return _part(parent, mesh, at, finish)


func _bead(parent: Node3D, at: Vector3, radius: float, finish: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.
	mesh.radial_segments = 16
	mesh.rings = 8
	return _part(parent, mesh, at, finish)


func _part(parent: Node3D, mesh: Mesh, at: Vector3, finish: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = finish
	piece.position = at
	parent.add_child(piece)
	return piece


func _case() -> void:
	var brass := _metal(BRASS)
	var shadow := _metal(BRASS_DARK, .5)
	var enamel := _flat(ENAMEL, .3)
	# A National register's shoulders: a brass body with rolled ends, a
	# black recess for the indication, a marble sill and a stepped crown.
	_box(_body, Vector3(0, 0, -.01), Vector3(1.50, .70, .30), brass)
	for side: float in [-1., 1.]:
		_drum(_body, Vector3(side * .75, 0, -.01), .15, .70, brass)
		_drum(_body, Vector3(side * .75, .36, -.01), .165, .03, shadow)
		_drum(_body, Vector3(side * .75, -.36, -.01), .165, .03, shadow)
	_box(_body, Vector3(0, 0, .135), Vector3(1.43, .59, .02), enamel)
	# The bezel stands proud of the vanes so a spinning edge never clips it.
	for edge: float in [-1., 1.]:
		_box(_body, Vector3(0, edge * .292, .158), Vector3(1.47, .034, .03), brass)
		_box(_body, Vector3(edge * .712, 0, .158), Vector3(.034, .618, .03), brass)
		for column in 9:
			_bead(_body, Vector3((column - 4) * .17, edge * .292, .176), .008, shadow)
	_box(_body, Vector3(0, .375, -.01), Vector3(1.74, .05, .36), shadow)
	_box(_body, Vector3(0, .41, -.01), Vector3(1.60, .03, .32), brass)
	_box(_body, Vector3(0, -.385, 0), Vector3(1.84, .07, .40), _flat(MARBLE, .22))
	_box(_body, Vector3(0, -.44, -.01), Vector3(1.70, .05, .34), shadow)
	_drum(_body, Vector3(0, -.55, -.03), .11, .18, brass)
	_drum(_body, Vector3(0, -.47, -.03), .15, .03, shadow)


func _features() -> void:
	var brass := _metal(BRASS)
	var shadow := _metal(BRASS_DARK, .5)
	for side: float in [-1., 1.]:
		var brow := Node3D.new()
		brow.position = Vector3(side * .37, .33, .185)
		_body.add_child(brow)
		# Black enamel, short and thick, so they read as eyebrows on the
		# brass and not as loose rods.
		_box(brow, Vector3.ZERO, Vector3(.26, .06, .03), _flat(ENAMEL, .3))
		_bead(brow, Vector3(-.13, 0, 0), .03, _flat(ENAMEL, .3))
		_bead(brow, Vector3(.13, 0, 0), .03, _flat(ENAMEL, .3))
		_bead(brow, Vector3(0, 0, .016), .012, brass)
		_brows.append(brow)
	# Indication flags in the crown, blank, as a register throws its tabs.
	for i in 4:
		var flag := Node3D.new()
		flag.position = Vector3(.02 + i * .19, .365, -.09)
		_body.add_child(flag)
		_box(flag, Vector3.ZERO, Vector3(.13, .11, .008), _flat(YELLOW if i % 2 == 0 else PAPER, .45))
		_box(flag, Vector3(0, -.07, 0), Vector3(.012, .05, .008), shadow)
		_flags.append(flag)
	# A straw boater hung on one corner of the crown, clear of the flags.
	_hat.position = Vector3(-.42, .455, .0)
	_body.add_child(_hat)
	_drum(_hat, Vector3(0, .01, 0), .25, .018, _flat(STRAW, .8))
	_drum(_hat, Vector3(0, .07, 0), .16, .11, _flat(STRAW, .8))
	_drum(_hat, Vector3(0, .04, 0), .165, .045, _flat(RIBBON, .6))
	# A bow tie on the neck collar.
	_tie.position = Vector3(0, -.50, .14)
	_body.add_child(_tie)
	for side: float in [-1., 1.]:
		var wing := _drum(_tie, Vector3(side * .085, 0, 0), .075, .15, _flat(RIBBON, .55), .012)
		wing.rotation.z = side * PI * .5
		wing.scale.z = .45
	_bead(_tie, Vector3.ZERO, .03, _flat(RIBBON.darkened(.25), .5))
	# The side crank, on the visitor's right.
	_crank.position = Vector3(.915, -.05, -.01)
	_body.add_child(_crank)
	_drum(_crank, Vector3.ZERO, .05, .05, shadow).rotation.z = PI * .5
	_box(_crank, Vector3(.035, .09, 0), Vector3(.022, .2, .03), brass)
	var grip := _drum(_crank, Vector3(.085, .18, 0), .026, .1, _flat(ENAMEL, .35))
	grip.rotation.z = PI * .5
	# The receipt slot under the sill of the screen.
	_box(_body, Vector3(.42, -.33, .165), Vector3(.2, .016, .03), shadow)
	_receipt = _box(_body, Vector3(.42, -.335, .172), Vector3(.17, .18, .003), _flat(PAPER, .85))
