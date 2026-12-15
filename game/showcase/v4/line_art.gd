extends RefCounted
## The paired dream is projected onto the playbill. Leave the world and
## each participant's own telephone underneath it.
const Reel = preload("res://showcase/dream_reel.gd")
const INK = Color("171324")
const PAPER = Color("ffe7be")
const GOLD = Color("ffbd50")
const TEAL = Color("73e2c4")
const RED = Color("fc826b")


# Keep the telephone and resident visible. All transforms use the same
# lower safe area, including narrow windows and ultrawide aspect ratios.
func board(c, id, height):
	var k = minf(c.size.x / 780., maxf(.85, c.size.y / 900.))
	var origin = Vector2(c.size.x * .5, c.size.y - (height + 24.) * k)
	c.draw_set_transform(origin, 0., Vector2.ONE * k)
	c.plate(Rect2(-352, 0, 704, height))
	var brass = Color("ae7d48")
	for side in [-1, 1]:
		for step in 3:
			c.draw_line(
				Vector2(side * 144, 24 + step * 3),
				Vector2(side * (308 - step * 26), 24 + step * 3),
				brass,
				1.
			)
		var socket = Vector2(side * 320, 27)
		c.draw_circle(socket, 7., brass)
		c.draw_circle(socket, 5., INK)
		c.draw_circle(socket, 3., TEAL)
	var title = Reel.UNIT[id] + "   ·   " + Reel.PEOPLE[id].to_upper()
	c.draw_string(c.FONT, Vector2(-145, 33), title, HORIZONTAL_ALIGNMENT_CENTER, 290, 18, GOLD)
	return [origin, k]


func reply(c, reel):
	var ending = reel.stage == "end"
	var height = 80 if ending else 166
	board(c, reel.id, height)
	if ending:
		c.line(Vector2(0, 61), reel.response, PAPER, 19, 662)
		return
	c.line(Vector2(0, 63), Reel.PROMPT[reel.id], PAPER, 21, 662)
	for i in 2:
		var active = i == reel.choice
		var left = -326 + i * 332
		var pin = Vector2(left + 17, 96)
		var color = GOLD if active else Color("917158")
		c.draw_rect(Rect2(left, 76, 320, 40), Color("463344") if active else Color("241f30"))
		c.draw_rect(Rect2(left, 76, 320, 40), color, false, 1.)
		c.draw_circle(pin, 8., color)
		c.draw_circle(pin, 6., INK)
		if active:
			c.draw_circle(pin, 4., TEAL)
			c.draw_line(pin + Vector2(-3, 0), pin + Vector2(0, 3), INK, 1.)
		c.line(
			Vector2(left + 171, 102), Reel.OPTIONS[reel.id][i], GOLD if active else PAPER, 17, 286
		)
	var pad = preload("res://showcase/input_device.gd").is_pad()
	var hint = (
		"D-pad   Choose     A   Answer     B   Later"
		if pad
		else "← →   Choose     Space   Answer     Esc   Later"
	)
	if reel.reconsider:
		hint = "The line is still open. Try the other reply."
	c.line(Vector2(0, 144), hint, TEAL, 16, 666)


