extends RefCounted
## The Gilded Moth's 720 by 510 glass. Preserve the solo memory grid so
## the physical pointer and the disc under the selector always agree.
const GRID := Rect2(36, 60, 648, 432)
const PITCH := Vector2(162, 108)
const FACE := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const INK := Color("151729")
const TEAL := Color("12343d")
const NIGHT := Color("20213a")
const RIM := Color("946034")
const BRASS := Color("c79550")
const GOLD := Color("f4c76e")
const STOCK := Color("f7e9bf")
const RUBY := Color("bd3934")
const JADE := Color("77e2ba")
const BLUE := Color("255778")
const GREEN := Color("057669")
const SEATS := [1, 2, 4, 5]
const HOT := [Color("f9c653"), Color("88e9d1"), Color("ff947d"), Color("afcbff")]
const HINGE := &"_moth_hinges"


static func cell(pos: Vector2) -> int:
	if not GRID.has_point(pos):
		return -1
	var p := (pos - GRID.position) / PITCH
	return floori(p.y) * 4 + floori(p.x)


static func _cut(c: Control, xy: Array, tint: Color, width := 0.) -> void:
	var points := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		points.append(Vector2(xy[i], xy[i + 1]))
	if width > 0.:
		c.draw_polyline(points, tint, width, true)
	else:
		c.draw_colored_polygon(points, tint)


static func _star(c: Control, at: Vector2, r: float, tint: Color, n := 4, waist := .28) -> void:
	# Tiny closing glints at screen coordinates can lose their area to rounding.
	if r < 1.:
		return
	var points := PackedVector2Array()
	for j in 2 * n:
		var length := r if j % 2 == 0 else r * waist
		points.append(at + Vector2.UP.rotated(j * PI / n) * length)
	c.draw_colored_polygon(points, tint)


static func _words(c: Control, at: Vector2, text: String, size: int, tint: Color, w: int) -> void:
	var origin := at - Vector2(w * .5, 0)
	c.draw_string(FACE, origin, text, HORIZONTAL_ALIGNMENT_CENTER, w, size, tint)


static func _rim(c: Control) -> void:
	c.draw_rect(Rect2(0, 0, 720, 510), INK)
	c.draw_rect(Rect2(7, 7, 706, 496), GOLD, false, 2.)
	c.draw_rect(Rect2(12, 12, 696, 486), RIM, false, 2.)
	for x in [22, 698]:
		for y in [23, 486]:
			c.draw_circle(Vector2(x, y), 4., BRASS)
			c.draw_line(Vector2(x - 2, y + 2), Vector2(x + 2, y - 2), INK, 2.)


# Twin cut-brass wings. The moth's body is a little running hourglass.
static func moth(c: Control, at: Vector2, span: Vector2, enamel: Color, time := -1.) -> void:
	var live := time >= 0.
	var flap := .935 + .065 * cos(time * 3.) if live else 1.
	for side in [-1, 1]:
		c.draw_set_transform(at, 0., span * Vector2(side * flap, 1.))
		_cut(c, [6,-4, 32,2, 40,9, 33,22, 24,24, 17,36, 12,26, 12,18, 6,12], enamel)
		_cut(c, [6,-10, 22,-22, 50,-31, 59,-31, 54,-12, 49,-12, 46,-4, 40,-4,
			36,3, 28,5, 6,0], enamel)
		_cut(c, [9,-5, 45,-23, 30,-6, 16,-4], TEAL)
		c.draw_circle(Vector2(37, -15), 9., INK)
		c.draw_circle(Vector2(37, -15), 5.5, JADE if live else enamel)
		c.draw_circle(Vector2(36, -14), 3., TEAL)
		_cut(c, [16,4, 31,10, 24,19, 18,15], TEAL)
		_cut(c, [2,-15, 6,-24, 14,-30, 19,-30], enamel, 2.1)
		c.draw_circle(Vector2(19, -30), 2.5, enamel)
		if live:
			_cut(c, [16,-15, 30,-22, 48,-27], STOCK, 1.6)
			_cut(c, [14,1, 32,4, 37,9, 31,19, 22,22, 17,30], RIM, 1.6)
			c.draw_circle(Vector2(35, -17), 1.7, STOCK)
			_star(c, Vector2(23, 11), 5., STOCK)
			_cut(c, [6,1, 16,3, 27,8], INK, 1.8)
	c.draw_set_transform(at, 0., span)
	c.draw_circle(Vector2(0, -16), 5., enamel)
	_cut(c, [-8,-11, 8,-11, 3,2, 8,15, -8,15, -3,2], INK)
	for y in [-11, 15]:
		c.draw_rect(Rect2(-9, y - 1.5, 18, 3), enamel)
	_cut(c, [-6,-8, 6,-8, 0,2], STOCK if live else enamel)
	_cut(c, [-6,12, 0,6, 6,12], STOCK if live else enamel)
	if live:
		c.draw_circle(Vector2(0, 2 + fposmod(time * 8., 4.)), 1., GOLD)
		_cut(c, [-5,-6, 5,-6, 0,1], RUBY)
		_cut(c, [-4,12, 0,8, 4,12], RUBY)
	c.draw_set_transform(Vector2.ZERO)


