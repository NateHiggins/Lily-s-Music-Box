extends RefCounted
## The paired dream is projected onto the playbill. Leave the world and
## each participant's own telephone underneath it.
const Reel = preload("res://showcase/dream_reel.gd")
const INK = Color("171324")
const PAPER = Color("ffe7be")
const GOLD = Color("ffbd50")
const TEAL = Color("73e2c4")
const RED = Color("fc826b")


func paint(c, d, seat, paused):
	var k = minf(c.size.x / 800., c.size.y / 620.)
	c.draw_set_transform(c.size * .5, 0., Vector2.ONE * k)
	c.plate(Rect2(-368, -190, 736, 398))
	c.heading(Vector2(0, -142), Reel.UNIT[d.id] + "   /   " + Reel.TITLES[d.id])
	c.line(Vector2(0, -106), Reel.VOICE[d.id], PAPER, 17, 680)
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
	c.line(Vector2(0, 145), "Partner paused" if paused else d.direction(seat), GOLD, 20, 700)
	c.line(Vector2(0, 178), "Step away to leave the call", PAPER, 15)
	c.draw_set_transform(Vector2.ZERO, 0., Vector2.ONE)


func scale_bar(c, d):
	c.draw_rect(Rect2(-200, 72, 400, 7), PAPER)
	c.draw_rect(Rect2(-72, 72, 144, 7), GOLD)
	c.draw_circle(Vector2(-200 + 400 * d.dial, 75), 10, TEAL if d.gold() else RED)
