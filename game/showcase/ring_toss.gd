extends "res://showcase/encore_cabinet.gd"
## Brass Orbit. One cabinet credit seats up to four people at the same glass.
## The lip plane of each peg is the referee. Never score the aiming preview.
const ARC_TIME := 1.45
const CLEARANCE := .034  # .046 m inside the hoop less a .012 m peg
const PINS := [
	Vector2(0., 0.), Vector2(-.228, 0.), Vector2(.228, 0.),
	Vector2(-.132, 1.), Vector2(.132, 1.),
	Vector2(-.263, 2.), Vector2(0., 2.), Vector2(.263, 2.)
]
const SEAT_INK := ["lamp", "mint", "rose", "silver"]
const LEGEND := "NEAR   10      •      MID   20      •      FAR   30"
const TIERS := [1.096, 1.206, 1.330]
const DROPS := [.160, .000, -.160]
const PEG_TOP := .068
const SPEED := .43

# Negative means local (including attract). The shared glass sets this
# before applying a snapshot so the local referee never advances that card.
var club_role := -1
var players := 1
var scores := [0, 0, 0, 0]
var seat := 0
var round_no := 1
var toss := 0
var charge := 0.
var airborne := false
var tie := false
var aim := 0.
var star := 0
var accuracy := [0, 0, 0, 0]
var ranks := []
var _runs := [0, 0, 0, 0]
var _field := []
var _throw_order := []
var _gems := []
var _lamps := []
var _plates := []
var _paint: Dictionary
var _hoop: MeshInstance3D
var _sight: MeshInstance3D
var _needle: MeshInstance3D
var _status: Label3D
var _guide: Label3D
var _tile_mesh: Mesh
var _pedals
var _button := ""
var _aim_left := false
var _aim_right := false
var _mouse := INF
var _wind := 0.
var _clock := 0.
var _idle := 0.
var _elapsed := 0.
var _duration := 0.
var _result := -1
var _hand := 0
var _mark := Vector3.ZERO
var _origin := Vector3.ZERO
var _bell := AudioStreamPlayer.new()
var _knock := AudioStreamPlayer.new()