static func _back(c: Control, center: Vector2, scale: Vector2, selected: bool) -> void:
	var metal := GOLD if selected else BRASS
	c.draw_set_transform(center, 0., scale)
	c.draw_rect(Rect2(-77, -50, 154, 100), TEAL)
	c.draw_rect(Rect2(-76, -49, 152, 98), metal, false, 2.)
	for s in [-1, 1]:
		c.draw_rect(Rect2(-50, s * 42 - 1, 100, 2), RIM)
		for t in [-1, 1]:
			c.draw_line(Vector2(70 * s, 29 * t), Vector2(57 * s, 42 * t), metal, 2., true)
		c.draw_rect(Rect2(s * 73 - 4, -7, 8, 14), metal)
	moth(c, center, scale * .9, metal)


# The eight solo emblems as two-ink showcards. Every pair has its own
# contour, including at a distance or when the spot colours look alike.
static func _emblem(c: Control, code: int) -> void:
	match code:
		1:  # Laughing sun
			_star(c, Vector2.ZERO, 43., RUBY, 12, .56)
			c.draw_circle(Vector2.ZERO, 27., INK)
			c.draw_circle(Vector2.ZERO, 23., GOLD)
			for x in [-8, 8]:
				c.draw_rect(Rect2(x - 2, -10, 4, 9), INK)
			c.draw_arc(Vector2.ZERO, 14., .25, PI - .25, 14, INK, 3., true)
		2:  # Moon and sparks
			c.draw_circle(Vector2(-6, 0), 36., INK)
			c.draw_circle(Vector2(-5, -1), 32., BLUE)
			c.draw_circle(Vector2(9, -10), 30., STOCK)
			_star(c, Vector2(17, -4), 18., RUBY)
			_star(c, Vector2(39, -21), 8., INK)
			_star(c, Vector2(-30, 2), 6., STOCK)
		3:  # Five point theatre star
			_star(c, Vector2(0, 3), 44., INK, 5, .49)
			_star(c, Vector2(0, 3), 35., RUBY, 5, .49)
			_star(c, Vector2(0, 3), 19., STOCK, 5, .49)
			for s in [-1, 1]:
				_star(c, Vector2(39 * s, 15), 7., RUBY)
		4:  # Opening eye
			for j in 7:
				var v := Vector2.UP.rotated((j - 3) * .32)
				c.draw_line(v * 23., v * 36., INK, 4., true)
			_cut(c, [-48,3, -23,-16, 0,-22, 23,-16, 48,3, 23,22, 0,28, -23,22], INK)
			_cut(c, [-39,3, -18,-12, 0,-15, 18,-12, 39,3, 18,18, 0,21, -18,18], STOCK)
			c.draw_circle(Vector2(0, 3), 17., GREEN)
			c.draw_circle(Vector2(0, 3), 11., INK)
			c.draw_circle(Vector2(5, -3), 5., STOCK)
		5:  # Cut emerald
			_cut(c, [-47,-10, -25,-32, 25,-32, 47,-10, 0,39], INK)
			_cut(c, [-38,-12, -23,-27, 23,-27, 38,-12], JADE)
			_cut(c, [-19,-12, 0,-28, 19,-12], GREEN)
			_cut(c, [-37,-7, -20,-7, -5,27], GREEN)
			_cut(c, [37,-7, 20,-7, 5,27], BLUE)
			_cut(c, [-15,-7, 15,-7, 0,30], JADE)
			_star(c, Vector2(24, -20), 11., STOCK)
		6:  # Three curling waves
			for j in 3:
				var sea := PackedVector2Array()
				for x in range(-44, 45, 4):
					sea.append(Vector2(x, (j - 1) * 20 + 9. * sin(x * .097)))
				c.draw_polyline(sea, INK, 13., true)
				c.draw_polyline(sea, JADE if j == 1 else BLUE, 6., true)
		7:  # Stepped cross
			for j in 4:
				var v := Vector2.RIGHT.rotated(j * PI * .5)
				c.draw_line(Vector2.ZERO, v * 32., INK, 25.)
				c.draw_line(Vector2.ZERO, v * 35., GREEN, 16.)
				c.draw_line(v * 35., v * 40., INK, 26.)
			_star(c, Vector2.ZERO, 21., STOCK)
			c.draw_circle(Vector2.ZERO, 5., INK)
		8:  # Jewelled ring
			c.draw_circle(Vector2(0, 4), 34., INK)
			c.draw_circle(Vector2(0, 4), 29., GOLD)
			c.draw_circle(Vector2(0, 4), 21., INK)
			c.draw_circle(Vector2(0, 4), 16., STOCK)
			_cut(c, [-13,-30, 0,-43, 13,-30, 0,-17], INK)
			_cut(c, [-7,-30, 0,-37, 7,-30, 0,-23], RUBY)
			for s in [-1, 1]:
				_star(c, Vector2(42 * s, -18), 8., RUBY)


