extends RefCounted
## The glass is registered to the existing 5 × 5 brass rack. Leave the
## top right clear for the physical stamp, and the upper left of every
## slot clear for the pin that follows the clerk's selection.
const GRID := Rect2(20, 165, 680, 270)
const PITCH := Vector2(136, 54)
const SEATS := [1, 2, 4, 5]
const INK := Color("17172b")
const PLUM := Color("382d42")
const PINE := Color("19363a")
const JADE := Color("80e8be")
const WRONG := Color("ff977d")
const RED := Color("b33e39")
const BLUE := Color("265a7b")
const CREAM := Color("fff0cc")
const BRASS := Color("bf8d55")
const GOLD := Color("ffd57e")
const DOTS := [GOLD, JADE, WRONG, Color("bed2ff")]


static func cell(pos: Vector2) -> int:
	if not GRID.has_point(pos):
		return -1
	var p := (pos - GRID.position) / PITCH
	return floori(p.y) * 5 + floori(p.x)


static func _frame(c: Control) -> void:
	c.draw_rect(Rect2(0, 0, 720, 510), INK)
	c.draw_rect(Rect2(7, 7, 706, 496), GOLD, false, 2.)
	c.draw_rect(Rect2(13, 13, 694, 484), BRASS, false, 2.)
	for x in [24, 696]:
		for y in [24, 486]:
			c.draw_circle(Vector2(x, y), 3.5, BRASS)
			c.draw_line(Vector2(x - 2, y - 2), Vector2(x + 2, y + 2), INK, 1.6)


static func _airmail(c: Control, center: Vector2, width: float, time: float) -> void:
	# A sealed letter, a beating pair of wings, and three fine cancellation lines.
	c.draw_set_transform(center + Vector2.DOWN * sin(3. * time) * 4., 0., Vector2.ONE * width)
	for side in [-1, 1]:
		for i in 4:
			var stem := Vector2(side * 80., -25. + 14. * i)
			var lift := -16. - (3 - i) * (8. + 6. * sin(time * 6.))
			var tip := stem + Vector2(side * (126. - i * 17.), lift)
			c.draw_line(stem, tip, GOLD, 9., true)
			c.draw_circle(tip, 4.5, GOLD)
	c.draw_rect(Rect2(-92, -55, 184, 110), BRASS)
	c.draw_rect(Rect2(-87, -50, 174, 100), CREAM)
	for side in [-1, 1]:
		c.draw_line(Vector2(side * 87, 50), Vector2.ZERO, BRASS, 3., true)
		c.draw_line(Vector2(side * 87, -50), Vector2(0, 9), INK, 4., true)
	for i in 12:
		var at := Vector2(-80 + 14 * i, 46)
		c.draw_line(at, at + Vector2(4, -7), RED if i % 2 else BLUE, 6., true)
	c.draw_circle(Vector2(0, 7), 19., RED, true, -1., true)
	c.draw_circle(Vector2(0, 7), 14., CREAM, false, 2., true)
	for i in 3:
		var at := Vector2(-8, 2 + i * 5)
		c.draw_line(at, at + Vector2.RIGHT * 16., CREAM, 2.)
	c.draw_set_transform(Vector2.ZERO)


static func _lobby(c, state: Dictionary, role: int, time: float) -> void:
	c._line("POSTMASTER’S TRIAL", 74, 35, GOLD, 24, 466, true)
	c._line("Take turns. Sort 8 letters.", 116, 25, CREAM, 24, 466)
	_airmail(c, Vector2(353, 227), 1.14, time)
	c._line("Find the name. No match? Pick DEAD.", 349, 26, CREAM)
	if state.is_empty():
		c._line("Help a friend. Point to a box.", 399, 22, JADE)
		c._line("4 RIGHT WINS A TICKET", 459, 28, GOLD, 30, 660, true)
		return
	var seats: int = state.team
	for i in seats:
		var x := 360. + (i - (seats - 1) * .5) * 97.
		var here: bool = i < state.filled
		c.draw_rect(Rect2(x - 42, 370, 84, 43), DOTS[i] if here else PLUM)
		c.draw_rect(Rect2(x - 39, 373, 78, 37), INK if here else BRASS, false, 2.)
		var label := "YOU" if role == SEATS[i] else str(i + 1)
		c._line(label, 400, 21, INK if here else BRASS, x - 39, 78, true)
	var wait: String = "%d / %d PLAYERS" % [state.filled, seats] if state.phase == 1 else "GET READY"
	c._line(wait + "   •   %ds" % state.seconds, 466, 26, CREAM)


