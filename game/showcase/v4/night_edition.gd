extends RefCounted
## The two reporters' souvenir. Only the story pair and the owner's four
## collection bits enter the press. No city dates, bylines or player records.
const ISSUES = [5, 6, 9, 10]
const TITLE = "THE ORISON NIGHT EDITION"
const STORIES = [
	[
		"NINE CLOCKS WALK OUT",
		"Pawn shop refuses to give them overtime.",
		"All hands out",
		"The first clock struck. The other eight followed it out of the pawn shop. "
		+ "A minute later the nine were back at the window. Nobody had brought the time."
	],
	[
		"PENNIES PICKET THE PENNY ARCADE",
		"“We want change,” says a copper on the line.",
		"A cent goes a long way",
		"The pennies went round the arcade in single file, keeping well clear of the slots. "
		+ "One fell on its side. By the time it stopped spinning it had drawn a crowd worth a dime."
	],
	[
		"BAND CALLED BACK FOR THIRD ENCORE",
		"Even the last note stayed for another round.",
		"An extra bar",
		"The band had got as far as the door when the applause caught up. "
		+ "The drummer took a bow. A spoon dropped into a glass on the second beat "
		+ "and the whole business began again."
	],
	[
		"TABLES TURN AT HARUKIYA",
		"Four legs and still two left feet, writes our critic.",
		"Room on the floor",
		"The little table nearest the band asked a chair for the next dance. "
		+ "They made two turns without losing a drop. On the third the waiter cut in "
		+ "and took the drinks."
	]
]
const PAIRS = ["Clocks + Encore", "Pennies + Encore", "Clocks + Tables", "Pennies + Tables"]
const BLACK = Color("261e19")
const RED = Color("902b21")
const BUFF = Color("dbc090")
const IVORY = Color("f2e3c1")
const RULE = 4

var number = 0
var owned = 0


func set_issue(index: int, archive: int) -> int:
	number = index
	owned = archive
	var count = 0
	for i in ISSUES.size():
		if owned & (1 << i):
			count += 1
	return count


func typeset(c):
	var y = 12. * c._unit
	var title_width = c.FAT.get_string_size(TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, 80).x
	var scale_by = minf(2.8 if c.page_index == 0 else 1.6, 76. * c._width / title_width / c._font_px)
	y = _border(c, y)
	y = c._text(TITLE, y, scale_by, c.FAT, BLACK, true)
	var folio = "No. %02d   •   VANTRY ARCADE   &   HARUKIYA   •   TWO REPORTERS" % (number + 1)
	y = c._text(folio, y, .82, c.FACE, RED, true)
	y = c._rule(y, 2., BLACK)
	var lead = number & 1
	var critic = 2 + (number >> 1)
	if c.page_index == 0:
		y = _story(c, lead, y, false)
		y = _border(c, y)
		y = _story(c, critic, y, true)
		return _border(c, y)
	var reports = []
	for i in [lead, critic]:
		reports.append({
			"kind": "The Arcade" if i < 2 else "The Bandstand",
			"headline": STORIES[i][2], "body": STORIES[i][3]
		})
	y = _border(c, c._columns(reports, y) + 6. * c._unit)
	y = c._heading("The bound set     •     %d of 4" % c.issue_count, y)
	for i in PAIRS.size():
		var state = "In hand" if i == number else ("Filed" if owned & (1 << i) else "Missing")
		y = c._text("No. %02d    ·    %s    ·    %s" % [i + 1, PAIRS[i], state],
			y, .96, c.FACE, RED if i == number else BLACK, true)
	return _border(c, y)


func _border(c, y):
	var h = maxf(10., c._font_px * .74)
	c._runs.append([RULE, Rect2(c._margin, y, c._width, h)])
	return y + h + c._unit * 3.


