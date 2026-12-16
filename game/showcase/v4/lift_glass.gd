extends RefCounted
## Leave the centre free for the brass cage, pulleys and counterweight.
## The model's paper skyline and moon occupy the lower right corner.
const GRID := Rect2(19, 71, 238, 408)
const SEATS := [1, 2, 4, 5]
const LABELS := ["B1", "1", "2", "3", "4", "5", "6", "R"]
const INK := Color("171429")
const DEEP := Color("102f37")
const TEAL := Color("20545a")
const CREAM := Color("fff0d0")
const GOLD := Color("ffd37b")
const BRASS := Color("b88649")
const ROSE := Color("fa9074")
const MINT := Color("82edc7")
const TEAM := [GOLD, MINT, ROSE, Color("c2c7ff")]


static func cell(pos: Vector2) -> int:
	return 7 - floori((pos.y - GRID.position.y) / 51.) if GRID.has_point(pos) else -1


static func _frame(c: Control) -> void:
	c.draw_rect(Rect2(0, 0, 720, 510), INK)
	c.draw_rect(Rect2(10, 10, 700, 490), GOLD, false, 2.)
	c.draw_rect(Rect2(16, 16, 688, 478), BRASS, false, 1.5)
	c.draw_rect(Rect2(263, 22, 103, 466), DEEP)
	for x in [260, 369]:
		c.draw_line(Vector2(x, 16), Vector2(x, 494), BRASS, 2.)
		for y in [24, 486]:
			c.draw_circle(Vector2(x, y), 5., GOLD)
			c.draw_circle(Vector2(x, y), 2., INK)


static func _dial(c: Control, level: float) -> void:
	# A needle on a fan of punched brass, with the basement at the left stop.
	var hub := Vector2(536, 192)
	c.draw_arc(hub, 128., PI, TAU, 56, BRASS, 4., true)
	c.draw_arc(hub, 121., PI, TAU, 56, GOLD, 1.5, true)
	for i in 8:
		var ray := Vector2.RIGHT.rotated(PI + PI * (i + .5) / 8.)
		var p := hub + ray * 102.
		var lit := absf(i - level) < .35
		var metal := GOLD if lit else TEAL
		c.draw_line(hub, hub + ray * 80., metal, 4., true)
		c.draw_circle(p, 18., metal, true, -1., true)
		c._line(LABELS[i], p.y + 7, 20, INK if lit else CREAM, p.x - 17, 34)
	var hand := Vector2.RIGHT.rotated(PI + PI * (level + .5) / 8.)
	c.draw_line(hub, hub + hand * 77., ROSE, 7., true)
	c.draw_circle(hub + hand * 77., 4., ROSE)
	c.draw_line(hub - Vector2(144, 0), hub + Vector2(144, 0), GOLD, 2.)
	c.draw_circle(hub, 13., GOLD, true, -1., true)
	c.draw_circle(hub, 7., INK, true, -1., true)


static func _guest(c: Control, time: float) -> void:
	# The little travelling case looks up at the dial and rings for a ride.
	var bob := 4. * sin(time * 4.)
	var ring: float = maxf(0., sin(time * 3.)) ** 4
	for side in [-1, 1]:
		var x: float = 123. + 34. * side
		c.draw_line(Vector2(x, 286), Vector2(x, 321), CREAM, 8.)
		c.draw_line(Vector2(x, 320), Vector2(x + side * 11, 320), GOLD, 13.)
	c.draw_set_transform(Vector2(123, 233 + bob))
	c.draw_arc(Vector2(0, -49), 25., PI, TAU, 22, CREAM, 9., true)
	c.draw_arc(Vector2(-60, 10), 26., PI * .52, PI * 1.58, 16, CREAM, 8., true)
	c.draw_rect(Rect2(-71, -52, 142, 113), INK)
	c.draw_rect(Rect2(-68, -49, 136, 107), ROSE)
	c.draw_rect(Rect2(-65, -46, 130, 101), DEEP)
	for side in [-1, 1]:
		var x: float = side * 47.
		c.draw_rect(Rect2(x - 6, -49, 12, 107), BRASS)
		c.draw_rect(Rect2(x - 9, 0, 18, 16), GOLD)
		c.draw_rect(Rect2(x - 3, 5, 6, 6), INK)
		c.draw_circle(Vector2(side * 15, -10), 15., CREAM, true, -1., true)
		c.draw_circle(Vector2(side * 15 + 6, -13), 8., INK, true, -1., true)
	c.draw_arc(Vector2(0, 4), 24., .25, PI - .25, 20, CREAM, 5., true)
	c.draw_circle(Vector2(-64, 37), 12., CREAM, true, -1., true)
	c.draw_set_transform(Vector2.ZERO)
	var end := Vector2(204. + 9. * ring, 196. + 10. * ring)
	c.draw_line(Vector2(191, 241 + bob), Vector2(216, 228), CREAM, 8., true)
	c.draw_line(Vector2(216, 228), end, CREAM, 8., true)
	c.draw_circle(Vector2(233, 200), 14., MINT if ring > .7 else BRASS)
	c.draw_circle(Vector2(233, 200), 10., INK, false, 2.)
	c.draw_line(end, end + Vector2(19, -6), CREAM, 8., true)
	c.draw_circle(end, 11., CREAM, true, -1., true)
	if ring > .7:
		c.draw_arc(Vector2(233, 200), 21., PI * 1.16, PI * 1.68, 10, MINT, 3., true)