static func _envelope(c, state: Dictionary, role: int) -> void:
	var who: String = "P%d SENDS" % (state.seat + 1)
	if role == SEATS[state.seat]:
		who = "YOU SEND"
	if state.mark:
		who = "SENT"
	c._line("MAIL %d / 8" % mini(8, state.sent + int(not state.mark)), 40, 19, CREAM, 25, 144)
	c._line(who, 40, 20, DOTS[state.seat], 172, 187, true)
	c._line("%ds" % state.seconds if not state.mark else "—", 40, 21, GOLD, 361, 103)
	c.draw_rect(Rect2(28, 56, 440, 97), BRASS)
	c.draw_rect(Rect2(24, 52, 440, 97), CREAM)
	for i in 17:
		for y in [54, 142]:
			var center := Vector2(36 + 26 * i, y)
			c.draw_line(center, center + Vector2(6, 5), RED if i % 2 else BLUE, 7., true)
	var face: Array = c.game.face_of(c.game.letters[state.letter])
	var text := str(face[0])
	if not text.ends_with(" " + str(face[1])):
		text += "    " + str(face[1])
	c._line(text, 82, 22, INK, 30, 428)
	var clues := face.slice(2)
	for j in clues.size():
		c._line(str(clues[j]), 116 + (j - (clues.size() - 1) * .5) * 17, 16, INK, 30, 428)


static func _rack(c, state: Dictionary, role: int, cursor: int) -> void:
	for i in c.bins.size():
		var x: float = GRID.position.x + (i % 5) * PITCH.x
		var y: float = GRID.position.y + floori(i / 5.) * PITCH.y
		var unit: String = c.bins[i]
		var names: Array = c.game.names_at(unit)
		var empty := "No match" if unit == c.game.DEAD else "Empty"
		var nameplate: String = c.DIRECTORY.get(unit, " / ".join(names) if names else empty)
		var paper := PINE if (i + floori(i / 5.)) % 2 == 0 else PLUM
		var ink := CREAM
		var metal := GOLD
		if i == state.cursor or i == state.answer:
			paper = DOTS[state.seat]
			if state.mark:
				paper = JADE if i == state.answer else WRONG
			ink = INK
			metal = INK
		var rect := Rect2(x + 3, y + 3, 131, 49)
		c.draw_rect(rect, paper)
		var hints: Array = []
		for p in state.team:
			if state.hints[p] == i:
				hints.append(p)
		var span := 136. - hints.size() * 20.
		c._line(unit.to_upper(), y + 23, 19, metal, x + 16, span - 21., true)
		c._line(nameplate, y + 45, 18, ink, x + 4, 128)
		# Numbers are visible independently of colour, even if three
		# helpers pick the same box as the active sorter.
		for j in hints.size():
			var n: int = hints[j]
			var at := Vector2(x + span + j * 20. + 5., y + 15.)
			c.draw_circle(at, 10.5, INK, true, -1., true)
			c.draw_circle(at, 9., DOTS[n], true, -1., true)
			c._line(str(n + 1), at.y + 5., 15, INK, at.x - 9., 18)
		# A helper's own pointer never replaces the clerk's brass pin.
		if role in SEATS and SEATS[state.seat] != role and not state.mark and cursor == i:
			c.draw_rect(rect.grow(-1.5), DOTS[SEATS.find(role)], false, 3.)


static func _receipt(c, state: Dictionary, role: int) -> void:
	c._line("%d right" % state.right, 474, 22, GOLD, 27, 106)
	for i in 8:
		var left := 142. + i * 19.
		var lit: bool = i < state.right
		var tint := JADE if lit else BRASS
		c.draw_rect(Rect2(left, 455, 14, 19), tint, lit, -1. if lit else 1.5)
		if lit:
			c.draw_line(Vector2(left + 3, 465), Vector2(left + 6, 469), INK, 2., true)
			c.draw_line(Vector2(left + 6, 469), Vector2(left + 12, 460), INK, 2., true)
	var clue := "No match? Pick DEAD."
	var tone := CREAM
	if state.mark == 1:
		clue = "Right!"
		tone = JADE
	elif state.mark == 2:
		clue = "Right box   " + str(c.bins[state.answer]).to_upper()
		tone = WRONG
	elif role in SEATS and SEATS[state.seat] != role:
		clue = "You are %d   •   Point to help!" % (SEATS.find(role) + 1)
		tone = DOTS[SEATS.find(role)]
	c._line(clue, 474, 22, tone, 303, 388)


static func _closing(c, state: Dictionary, time: float) -> void:
	var title: String = "TRAY COMPLETE" if state.phase != 7 else "SHIFT OVER"
	if state.right == 8:
		title = "PERFECT MAIL!"
	c._line(title, 83, 35, GOLD, 24, 467, true)
	_airmail(c, Vector2(360, 231), 1.22, time)
	c._line("%d / 8 right" % state.right, 366, 34, CREAM)
	var tally := "Try again. Get 4 right to win."
	if state.phase == 4:
		var count := 1 + int(state.right >= 6) + int(state.right >= 8)
		tally = "1 ticket each!" if count == 1 else "%d tickets each!" % count
	elif state.phase == 7:
		tally = "Team left or time ran out."
	c._line(tally, 438, 28, JADE)


static func paint(c, state: Dictionary, role: int, cursor: int, time: float) -> void:
	_frame(c)
	if state.is_empty() or state.phase < 3:
		_lobby(c, state, role, time)
	elif state.phase == 3:
		_envelope(c, state, role)
		_rack(c, state, role, cursor)
		_receipt(c, state, role)
	else:
		_closing(c, state, time)