func _story(c, i, y, reverse):
	var h = minf(c._clip.size.y * .30, c._width * .24) * c.zoom
	var image_width = minf(c._width * .28, h * 1.26)
	var gap = c._unit * 14.
	var w = c._width - image_width - gap
	var x = 0. if reverse else image_width + gap
	var start = c._runs.size()
	var end = c._text(STORIES[i][0], y, 1.53, c.FAT, RED, true, x, w)
	end = c._text(STORIES[i][1], end, 1.05, c.SLANT, BLACK, true, x, w)
	var block = maxf(h, end - y)
	var offset = roundf((block - (end - y)) * .5)
	for line in range(start, c._runs.size()):
		c._runs[line][1] += Vector2.DOWN * offset
	var left = c._margin + (w + gap if reverse else 0.)
	c._runs.append([i, Rect2(left, y + (block - h) * .5, image_width, h)])
	return y + block + 5. * c._unit


# Local woodcut coordinates, 200 wide by 160 high. All the silhouettes are
# printed in the same two inks and move with the sheet when zoomed or dragged.
func imprint(canvas, block, rect, face):
	if block == RULE:
		_filigree(canvas, rect)
		return
	var size = minf(rect.size.x / 200., rect.size.y / 160.)
	canvas.draw_set_transform(rect.get_center(), 0., Vector2.ONE * size)
	canvas.draw_circle(Vector2.ZERO, 69., BUFF, true, -1., true)
	for i in 26:
		var a = Vector2.from_angle(TAU * i / 26.)
		canvas.draw_line(a * 37., a * 69., IVORY, 2.4, true)
	for i in 4:
		var half = 88. - i * 12.
		canvas.draw_line(Vector2(-half, 62 + i * 4), Vector2(half, 62 + i * 4), BLACK, 1., true)
	match block:
		0, 1: _march(canvas, block, face)
		2: _music(canvas)
		3: _dance(canvas)
	canvas.draw_set_transform(Vector2.ZERO)


func _filigree(c, rect):
	var p = rect.get_center()
	var r = rect.size.y * .45
	for sign_x in [-1, 1]:
		var d = Vector2.RIGHT * sign_x
		for j in [-1, 1]:
			var a = p + Vector2.DOWN * j * r * .29
			c.draw_line(a + d * r * 4., a + d * rect.size.x * .5, BLACK, 1. if j > 0 else 2.)
		for i in 3:
			var v = p + d * (1.55 + .83 * i) * r
			c.draw_circle(v, r * (.34 - .08 * i), RED)
	var vertices = PackedVector2Array()
	for dir in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]:
		vertices.append(p + dir * r)
	c.draw_colored_polygon(vertices, RED)
	c.draw_circle(p, r * .32, IVORY)


func _oval(c, at, radii, color):
	var points = PackedVector2Array()
	for i in 40:
		points.append(at + Vector2.from_angle(TAU * i / 40.) * radii)
	c.draw_colored_polygon(points, color)


func _stroke(c, points, weight = 6., color = BLACK):
	c.draw_polyline(PackedVector2Array(points), color, weight, true)


func _foot(c, at):
	_oval(c, at, Vector2(17, 8), BLACK)
	_oval(c, at + Vector2(7, -3), Vector2(5, 1.5), IVORY)


func _eyes(c, x, y):
	for u in [x - 8, x + 8]:
		_oval(c, Vector2(u, y), Vector2(5, 10), BLACK)
		c.draw_circle(Vector2(u + 1, y - 4), 1.8, IVORY)