static func _front(c: Control, center: Vector2, scale: Vector2, code: int, pair: bool) -> void:
	c.draw_set_transform(center, 0., scale)
	c.draw_rect(Rect2(-77, -50, 154, 100), JADE if pair else GOLD)
	c.draw_rect(Rect2(-73, -46, 146, 92), INK)
	c.draw_rect(Rect2(-70, -43, 140, 86), STOCK)
	for s in [-1, 1]:
		c.draw_rect(Rect2(63 * s - 1, -24, 2, 48), BRASS)
		for t in [-1, 1]:
			_star(c, Vector2(61 * s, 33 * t), 6., INK)
	_emblem(c, code)
	c.draw_set_transform(Vector2.ZERO)


static func _selector(c: Control, at: Vector2, time: float) -> void:
	# Double chevrons survive bright prints, even over a cleared tile.
	var inset := 75. + 2. * sin(6. * time)
	for side in [-1, 1]:
		c.draw_set_transform(at, 0., Vector2(side, 1))
		_cut(c, [inset,-24, inset-25,0, inset,24], INK)
		_cut(c, [inset-2,-17, inset-20,0, inset-2,17], JADE)
	c.draw_set_transform(at)
	c.draw_rect(Rect2(-78, -51, 156, 102), INK, false, 6.)
	c.draw_rect(Rect2(-78, -51, 156, 102), JADE, false, 4.)
	c.draw_set_transform(Vector2.ZERO)


static func _lobby(c: Control, state: Dictionary, role: int, time: float) -> void:
	var at := Vector2(360, 217)
	for r in [156, 142, 124]:
		c.draw_circle(at, r, RIM, false, 2., true)
	c.draw_circle(at, 120., TEAL, true, -1., true)
	for i in 48:
		var v := Vector2.UP.rotated(i * TAU / 48.)
		c.draw_line(at + v * 129., at + v * (154. if i % 3 == 0 else 141.), BRASS, 2., true)
	for side in [-1, 1]:
		for i in 5:
			var origin := Vector2(360 + side * 237, 253 + i * 11)
			c.draw_line(origin - Vector2(59 - i * 10, 0),
				origin + Vector2(59 - i * 10, 0), BRASS, 4.)
		var y := 145. + sin(time * 2. + side) * 4.
		_front(c, Vector2(360 + side * 245, y), Vector2.ONE * .91, 2, false)
		_star(c, Vector2(360 + side * 247, 351), 19., GOLD)
		_star(c, Vector2(360 + side * 284, 322), 8., JADE)
	moth(c, at, Vector2.ONE * 3.18, GOLD, time)
	if state.is_empty():
		# A wordless invitation. The two crescent tiles meet beneath the dial.
		for side in [-1, 1]:
			c.draw_set_transform(Vector2(360, 426), 0., Vector2(side, 1))
			_cut(c, [46,0, 69,-17, 69,-5, 225,-5, 225,5, 69,5, 69,17], GOLD)
		c.draw_set_transform(Vector2.ZERO)
		_star(c, Vector2(360, 426), 33., JADE)
		return
	_words(c, Vector2(360, 52), "SAND-GLASS MEMORY", 36, STOCK, 560)
	var team: int = state.team
	var filled: int = state.get("filled", team if state.phase == 2 else 1)
	for i in team:
		var x := 360. + (i - (team - 1) * .5) * 94.
		var lit := i < filled
		var label := "YOU" if role == SEATS[i] else str(i + 1)
		c.draw_rect(Rect2(x - 39, 380, 78, 45), HOT[i] if lit else NIGHT)
		c.draw_rect(Rect2(x - 36, 383, 72, 39), INK if lit else BRASS, false, 2.)
		_words(c, Vector2(x, 411), label, 20, INK if lit else BRASS, 70)
	var line := "%d / %d PLAYERS" % [filled, team] if state.phase == 1 else "GET READY"
	_words(c, Vector2(311, 469), line, 25, JADE, 292)
	_words(c, Vector2(503, 469), "%ds" % state.seconds, 25, GOLD, 94)