func _piece(parent: Node, shape: Mesh, at: Vector3, tone: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.position = at
	part.material_override = _paint[tone]
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _block(x, y, z, w, h, depth, tone, angle = 0.) -> MeshInstance3D:
	var part := _piece(box, _tile_mesh, Vector3(x, y, z) * .001, tone)
	part.scale = Vector3(w, h, depth) * .1
	part.rotation.z = angle
	return part


func _letter(x, y, z, px, width, text, color = GOLD) -> Label3D:
	var sign := Label3D.new()
	sign.position = Vector3(x, y, z) * .001
	sign.text = text
	sign.font = Face
	sign.font_size = 72
	sign.modulate = color
	sign.outline_size = 5
	sign.outline_modulate = INK
	var length := Face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x
	sign.pixel_size = minf(px / 72., width / maxf(length, 1.)) * .001
	box.add_child(sign)
	return sign


func _hoop_mesh(inside, outside) -> TorusMesh:
	var shape := TorusMesh.new()
	shape.inner_radius = inside
	shape.outer_radius = outside
	shape.rings = 40
	shape.ring_segments = 10
	return shape


func stage(counter, cabinet, works) -> void:
	box = cabinet
	_pedals = counter.controls
	counter.add_child(self)
	hide()
	_paint = works.finishes
	_tile_mesh = works.library.Tile[0][0]
	_casework(works)
	_rack()
	_hoop = _piece(box, _hoop_mesh(.046, .058), Vector3.ZERO, "lamp")
	_sight = _piece(box, _hoop_mesh(.049, .052), Vector3.ZERO, "mint")
	add_child(_knock)
	add_child(_bell)
	_knock.stream = preload("res://assets/audio/freesound/processed/objects/book_tap.ogg")
	_bell.stream = AudioStreamWAV.load_from_file("res://showcase/midway/bell.wav")
	for player in [_knock, _bell]:
		player.bus = &"Gameplay"
		player.volume_db = -13.
	reset(false)


func _casework(works):
	# Banded pedestal and three receding treads. The coloured steps line up
	# front to back with the travel of the brass needle on the bottom rail.
	_block(0, 44, 0, 871, 88, 587, "ink")
	_block(0, 89, 0, 852, 15, 562, "gold")
	_block(0, 522, 0, 790, 853, 524, "oak")
	_block(0, 520, 262, 710, 800, 19, "blue")
	for i in 3:
		var orbit := _piece(box, _hoop_mesh(.126, .137), Vector3((i-1)*.16, .54, .279+i*.018),
			["lamp", "mint", "rose"][i])
		orbit.rotation.x = PI / 2.
	_letter(0, 811, 286, 52, 557, "THE ORBIT CLUB")
	_letter(0, 251, 286, 33, 472, "THREE ROUNDS", CREAM)
	_block(0, 956, 0, 865, 48, 578, "gold")
	_block(0, 1300, -258, 827, 673, 38, "blue")
	for i in 3:
		var level: float = TIERS[i] * 1000.
		var z: float = DROPS[i] * 1000.
		_block(0, level - 69, z, 812, 132, 160, "plum" if i % 2 else "jade")
		_block(0, level - 7, z, 812, 14, 161, "ink")
		_block(0, level - 7, z + 81, 812, 7, 9, SEAT_INK[i])
	for side in [-1., 1.]:
		_block(411 * side, 1290, 0, 35, 695, 540, "plum")
		_block(411 * side, 1290, 282, 41, 693, 38, "gold")
		_block(411 * side, 1300, 301, 26, 540, 12, "ink")
		for j in 9:
			var gem := _block(411 * side, 1109 + j * 56, 310, 15, 15, 8, "lamp", PI / 4.)
			_gems.append(gem)
		for j in 3:
			_block(side * (169 + 79 * j), 1726 - j * 28, 0, 93, 243 - 56 * j, 517, "blue")
			_block(side * (169 + 79 * j), 1846 - j * 56, 0, 101, 17, 538, "gold")
			_block(side * (169 + 79 * j), 1736 - j * 27, 267, 13, 164 - 52 * j, 12, "lamp")
	var dial_work = works._part("OrbitClock", "Cam", box, Vector3(0, 1778, 267))
	dial_work.scale = Vector3(3.45, 3.45, 1.6)
	_block(0, 1655, 0, 880, 99, 574, "oak")
	_block(0, 1579, 238, 859, 87, 97, "gold")
	_block(0, 1579, 287, 823, 69, 19, "blue")
	_letter(0, 1579, 300, 64, 690, "BRASS ORBIT", CREAM)
	_block(0, 1493, 226, 795, 81, 70, "ink")
	_status = _letter(0, 1508, 269, 29, 710, "ROUND 3   •   SEAT 4   •   RIGHT")
	for i in 4:
		_plates.append(_letter(-274 + 183 * i, 1471, 269, 23, 166, "4.   P4   360", CREAM))
	_block(0, 1020, 271, 600, 78, 44, "ink")
	_guide = _letter(0, 1041, 298, 20, 561, LEGEND, CREAM)
	for i in 3:
		_block((i-1)*154, 1010, 296, 54, 19, 4, SEAT_INK[i])
	_block(0, 1010, 300, 550, 4, 5, "gold")
	_needle = _block(-255, 1010, 308, 20, 20, 10, "ivory", PI / 4.)


func _rack():
	var stem := CylinderMesh.new()
	stem.bottom_radius = .012
	stem.top_radius = .009
	stem.height = PEG_TOP
	stem.radial_segments = 20
	var lamp := SphereMesh.new()
	lamp.radius = .012
	lamp.height = .024
	lamp.radial_segments = 18
	lamp.rings = 10
	var collar := _hoop_mesh(.017, .026)
	for i in PINS.size():
		var row := int(PINS[i].y)
		var peg := Node3D.new()
		peg.position = Vector3(PINS[i].x, TIERS[row], DROPS[row])
		box.add_child(peg)
		_field.append(peg)
		_piece(peg, stem, Vector3.UP * PEG_TOP * .5, "gold")
		_piece(peg, collar, Vector3.UP * .005, "gold")
		_lamps.append(_piece(peg, lamp, Vector3.UP * PEG_TOP, SEAT_INK[row]))
		var label := _letter(0, -24 if row == 0 else -29, 87, 23, 104, "30 ×2", CREAM)
		label.reparent(peg, false)
		label.name = "Prize"


func reset(active: bool) -> void:
	club_role = -1
	phase = READY if active else CARD
	players = 1
	_device_reset()
	_new_card()
	set_process(true)


func _device_reset():
	_button = ""
	_aim_left = false
	_aim_right = false
	_mouse = INF
	_wind = 0.
	charge = 0.
	_bell.stop()
	_knock.stop()


func _new_card():
	earned_tickets = -1
	seat = 0
	round_no = 1
	toss = 0
	_hand = 0
	_clock = 0.
	_idle = 0.
	_elapsed = 0.
	airborne = false
	notice = ""
	_result = -1
	aim = 0.
	tie = false
	_throw_order = range(players)
	scores.fill(0)
	accuracy.fill(0)
	_runs.fill(0)
	ranks.clear()
	_new_target()
	_board()
	_present()


func _new_target():
	# Fixed for both rings and for everyone in a round.
	star = [1, 4, 6][round_no - 1] if not tie else -1
	if phase == CARD:
		star = [0, 4, 5][int(_clock / 2.) % 3]
	_prizes()


func _prizes():
	for i in _field.size():
		var peg = _field[i]
		peg.position.x = PINS[i].x
		var sign: Label3D = peg.get_node("Prize")
		sign.text = str(_value(i)) + (" ×2" if star == i else "")
		sign.modulate = GOLD if star == i else CREAM


func _value(index):
	return (int(PINS[index].y) + 1) * 10


func _board():
	if phase == CARD:
		_status.text = "ORBIT CLUB   •   1–4 PLAYERS"
	elif phase == READY:
		_status.text = "%d PLAYER%s    •    3 ROUNDS    •    2 RINGS" % [
			players, "" if players == 1 else "S"]
	elif phase == BELL:
		_status.text = "P%d WINS   •   %d POINTS" % [ranks[0] + 1, scores[ranks[0]]]
		if players == 1:
			_status.text = "FINAL   •   %d POINTS" % scores[0]
	elif not notice.is_empty():
		_status.text = notice
	else:
		_status.text = "%s    •    P%d    •    %s" % [
			"TIEBREAK" if tie else "ROUND %d" % round_no, seat + 1,
			"LEFT" if _hand == 0 else "RIGHT"]
	_guide.text = LEGEND
	if tie and phase == PLAY:
		_guide.text = "CLOSEST TO A PEG WINS"
	for i in 4:
		var plate_sign: Label3D = _plates[i]
		var number = ranks[i] if phase == BELL and i < players else i
		plate_sign.modulate = JADE if seat == number else CREAM
		if phase == CARD:
			plate_sign.text = ["AIM", "HOLD", "TOSS", "RING!"][i]
		elif i >= players:
			plate_sign.text = ""
		elif phase == BELL:
			plate_sign.text = "%d.  P%d  %03d" % [i + 1, number + 1, scores[number]]
		else:
			plate_sign.text = "P%d   %03d" % [number + 1, scores[number]]


func hint() -> String:
	var back := Device.pick("    ·    Esc  Back", "    ·    B  Back")
	var hand := Device.pick("Hold Space / mouse. Let go to toss.", "Hold A. Let go to toss.")
	if phase == READY:
		var seats := Device.pick("↑ ↓   Players    ·    ← →   Aim", "↑ ↓   Players    ·    ← →   Aim")
		return seats + "   ·   " + hand + back
	if phase == BELL:
		return Device.pick("Space   Another round", "A   Another round") + back
	if airborne:
		return ("One ring each   ·   Closest wins" if tie else "Lit peg   ×2 points") + back
	return Device.pick("← →   Aim", "D-pad  Aim") + "    ·    " + hand + back


func handle(event: InputEvent, pos: Vector2) -> void:
	if phase == CARD or airborne or event.is_echo():
		return
	if event is InputEventMouseMotion:
		if Rect2(-72, -40, 865, 600).has_point(pos):
			_mouse = clampf((pos.x - 360.) * .001, -.3, .3)
		return
	var key := 0
	var pad := -1
	var click := -1
	if event is InputEventKey:
		key = event.physical_keycode if event.physical_keycode else event.keycode
	elif event is InputEventJoypadButton:
		pad = event.button_index
	elif event is InputEventMouseButton:
		if event.is_pressed() and not Rect2(-72, -40, 865, 600).has_point(pos):
			return
		click = event.button_index
	else:
		return
	_press(key, pad, click, event.device, event.is_pressed(), pos.x)


func _press(key: int, pad: int, click: int, device: int, down: bool, at: float):
	if phase == READY and down:
		var more := key in [KEY_UP, KEY_W] or pad == JOY_BUTTON_DPAD_UP
		more = more or click == MOUSE_BUTTON_WHEEL_UP
		var less := key in [KEY_DOWN, KEY_S] or pad == JOY_BUTTON_DPAD_DOWN
		less = less or click == MOUSE_BUTTON_WHEEL_DOWN
		if more or less:
			players = 1 + posmod(players - 1 + (1 if more else -1), 4)
			_throw_order = range(players)
			_pedals.steer(Vector2.UP if more else Vector2.DOWN)
			_board()
			return
	var west := key in [KEY_A, KEY_LEFT] or pad == JOY_BUTTON_DPAD_LEFT
	var east := key in [KEY_D, KEY_RIGHT] or pad == JOY_BUTTON_DPAD_RIGHT
	if west or east:
		_mouse = INF
		if west:
			_aim_left = down
		else:
			_aim_right = down
		if down:
			var direction := -1. if west else 1.
			aim = clampf(aim + direction * .014, -.3, .3)
			_pedals.steer(Vector2(direction, 0))
		return
	if key not in [KEY_SPACE, KEY_ENTER] and pad != JOY_BUTTON_A and click != MOUSE_BUTTON_LEFT:
		return
	var source := "%d/%d/%d/%d" % [key, pad, click, device]
	if down and _button.is_empty():
		if phase == BELL:
			phase = READY
			_device_reset()
			_new_card()
			return
		phase = PLAY
		if click == MOUSE_BUTTON_LEFT:
			_mouse = clampf((at - 360.) * .001, -.3, .3)
		_button = source
		_wind = 0.
		_pedals.tap(_hand)
		_board()
	elif not down and _button == source:
		_button = ""
		if club_role < 0:
			_launch()


func _notification(what: int):
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		# A release on another window is neither a throw nor a held lever.
		_button = ""
		_aim_left = false
		_aim_right = false


func _lane():
	return clampi(roundi((charge - .20) / .30), 0, 2)


func _where():
	var row = _lane()
	return Vector3(aim, TIERS[row] + PEG_TOP, clampf((.50 - charge) * .16 / .30, -.22, .22))


func _launch():
	_mark = _where()
	_origin = _hand_position()
	_duration = .5 + .28 * charge
	airborne = true
	_elapsed = 0.
	_result = -1
	_aim_left = false
	_aim_right = false
	if phase == PLAY:
		_throw_sound()


func _throw_sound():
	_knock.pitch_scale = 1.6
	_knock.play()


func _landing_sound():
	if _result >= 0:
		_bell.pitch_scale = 1. + .17 * _lane() + (.42 if _result == star else 0.)
		_bell.play()
	else:
		_knock.pitch_scale = .7
		_knock.play()


func _touch():
	var nearest := INF
	var best_pin := -1
	for i in _field.size():
		var tip = _field[i].position + Vector3.UP * PEG_TOP
		var distance = _mark.distance_to(tip)
		if distance < nearest:
			nearest = distance
			best_pin = i
	_result = best_pin if nearest <= CLEARANCE else -1
	if phase != PLAY:
		return
	accuracy[seat] = roundi(nearest * 10000.)
	if tie:
		_runs[seat] += 1
	var points = 0
	if _result >= 0:
		points = _value(_result) * (2 if _result == star else 1)
	_landing_sound()
	if tie:
		notice = "P%d    •    %.1f MM FROM CENTRE" % [seat + 1, accuracy[seat] * .1]
	else:
		scores[seat] += points
		notice = "P%d    •    " % (seat + 1)
		if not points:
			notice += "SO CLOSE!"
		else:
			notice += ("DOUBLE    " if _result == star else "") + "+%d" % points
	_board()


func _higher(a, b):
	if scores[a] == scores[b]:
		if _runs[a] != _runs[b]:
			return _runs[a] > _runs[b]
		return accuracy[a] < accuracy[b]
	return scores[a] > scores[b]


func _next():
	airborne = false
	_result = -1
	_elapsed = 0.
	notice = ""
	charge = 0.
	_wind = 0.
	_mouse = INF
	aim = 0.
	if not tie and toss == 0:
		toss = 1
		_hand = 1
	else:
		toss = 0
		_hand = 1 - _hand if tie else 0
		var player_index = _throw_order.find(seat)
		if player_index + 1 < _throw_order.size():
			seat = _throw_order[player_index + 1]
		elif round_no < 3:
			round_no += 1
			seat = 0
		else:
			_settle()
	_new_target()
	_board()


func _settle():
	if not tie:
		ranks = range(players)
		accuracy.fill(0)
	ranks.sort_custom(_higher)
	var top = ranks[0]
	var leaders = []
	for i in _throw_order:
		if scores[i] == scores[top] and accuracy[i] == accuracy[top]:
			leaders.append(i)
	if leaders.size() == 1:
		phase = BELL
		seat = top
		if club_role < 0:
			_finish_tickets("Brass Orbit", ticket_tier(scores[top], 10, 50, 100))
	else:
		tie = true
		_throw_order = leaders
		seat = leaders[0]


func _hand_position():
	return Vector3(-.262 if _hand == 0 else .262, 1.144 + .058 * charge, .262)


func _ring():
	if not airborne:
		_hoop.position = _hand_position()
		_hoop.rotation = Vector3(.34 + .1 * sin(_clock * 4.), 0., .12)
		return
	if _elapsed < _duration:
		var t = _elapsed / _duration
		var arc = 4. * t * (1. - t)
		_hoop.position = _origin.lerp(_mark, t) + Vector3.UP * arc * (.163 + .038 * charge)
		_hoop.rotation = Vector3(.34 * (1. - t), t * TAU, .32 * arc)
	else:
		var t = minf(1., (_elapsed - _duration) / .4)
		if _result >= 0:
			var stop = _field[_result].position + Vector3.UP * .008
			_hoop.position = _mark.lerp(stop, smoothstep(0., .68, t))
			_hoop.rotation = Vector3(sin(t * 31.) * .14 * (1. - t), 0., 0.)
		else:
			var bounce = .055 * absf(sin(PI * 2. * t)) * (1. - t)
			_hoop.position = _mark + Vector3(0., -.06 * t + bounce, .04 * t)
			_hoop.rotation = Vector3(.42 * sin(t * PI), 0., 0.)


func _present(can_aim := true):
	_ring()
	_hoop.visible = phase != BELL
	_hoop.material_override = _paint[SEAT_INK[seat]]
	_needle.position.x = (charge - .5) * .514
	_sight.visible = can_aim and phase in [READY, PLAY] and not airborne
	_sight.position = _where() + Vector3.UP * .011
	_sight.rotation.x = .32
	var aligned = false
	for i in _lamps.size():
		var hit = i == _result and airborne
		var peg = _field[i]
		var tip = peg.position + Vector3.UP * PEG_TOP
		var close = _sight.visible and _where().distance_to(tip) <= CLEARANCE
		aligned = aligned or close
		var finish = "mint" if hit or close else "lamp" if star == i else "silver"
		_lamps[i].material_override = _paint[finish]
		var caption: Label3D = peg.get_node("Prize")
		caption.modulate = JADE if hit or close else GOLD if i == star else CREAM
	_sight.material_override = _paint["mint" if aligned else "rose"]
	for i in _gems.size():
		var chase = (i + int(_clock * 7.)) % 4 == 0
		var glow = "mint" if _result >= 0 else SEAT_INK[seat] if chase else "gold"
		_gems[i].material_override = _paint[glow]


func _track_aim(dt):
	if not _button.is_empty():
		_wind += dt
		charge = pingpong(_wind / ARC_TIME, 1.)
		_pedals.tap(_hand)
	if is_finite(_mouse):
		# The camera faces the pegboard head-on. Correct lateral parallax
		# as the aiming hoop retreats from the nearest to the farthest row.
		var camera_z = box.to_local(_pedals.counter.player.camera.global_position).z
		var z = _where().z
		aim = clampf(_mouse * (camera_z - z) / maxf(.1, camera_z - .295), -.3, .3)
	else:
		var dx = int(_aim_right) - int(_aim_left)
		aim = clampf(aim + dx * SPEED * dt, -.30, .30)


func _drift():
	# The brass orbit drifts in later rounds. Every contender gets a
	# stationary field in the sudden-death precision contest.
	if round_no > 1 and not tie:
		for i in range(3, _field.size()):
			var pin = PINS[i]
			var sway = .018 if round_no == 2 else .036
			_field[i].position.x = pin.x + sway * sin(_clock * 2.2 + pin.y)


func _process(delta: float) -> void:
	if club_role >= 0:
		return
	if phase == CARD:
		_idle += delta
		if _idle < 1. / 12.:
			return
		delta = _idle
		_idle = 0.
	_clock += delta
	_drift()
	if airborne:
		var previous = _elapsed
		_elapsed += delta
		if previous < _duration and _elapsed >= _duration:
			_touch()
		if _elapsed >= _duration + .84:
			if phase == CARD:
				airborne = false
				_result = -1
			else:
				_next()
	elif phase == CARD:
		var row = int(_clock / 2.) % 3
		var pin = [0, 4, 5][row]
		var cycle = fmod(_clock, 2.)
		_hand = int(_clock / 2.) % 2
		seat = int(_clock / 2.) % 4
		if star != pin:
			_new_target()
		aim = PINS[pin].x
		charge = .2 + .3 * row
		if cycle > .28 and cycle < .7:
			_launch()
	elif phase in [READY, PLAY]:
		_track_aim(delta)
	_present()