func _march(c, block, face):
	var p = Vector2(-15, -5)
	_stroke(c, [Vector2(-35, 16), Vector2(-48, 41), Vector2(-69, 46)], 8.)
	_stroke(c, [Vector2(2, 19), Vector2(25, 35), Vector2(34, 57)], 8.)
	_foot(c, Vector2(-63, 47))
	_foot(c, Vector2(42, 57))
	for i in 3:
		var a = Vector2(-93 + i * 9, -22 + i * 11)
		c.draw_line(a, a + Vector2(28, 0), BLACK, 2.)
	if block == 0:
		c.draw_rect(Rect2(-19, -71, 8, 23), BLACK)
		c.draw_rect(Rect2(-27, -73, 24, 9), BLACK)
	else:
		c.draw_line(Vector2(64, 26), Vector2(64, -52), BLACK, 5.)
		c.draw_rect(Rect2(33, -72, 63, 47), BLACK)
		c.draw_rect(Rect2(36, -69, 57, 41), IVORY)
		c.draw_string(face, Vector2(36, -37), "1¢", HORIZONTAL_ALIGNMENT_CENTER, 57, 32, RED)
	c.draw_circle(p, 49., BLACK, true, -1., true)
	c.draw_circle(p, 44., RED, true, -1., true)
	c.draw_circle(p, 39., IVORY if block == 0 else BUFF, true, -1., true)
	for i in (12 if block == 0 else 28):
		var d = Vector2.from_angle(i * TAU / (12. if block == 0 else 28.))
		c.draw_line(p + d * 31., p + d * 37., BLACK, 2.5, true)
	if block == 0:
		_stroke(c, [p + Vector2(-24, -14), p, p + Vector2(18, -20)], 4.)
		c.draw_circle(p, 5., RED)
	else:
		_eyes(c, -8, -12)
	c.draw_arc(p + Vector2(1, 21), 11., 3.38, 5.97, 16, BLACK, 3., true)
	_stroke(c, [Vector2(27, 9), Vector2(46, 17), Vector2(62, 5)], 7.)
	c.draw_circle(Vector2(63, 3), 12., BLACK)
	c.draw_circle(Vector2(63, 3), 9., IVORY)
	for i in 2:
		c.draw_line(Vector2(54, i * 5), Vector2(64, i * 5), BLACK, 1.6)


func _music(c):
	for y in 5:
		var stave = []
		for n in 37:
			stave.append(Vector2(n * 5 - 90, 16. * sin(n * .17) + 7. * y))
		_stroke(c, stave, 1.7, RED)
	_stroke(c, [Vector2(-32, 33), Vector2(-32, -36), Vector2(46, -57), Vector2(46, 12)], 8.)
	c.draw_line(Vector2(-36, -26), Vector2(50, -48), BLACK, 7., true)
	for p in [Vector2(-47, 36), Vector2(31, 15)]:
		_oval(c, p, Vector2(21, 15), BLACK)
		_oval(c, p + Vector2(-6, -5), Vector2(7, 3), IVORY)
	for side in [-1., 1.]:
		var p = Vector2(69 * side, -34)
		for i in 3:
			var d = Vector2.from_angle((i - 1) * .64) * Vector2(side, 1.)
			c.draw_line(p + d * 5., p + d * 22., BLACK, 3., true)


func _dance(c):
	for leg in [
		[Vector2(-47, 1), Vector2(-39, 29), Vector2(-63, 38)],
		[Vector2(-14, 1), Vector2(-28, 38), Vector2(-3, 53)],
		[Vector2(21, 1), Vector2(41, 27), Vector2(38, 56)],
		[Vector2(47, 1), Vector2(68, 14), Vector2(73, 35)]
	]:
		_stroke(c, leg, 7.)
		_foot(c, leg[2] + Vector2(6, 0))
	for y in [-2, -12]:
		_oval(c, Vector2(0, y), Vector2(73, 24), BLACK)
		_oval(c, Vector2(0, y), Vector2(69, 20), IVORY if y == -12 else RED)
	_eyes(c, 2, -11)
	_oval(c, Vector2(0, -40), Vector2(29, 7), BLACK)
	c.draw_arc(Vector2(18, -58), 10., -2., 1.8, 18, BLACK, 5., true)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-21, -68), Vector2(20, -68), Vector2(11, -41), Vector2(-11, -41)
	]), RED)
	_oval(c, Vector2(0, -68), Vector2(21, 5), BLACK)
	for side in [-1., 1.]:
		for i in 3:
			var a = Vector2((53 + 7 * i) * side, -42 + 5 * i)
			c.draw_line(a, a + Vector2((6 + i * 4) * side, -19 + 4 * i), BLACK, 3., true)