static func _header(c: Control, state: Dictionary, role: int) -> void:
	var player: int = state.seat
	var label := "YOUR TURN" if role == SEATS[player] else "PLAYER %d" % (player + 1)
	var light: Color = HOT[player]
	if state.phase == 4:
		label = "YOU DID IT!" if role in SEATS else "8 PAIRS!"
		light = JADE
	elif state.phase >= 5:
		label = "GAME OVER"
		light = GOLD
	elif state.second >= 0:
		var success: bool = (state.mask & (1 << state.second)) != 0
		label = "A PAIR!" if success else "TRY AGAIN"
		light = JADE if success else STOCK
	for x in [207, 513]:
		_star(c, Vector2(x, 37), 8., light)
	_words(c, Vector2(111, 45), "%d/8 PAIRS" % state.matched, 22, GOLD, 142)
	_words(c, Vector2(360, 46), label, 25, light, 284)
	_words(c, Vector2(563, 45), "%d/40" % state.tries, 21, STOCK, 86)
	var timer: bool = state.phase == 3 and state.second < 0
	if timer:
		var tint: Color = HOT[2] if state.seconds < 4 else JADE
		c.draw_circle(Vector2(629, 37), 10., tint, false, 2., true)
		_cut(c, [629,30, 629,37, 634,39], tint, 2.)
		_words(c, Vector2(666, 45), "%ds" % state.seconds, 21, tint, 52)
	else:
		_star(c, Vector2(653, 37), 12., light)


# Animation is local to each viewport. Remember the shafts that turned and
# when, never a covered card's face. A late spectator sees the current pose.
static func _hinges(c: Control, open: int, gone: int, time: float) -> PackedFloat64Array:
	if not c.has_meta(HINGE):
		var start := PackedFloat64Array()
		start.resize(16)
		start.fill(time - 1.)
		c.set_meta(HINGE, {"up": open, "gone": gone, "since": start})
	var hinges: Dictionary = c.get_meta(HINGE)
	var moved: int = (open ^ hinges.up) | (gone ^ hinges.gone)
	if moved:
		for i in 16:
			if moved & (1 << i):
				hinges.since[i] = time
		hinges.up = open
		hinges.gone = gone
	return hinges.since


static func _play(c: Control, state: Dictionary, cursor: int, time: float) -> void:
	var open := 0
	if state.first >= 0:
		open = 1 << state.first
	if state.second >= 0:
		open |= 1 << state.second
	var gone: int = state.mask & ~open
	var stamps := _hinges(c, open, gone, time)
	var pick := cursor if state.phase == 3 and state.second < 0 else -1
	for i in 16:
		var bit := 1 << i
		var at := GRID.position + PITCH * Vector2((i % 4) + .5, floori(i * .25) + .5)
		var dt := maxf(0., time - stamps[i])
		if gone & bit:
			if i == pick:
				_selector(c, at, time)
			if dt < .43:
				var k := dt / .43
				for side in [-1, 1]:
					var pt := at + Vector2(side * (21. + 41. * k), -24. * k)
					_star(c, pt, 14. * (1. - k), GOLD)
			continue
		c.draw_rect(Rect2(at - PITCH * .5, PITCH), INK)
		var f := clampf(dt / .19, 0., 1.)
		var sx := maxf(.055, absf(cos(f * PI)))
		var scale := Vector2(sx, 1. + .035 * sin(f * PI))
		if f < 1.:
			c.draw_rect(Rect2(at + Vector2(-78, -2), Vector2(156, 4)), RIM)
		if open & bit and f >= .5:
			_front(c, at, scale, state.faces[i], bool(state.mask & bit))
		else:
			_back(c, at, scale, i == pick)
		if i == pick:
			_selector(c, at, time)


static func paint(c: Control, state: Dictionary, role: int, cursor: int, time: float,
		picture: Texture2D) -> void:
	_rim(c)
	if state.is_empty() or state.phase < 3:
		if c.has_meta(HINGE):
			c.remove_meta(HINGE)
		_lobby(c, state, role, time)
		return
	_header(c, state, role)
	c.draw_rect(GRID.grow(3), BRASS)
	c.draw_rect(GRID, NIGHT)
	if picture:
		var ratio := minf(GRID.size.x / picture.get_width(), GRID.size.y / picture.get_height())
		var extent := picture.get_size() * ratio
		c.draw_texture_rect(picture, Rect2(GRID.get_center() - extent * .5, extent), false)
	_play(c, state, cursor, time)