# The preview needle and physical car should point to the same landing.
static func preview_level(time: float) -> float:
	return 3.5 + 3.5 * sin(time * .8)


static func _lobby(c, s: Dictionary, role: int, time: float) -> void:
	c._line("RUN", 76, 41, GOLD, 24, 226, true)
	c._line("THE CAR", 118, 36, CREAM, 24, 226, true)
	_guest(c, time)
	_dial(c, preview_level(time))
	c._line("VANTRY   •   LIFT", 45, 21, GOLD, 380, 310, true)
	c._line("Tap your lit floors.", 250, 28, MINT, 380, 310)
	c._line("IN     Pick up a rider.", 299, 24, CREAM, 380, 310)
	c._line("OUT     Let them off.", 333, 24, CREAM, 380, 310)
	c._line("6 rides win 3 tickets!", 393, 24, GOLD, 380, 310)
	if s.is_empty():
		c._line("2 TO 4 PLAYERS", 389, 23, GOLD, 26, 223, true)
		c._line("75 seconds", 437, 28, MINT, 26, 223)
		return
	for i in s.team:
		var x: float = 138. + (i - (s.team - 1) * .5) * 54.
		var here: bool = i < s.filled
		c.draw_rect(Rect2(x - 24, 357, 48, 41), TEAM[i] if here else TEAL)
		c._line("You" if role == SEATS[i] else str(i + 1), 384, 20, INK if here else CREAM, x - 23, 46)
	var words: String = "%d / %d" % [s.filled, s.team] if s.phase == 1 else "Get set!"
	c._line(words + "   •   %ds" % s.seconds, 451, 26, CREAM, 26, 223)


static func _request(s: Dictionary, level: int) -> Dictionary:
	for r in s.riders:
		if (r.to if r.aboard else r.from) == level:
			return r
	return {}


static func _landings(c, s: Dictionary, role: int, cursor: int, time: float) -> void:
	c._line("RUN THE CAR", 52, 25, GOLD, 24, 226, true)
	for i in 8:
		var y: float = 73. + 51. * (7 - i)
		var player: int = i % s.team
		var mine: bool = role == SEATS[player]
		var rider := _request(s, i)
		var stop: int = s.stops.find(i)
		var lit := not rider.is_empty() and stop < 0
		var pick := lit and mine and cursor == i
		var tag: String = "YOU" if mine else "P%d" % (player + 1)
		var ground: Color = TEAM[player] if pick else (TEAL if lit else DEEP)
		var tint := INK if pick else CREAM
		c.draw_rect(Rect2(44, y, 210, 45), ground)
		if lit and mine:
			c.draw_rect(Rect2(44, y, 210, 45), TEAM[player], false, 3.)
			c.draw_circle(Vector2(33, y + 23), 8. + sin(time * 6.), MINT, true, -1., true)
		c._line(LABELS[i], y + 31, 24, tint, 46, 37)
		c._line(tag, y + 29, 17, INK if pick else TEAM[player], 82, 44)
		# The three pegs travel in the reserved gap between x=125 and x=179.
		if stop >= 0:
			c._line("#%d" % (stop + 1), y + 31, 24, MINT, 183, 66)
		elif lit:
			c._line("OUT" if rider.aboard else "IN", y + 30, 22, tint, 182, 67, true)
			if not rider.aboard:
				var length := 115. * clampf(float(rider.patience) / 18., 0., 1.)
				var urgent := Color("871d2c") if pick else ROSE
				c.draw_rect(Rect2(129, y + 37, length, 4), urgent if rider.patience <= 5 else tint)
		if s.doors and roundi(s.at) == i:
			c.draw_rect(Rect2(255, y + 5, 9, 35), MINT)