func paint(c, d, seat, waiting):
	var placement = board(c, d.id, 182)
	var origin = placement[0]
	var k = placement[1]
	c.line(Vector2(0, 59), Reel.VOICE[d.id], PAPER, 17, 666)
	c.draw_line(Vector2(-48, 72), Vector2(-48, 159), Color("765335"), 1.)
	var action = waiting if waiting else d.direction(seat)
	c.draw_multiline_string(
		ThemeDB.fallback_font,
		Vector2(-35, 99),
		action,
		HORIZONTAL_ALIGNMENT_CENTER,
		357,
		18,
		2,
		GOLD
	)
	c.line(Vector2(145, 153), "Step away to leave the call", PAPER, 15, 350)
	c.draw_set_transform(origin + Vector2(-188, 111) * k, 0., Vector2.ONE * k * .425)
	var t = maxf(0., d.age)
	var helper = d.holds[1 - d.lead]
	match d.id:
		0:
			var at = Vector2(-126, 5)
			c.draw_circle(at, 67, GOLD)
			c.draw_circle(at, 60, PAPER)
			for n in 12:
				var ray = Vector2.UP.rotated(n * TAU / 12.)
				c.draw_line(at + ray * 50., at + ray * 56., INK, 3.)
			c.draw_line(at, at + Vector2.UP.rotated(0. if helper else t * 2.) * 46., INK, 5., true)
			c.draw_circle(at, 7, TEAL if helper else RED)
			for j in 3:
				c.draw_line(Vector2(4, -25 + j * 36), Vector2(196, -25 + j * 36), PAPER, 2.)
				if t >= j * .84 and j >= d.count:
					c.line(Vector2(48 + j * 47, -27 + j * 36), "×", TEAL if helper else GOLD, 28)
		1:
			for j in 3:
				var x = -206 + j * 192
				for i in 4:
					c.draw_rect(Rect2(x + i * 2, 26 - i * 6, 60, 5), PAPER)
				if j < 2:
					var h = 16. if j < d.count or (j == d.count and d.progress > .1) else 69.
					c.draw_polyline(
						PackedVector2Array(
							[Vector2(x + 66, 12), Vector2(x + 129, h), Vector2(x + 192, 12)]
						),
						GOLD,
						5.,
						true
					)
			c.draw_circle(Vector2(-174 + d.count * 192, -15 - 22 * sin(t * 3.) ** 2), 14, TEAL)
		2:
			var wave = PackedVector2Array()
			for i in 201:
				wave.append(Vector2(-250 + i * 2.5, sin(i * .29 + t * 6.) * cos(i * .05) * 47))
			c.draw_polyline(wave, GOLD if d.gold() else RED, 3., true)
			c.draw_circle(Vector2(0, -63), 10, TEAL if helper and d.gold() else INK)
			scale_bar(c, d)
		3:
			for i in 2:
				var at = Vector2(i * 185 - 92, 0)
				c.draw_circle(at, 63, GOLD if i == d.count else PAPER)
				for j in 7:
					c.draw_arc(at, 24 + j * 5, 0, TAU, 64, INK, 3., true)
				c.draw_circle(at, 18, RED if i == 0 else TEAL)
				c.draw_circle(at + Vector2.UP.rotated(t * (i + 2)) * 12, 4, INK)
			scale_bar(c, d)
		4:
			var x = (d.dial - .5) * 400.
			c.draw_arc(
				Vector2(x, 0), 60, .26 * PI, .74 * PI, 24, TEAL if helper else PAPER, 7., true
			)
			var fall = Vector2(0, -76 + 128 * d.progress)
			c.draw_circle(fall, 12, GOLD if d.progress >= .57 else RED)
			scale_bar(c, d)
		5:
			for j in 2:
				var at = Vector2(-100 + j * 200, 0)
				c.draw_rect(Rect2(at - Vector2(70, 76), Vector2(140, 158)), PAPER)
				c.draw_rect(
					Rect2(at - Vector2(62, 68), Vector2(124, 124)),
					GOLD if d.count & (1 << j) else Color("574563")
				)
				c.draw_line(at + Vector2(0, -68), at + Vector2(0, 56), INK, 4.)
				c.draw_line(at + Vector2(-62, -18), at + Vector2(62, -18), INK, 4.)
				c.draw_circle(at + Vector2(-30, 2), 14, INK)
				c.draw_circle(at + Vector2(-30, 45), 26, INK)
				if j:
					c.draw_circle(at + Vector2(31, 4), 14, INK)
					c.draw_circle(at + Vector2(31, 44), 24, INK)
	if d.id in [0, 1, 4]:
		for j in 2 if d.id == 1 else 3:
			c.draw_circle(Vector2(286, -26 + j * 32), 9, TEAL if j < d.count else Color("544456"))
	c.draw_rect(Rect2(-268, 103, 536, 5), Color("46374c"))
	c.draw_rect(Rect2(-268, 103, 536 * d.progress, 5), TEAL)
	c.draw_set_transform(Vector2.ZERO, 0., Vector2.ONE)


func scale_bar(c, d):
	c.draw_rect(Rect2(-200, 72, 400, 7), PAPER)
	c.draw_rect(Rect2(-72, 72, 144, 7), GOLD)
	c.draw_circle(Vector2(-200 + 400 * d.dial, 75), 10, TEAL if d.gold() else RED)