static func _service(c, s: Dictionary, role: int, cursor: int) -> void:
	var banner := "WATCHING"
	var color := CREAM
	var ask := "Doors open" if s.doors else "On the way" if s.stops else "At rest"
	if role in SEATS:
		var player := SEATS.find(role)
		banner = "P%d" % (player + 1)
		color = TEAM[player]
		var rider := _request(s, cursor)
		ask = "Wait for a light."
		if not rider.is_empty() and cursor not in s.stops and cursor % s.team == player:
			ask = ("Drop off at " if rider.aboard else "Pick up at ") + LABELS[cursor]
	c._line(banner, 47, 25, color, 384, 170, true)
	c._line("%ds" % s.seconds, 47, 26, ROSE if s.seconds <= 10 else CREAM, 554, 130)
	_dial(c, s.at)
	c._line(ask, 248, 29, color, 380, 310)
	c._line("Stops", 301, 22, CREAM, 385, 89)
	for i in 3:
		var x: float = 483 + 69 * i
		var live: bool = i < s.stops.size()
		c.draw_rect(Rect2(x, 269, 57, 43), MINT if live else TEAL)
		if live:
			c._line(LABELS[s.stops[i]], 299, 24, INK, x, 57, true)
	var rides: String = "%d ride" % s.delivered + ("" if s.delivered == 1 else "s")
	c._line(rides + "    •    %d missed" % s.gave_up, 358, 23, CREAM, 380, 310)
	for i in 6:
		var p := Vector2(410 + i * 50, 389)
		var won: bool = i < s.delivered
		var tier := [0, 2, 5].find(i)
		if tier >= 0:
			# A numbered ticket at each payout, with a punch on either side.
			var box := Rect2(p - Vector2(19, 14), Vector2(38, 28))
			c.draw_rect(box, GOLD if won else TEAL)
			c.draw_rect(box, GOLD, false, 1.5)
			for side in [-1, 1]:
				c.draw_circle(p + Vector2(side * 19, 0), 4., INK)
			c._line(str(tier + 1), p.y + 7, 20, INK if won else GOLD, p.x - 14, 28)
		else:
			c.draw_circle(p, 10., GOLD if won else TEAL)


static func _closing(c, s: Dictionary, role: int, time: float) -> void:
	_guest(c, time)
	c._line("TIME’S UP!" if s.phase != 7 else "ALL STOP", 101, 33, GOLD, 24, 226, true)
	c._line("%d rides" % s.delivered, 399, 32, CREAM, 24, 226)
	c._line("%d missed" % s.gave_up, 444, 23, CREAM, 24, 226)
	_dial(c, s.at)
	var title := "Nice work!"
	var prize := "Help on the next ride."
	if s.phase == 7:
		title = "Shift over"
		prize = "A player left."
	elif not s.delivered:
		title = "Try again!"
		prize = "Pick up a rider."
	elif role not in SEATS:
		prize = "Join the next ride!"
	elif s.helped & (1 << SEATS.find(role)):
		var count := 1 + int(s.delivered >= 3) + int(s.delivered >= 6)
		prize = "You won 1 ticket!" if count == 1 else "You won %d tickets!" % count
	else:
		title = "No tickets"
	c._line(title, 266, 31, GOLD, 380, 310, true)
	c._line(prize, 340, 26, MINT, 380, 310)


static func paint(c, state: Dictionary, role: int, cursor: int, time: float) -> void:
	_frame(c)
	if state.is_empty() or state.phase < 3:
		_lobby(c, state, role, time)
	elif state.phase == 3:
		_landings(c, state, role, cursor, time)
		_service(c, state, role, cursor)
	else:
		_closing(c, state, role, time)
