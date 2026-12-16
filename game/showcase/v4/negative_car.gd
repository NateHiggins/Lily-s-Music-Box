extends RefCounted
## Car 215. The light in the windows runs on a second, slower belt.
## All coordinates are local to the illustration so a portrait can reuse
## the same bird without changing the caller's canvas transform.

const K = Color("101522")
const N = Color("213344")
const T = Color("377e7c")
const G = Color("ecae65")
const W = Color("f5e9cd")
const R = Color("cb594e")
const DARK = Color("162638")
const WOOD = Color("632e30")
const OX = Color("943e38")
const JADE = Color("265458")
const CEL = Color("82b3a0")
const KRAFT = Color("ae7246")
const CREAM = Color("f6d899")
const GLASS = Color("9cdbb0")


class Pen:
	var c
	var x: float
	var y: float
	var s: float

	func _init(canvas, left = 0., top = 0., scale_factor = 1.):
		c = canvas
		x = left
		y = top
		s = scale_factor

	func o(a, b, rx, ry, colour):
		c.oval(x + s * a, y + s * b, s * rx, s * ry, colour)

	func rect(a, b, w, h, colour):
		c.box(x + s * a, y + s * b, s * w, s * h, colour)

	func l(a, b, d, e, colour, width = 2.):
		c.line(x + s * a, y + s * b, x + s * d, y + s * e, colour, width * s)

	func p(points, colour):
		var verts = []
		for i in range(0, points.size(), 2):
			verts.append(Vector2(x + s * points[i], y + s * points[i + 1]))
		c.poly(verts, colour)

	func q(a, b, h, j, d, e, colour, width = 2.):
		var curve = PackedVector2Array()
		for i in 13:
			var u = i / 12.
			var v = 1. - u
			curve.append(
				Vector2(
					x + s * (v * v * a + 2. * u * v * h + u * u * d),
					y + s * (v * v * b + 2. * u * v * j + u * u * e)
				)
			)
		c.draw_polyline(curve, colour, s * width, true)

	func stud(a, b, size = 4.):
		o(a, b, size + 1., size + 1., K)
		o(a, b, size, size, G)
		o(a - size * .25, b - size * .4, size * .45, size * .26, W)


func between_marks(t, start, finish):
	return smoothstep(float(start), float(finish), t)


func paint(c, t: float, acted: float, motion: float):
	var phase = TAU * t
	var sway = sin(phase * .26) * motion
	var released = between_marks(acted, 0., .55)
	var settle = (between_marks(acted, 0., .52) - between_marks(acted, .54, 1.82)) * motion
	var drop = between_marks(t, 26.8, 27.6) - between_marks(t, 27.8, 29.6)
	var dip = motion * (drop * 19. + 1.3 * cos(phase * 2.))
	var dx = 7. * sway - 24. * settle
	var room = Pen.new(c, dx, dip)
	room.rect(-60, -44, 1400, 808, K)
	_car(room, t * motion, sway, between_marks(t, 24., 28.))
	_poster(c, dx, dip, sway)
	_passenger(c, dx + sway * 5., dip, t * motion, drop * motion)
	_elephant(c, dx, dip, t * motion, sway, between_marks(t, 3., 6.5), drop * motion)
	_pencil(c, dx, dip, t * motion, sway, drop * motion)
	var hero = 650. + dx - 11. * settle + 2. * sway
	room.o(650, 521, 117, 13, K)
	bird(c, hero, 517. + dip, 1.09 + .06 * settle + .035 * motion * drop, t * motion)
	_strap(c, dx, dip, sway, released, acted, motion)
	_camera(c, t, hero, dip, motion)


func _car(d, t, sway, reveal):
	# Three panes, fluted mahogany, globe lights, a rack of sprung straps.
	d.rect(-60, 0, 1400, 478, WOOD)
	for x in range(-100, 1400, 51):
		d.rect(x, 0, 3, 458, K)
		d.rect(x + 4, 0, 1, 444, KRAFT)
	for x in [-5, 424, 853]:
		d.rect(x, 128, 430, 248, K)
		d.rect(x + 6, 135, 418, 234, KRAFT)
		d.rect(x + 9, 139, 412, 226, WOOD)
		d.rect(x + 17, 146, 396, 214, K)
		_window(d, x + 23, t, reveal if x > 800 else 0.)
		for y in [214, 219, 344]:
			d.rect(x + 19, y, 392, 5, K if y != 219 else KRAFT)
		for a in [x + 21, x + 405]:
			d.stud(a, 354, 3)
	for x in [16, 418, 847, 1262]:
		d.rect(x - 14, 106, 28, 334, K)
		d.rect(x - 9, 106, 18, 326, WOOD)
		d.rect(x - 6, 110, 3, 316, G)
		d.stud(x, 174)
	d.rect(-60, 0, 1400, 48, DARK)
	for y in [28, 39, 128, 137]:
		d.rect(-60, y, 1400, 6, K)
		d.rect(-60, y, 1400, 2, G)
	d.rect(-60, 49, 1400, 72, N)
	for x in [102, 1177]:
		d.o(x, 42, 66, 41, K)
		d.o(x, 47, 56, 31, G)
		d.o(x, 49, 49, 24, W)
		d.rect(x - 48, 20, 96, 17, K)
		for y in [27, 34]:
			d.rect(x - 43, y, 86, 2, G)
	for x in [232, 1060]:
		d.o(x, 89, 58, 29, K)
		d.o(x, 89, 54, 24, G)
		d.o(x, 89, 51, 21, WOOD)
		d.c.type_at(d.x + x, d.y + 99, "215", 27, W)
	for x in [66, 306, 945, 1208]:
		var end = x + 8. * sway * sin(x)
		d.l(x, 139, end, 180, K, 13)
		d.l(x - 2, 139, end - 2, 180, KRAFT, 5)
		d.stud(x, 146, 5)
		d.q(end, 175, end - 36, 209, end, 208, K, 8)
		d.q(end, 175, end + 36, 209, end, 208, K, 8)
		d.l(end - 11, 207, end + 11, 207, G, 5)
	for y in [367, 374, 381]:
		d.rect(-60, y, 1400, 4, G if y == 374 else K)
	# Buttoned moquette and sprung seat. A dark apron leaves room for dialogue.
	d.rect(-60, 388, 1400, 248, K)
	d.rect(-60, 391, 1400, 67, OX)
	for x in range(-60, 1380, 46):
		d.l(x, 391, x + 46, 458, WOOD, 3)
		d.l(x, 458, x + 46, 391, WOOD, 3)
		d.o(x + 23, 425, 5, 4, WOOD)
		d.o(x + 23, 423, 3, 2, R)
	d.rect(-60, 463, 1400, 27, WOOD)
	d.rect(-60, 463, 1400, 5, R)
	d.rect(-60, 492, 1400, 4, G)
	d.p([-60, 507, 1340, 507, 1340, 792, -60, 792], DARK)
	for i in range(-10, 11):
		d.l(640 + i * 78, 507, 640 + i * 157, 760, K, 3)
	for y in [539, 585, 652]:
		d.rect(-60, y, 1400, 4, K)


func _window(d, x, t, reveal):
	d.rect(x, 151, 384, 196, T)
	d.rect(x, 207, 384, 136, CEL)
	d.rect(x, 248, 384, 95, JADE)
	# Clip the scrolling flats to each pane before drawing its sash.
	for i in 10:
		var a = fposmod(i * 46. - t * 44. - x, 460.) - 46.
		var left = maxf(a, 0.)
		var right = minf(a + 41., 384.)
		if right <= left:
			continue
		var top = 233 - posmod(i * 29, 71)
		d.rect(x + left, top, right - left, 100, JADE)
		if a < 0 or a > 341:
			continue
		d.rect(x + a + 7, top - 9, 24, 12, JADE)
		d.l(x + a + 18, top - 8, x + a + 18, top - 14, N)
		for j in 3:
			d.rect(x + a + 5 + 11 * j, top + 8, 5, 12, G if (i + j) % 3 else K)
	d.rect(x, 273, 384, 71, N)
	for i in 5:
		var a = fposmod(i * 101. - t * 206. - x, 505.) - 88.
		var left = maxf(0., a)
		var right = minf(384., a + 84.)
		if right > left:
			d.rect(x + left, 283, right - left, 25, T)
			d.rect(x + left, 283, right - left, 3, G)
	if reveal > 0.:
		# The strip carrying the painted track peels off a brass roller.
		var y = 340. - reveal * 101.
		d.rect(x, y, 384, 343. - y, KRAFT)
		for i in 14:
			var a = fposmod(i * 30. - t * 136., 420.)
			if a > 27. and a < 380.:
				d.l(x + a, y, x + a - 22. * reveal, 341, WOOD, 7)
		for f in [.27, .73]:
			d.l(x, y + (341 - y) * f, x + 384, y + (341 - y) * f, N, 7)
			d.l(x, y + (341 - y) * f - 3, x + 384, y + (341 - y) * f - 3, W, 2)
		d.o(x + 38, y + 46, 31 * reveal, 45 * reveal, K)
		d.o(x + 38, y + 46, 23 * reveal, 35 * reveal, G)
		d.stud(x + 38, y + 46, 8)
	d.p([x + 277, 152, x + 306, 152, x + 194, 340, x + 165, 340], Color(1, 1, .9, .08))


func _poster(c, dx, dy, sway):
	var d = Pen.new(c, 640. + dx, 88. + dy)
	d.rect(-328, -48, 656, 101, K)
	d.rect(-322, -43, 644, 90, G)
	d.rect(-319, -40, 638, 84, N)
	d.rect(-313, -34, 626, 72, W)
	d.p([-313, -34, -256, -34, -216, 38, -313, 38], R)
	for j in 5:
		d.l(-310, 28, -305 + j * 10, -32, G, 2)
	d.o(-290, 21, 14, 14, W)
	c.type_at(d.x - 55, d.y - 1, "ALTERNATE REALITY", 26, K)
	c.type_at(d.x - 55, d.y + 23, "THE HAPPIEST PLACE OUTSIDE REALITY", 13, WOOD)
	d.l(128, -34, 128, 38, G)
	for j in 3:
		var cx = 169 + j * 53
		var cy = -9 if j != 1 else 5
		var scale = .75 if j == 1 else 1.
		d.o(cx, cy, 22. * scale, 23. * scale, K)
		d.o(cx, cy + 3, 17. * scale, 18. * scale, CREAM)
		if j == 2:
			d.o(cx - 15, cy - 14, 9, 9, K)
			d.o(cx + 13, cy - 16, 10, 8, K)
		for side in [-1, 1]:
			d.o(cx + 6 * side * scale, cy + 1, 1.8, 3, K)
		var shift = sway * 10. if j == 2 else 0.
		d.q(cx - 8 + shift, cy + 9, cx + shift, cy + 16, cx + 8 + shift, cy + 8, R, 3)
		d.p([cx - 25, 38, cx - 17, cy + 19, cx + 17, cy + 19, cx + 25, 38], [JADE, R, T][j])
		d.p([cx - 9, cy + 19, cx + 9, cy + 19, cx, cy + 27], W)
	d.stud(-318, 1)
	d.stud(318, 1)


func bird(c, x, y, scale_factor, t):
	var d = Pen.new(c, x, y, scale_factor)
	var breath = sin(TAU * t * .48)
	var glance = sin(t * 1.45)
	var blink = 1. - .94 * smoothstep(.938, 1., cos(t * 2.3 + 2.1))
	var speak = between_marks(t, 15., 16.) * (1. - between_marks(t, 21., 22.))
	# An upturned tail, spats, and two pigeon toes on the floor mark.
	d.p([-32, -92, -88, -86, -74, -69, -89, -72, -65, -55, -21, -56], K)
	for side in [-1, 1]:
		var a = side * 23.
		d.l(a, -65, a * 1.24, -13, K, 14)
		d.l(a, -51, a * 1.17, -23, G, 7)
		d.l(a - 4, -39, a + 7, -39, KRAFT)
		d.l(a - 4, -34, a + 7, -34, KRAFT)
		d.o(a * 1.5, -10, 29, 10, K)
		d.o(a * 1.5, -11, 25, 7, G)
		d.q(a * 1.52, -9, a * 1.78, -16, a * 2.05, -5, K)
		d.o(a * 1.18, -20, 13, 5, K)
		d.o(a * 1.18, -21, 11, 3, W)
	d.o(0, -105, 60, 69 + breath, W)
	d.o(0, -105, 57, 67 + breath, K)
	d.o(-5, -97, 34, 50, W)
	d.p([-44, -144, -30, -160, -4, -96, -39, -128, -28, -132], N)
	d.p([43, -144, 29, -160, -5, -96, 32, -127, 21, -133], N)
	d.o(-5, -92, 3, 3, K)
	d.o(-5, -79, 3, 3, K)
	# One wing reaches out. Two overlapping pinions give it a soft tip.
	var extend = sin(t * 3.) * 4.
	d.q(-42, -136, -74, -122, -73, -91 + extend, W, 31)
	d.q(-42, -136, -74, -122, -73, -91 + extend, K, 27)
	d.o(-72, -90 + extend, 15, 21, K)
	d.q(-84, -94 + extend, -79, -74 + extend, -75, -89 + extend, W, 1.6)
	d.q(-72, -88 + extend, -70, -75 + extend, -64, -86 + extend, W, 1.6)
	# Portfolio. The three contact prints age from a hatchling to a clerk.
	d.p([26, -130, 83, -148, 96, -63, 43, -46], K)
	d.p([29, -128, 80, -143, 93, -65, 45, -50], KRAFT)
	for j in 3:
		var yy = -147 + 27 * j
		var xx = 47 + 5 * j
		d.p([xx - 18, yy - 7, xx + 19, yy - 14, xx + 25, yy + 19, xx - 12, yy + 27], K)
		d.p([xx - 16, yy - 6, xx + 18, yy - 12, xx + 23, yy + 17, xx - 11, yy + 24], W)
		d.o(xx + 3, yy + 8, 6 + j * 2, 7 + j * 2, N)
		d.o(xx, yy + 7, 3 + j, 4 + j, W)
		d.p([xx - 9, yy + 9, xx - 1, yy + 6, xx - 1, yy + 12], G)
		d.q(xx + 2, yy + 4, xx + 1, yy - 6, xx + 8, yy - 5, N, 2)
		if j == 2:
			d.p([xx - 10, yy + 15, xx, yy + 20, xx + 10, yy + 12], G)
	d.p([36, -88, 88, -102, 96, -63, 43, -46], K)
	d.p([39, -86, 86, -99, 93, -65, 45, -49], OX)
	d.l(43, -78, 86, -90, G)
	d.stud(69, -79)
	d.q(44, -118, 24, -98, 52, -92, W, 14)
	d.q(44, -118, 24, -98, 52, -92, K, 11)
	d.o(52, -92, 9, 7, K)
	# Pinned linen collar.
	d.p([-46, -163, 40, -163, 28, -121, -4, -139, -33, -121], K)
	d.p([-43, -163, 38, -163, 26, -126, -4, -143, -32, -126], W)
	d.p([-6, -137, -22, -143, -20, -126, -6, -132, 10, -126, 14, -143], R)
	d.stud(-5, -135, 4)
	# A glossy blue-black cap, split white mask and gaping gold bill.
	var h = Pen.new(
		c, x + 2. * glance * scale_factor, y + (-217. + breath * 2.) * scale_factor, scale_factor
	)
	h.o(0, 0, 73, 67, W)
	h.o(0, 0, 71, 65, K)
	h.p([-14, -53, -31, -79, -7, -71, 1, -83, 9, -69, 34, -76, 18, -53], K)
	h.q(-49, -37, -26, -65, 18, -55, N, 6)
	h.p([-55, 0, -82, 9, -68, 16, -80, 25, -53, 36], K)
	h.p([55, 0, 82, 9, 68, 16, 80, 25, 53, 36], K)
	h.o(0, 18, 58, 40, W)
	for side in [-1, 1]:
		h.o(side * 26, -1, 28, 36, W)
		var x0 = side * 26
		h.q(x0 - 15, -21 + side * 3, x0 - 1, -34, x0 + 14, -23 - side * 3, K, 3)
		var pupil = side * 20 + glance * 3.
		h.o(pupil, -3, 10, 19 * blink, K)
		if blink > .45:
			h.o(pupil - 3, -11, 3.2, 4.5, W)
		else:
			h.l(pupil - 11, -2, pupil + 12, -4, K, 2)
		h.q(side * 49, 14, side * 54, 12, side * 51, 6, K, 1.7)
	var talk = 11. * speak * absf(sin(15. * t))
	h.o(0, 31 + talk * .45, 23, 13 + talk * .52, K)
	h.o(0, 36 + talk * .7, 15, 5, R)
	h.p([-31, 24, -16, 13, 1, 9, 17, 13, 32, 24, 3, 34, -7, 33], K)
	h.p([-26, 23, -14, 16, 1, 12, 14, 16, 27, 23, 1, 30], G)
	h.l(-12, 19, -3, 16, W, 2.4)
	h.q(-36, 20, -30, 29, -18, 26, K, 2)
	h.q(36, 20, 30, 29, 18, 26, K, 2)


func _passenger(c, dx, dy, t, lean):
	# Wet patent shoes, raincoat, a folded umbrella and rings of water.
	var d = Pen.new(c, dx + 358, dy + 319)
	for side in [-1, 1]:
		var a = side * 19
		d.l(a - 10, 105, a, 177, K, 23)
		d.l(a - 10, 105, a, 177, CREAM, 16)
		d.o(a + 10, 199, 37, 6, T)
		d.o(a + 10, 198, 31, 4, DARK)
		d.l(a + 4, 202, a + 26, 202, CEL, 1.5)
		d.o(a + 7, 183, 23, 11, K)
		d.l(a - 8, 182, a - 8, 194, K, 7)
		d.q(a + 8, 177, a + 21, 175, a + 24, 181, W, 2)
		d.o(a + 23, 184, 3, 2, CEL)
	d.p([-38, -39, 21, -31, 26, 43, 55, 115, -53, 119, -65, 93], K)
	d.p([-33, -34, 18, -26, 21, 47, 50, 111, -49, 115, -60, 95], R)
	d.p([-35, -26, -15, 4, -30, 96, -55, 101], OX)
	d.l(-3, -2, 23, 109, WOOD, 2)
	for i in 4:
		d.stud(3 + i * 5., 12 + i * 22., 3.)
	d.p([-39, -35, 31, -36, 0, 4], K)
	d.p([-30, -30, 26, -32, -4, -5], W)
	d.q(21, 18, 68, 51, 39, 56, K, 19)
	d.q(21, 18, 68, 51, 39, 56, OX, 13)
	d.l(38, 55, 53, 184, G, 4)
	d.p([36, 72, 19, 142, 32, 137, 45, 148, 57, 136, 70, 140, 42, 71], N)
	d.l(40, 74, 45, 146, CEL, 2)
	d.q(38, 55, 33, 21, 56, 35, G, 5)
	d.q(-37, -13, -66, 51, 22, 51, K, 27)
	d.q(-37, -13, -66, 51, 22, 51, OX, 22)
	d.o(28, 53, 15, 10, K)
	d.o(29, 52, 13, 8, W)
	var face = Pen.new(c, dx + 349 + 7 * lean, dy + 254 + sin(t * 3.) * 2. + lean * 8.)
	face.o(0, -2, 45, 53, K)
	face.o(8, 4, 31, 36, W)
	face.o(-17, 13, 14, 16, K)
	face.p([20, 2, 32, 12, 27, 15], K)
	face.q(1, 6, 9, 11, 16, 4, K, 2)
	face.l(1, 6, -2, 2, K, 2)
	face.q(15, 23, 23, 26, 29, 20, R, 3)
	face.stud(-18, 31)
	face.o(1, -29, 44, 39, JADE)
	face.q(-45, -25, -6, -40, 45, -14, K, 14)
	face.q(-45, -24, -6, -39, 45, -13, G, 8)
	face.q(-54, -10, -2, -28, 53, -1, K, 12)
	face.q(-54, -10, -2, -28, 53, -1, T, 8)
	face.o(-34, -20, 12, 13, R)
	face.stud(-34, -19, 5)


func _elephant(c, dx, dy, t, sway, fold, lean):
	# The bent legs are two cardboard pieces on a brass paper fastener.
	var d = Pen.new(c, dx + 166, dy + 318)
	d.p([-78, -14, -5, -49, 65, 6, 73, 123, -69, 125, -83, 80], K)
	d.p([-74, -12, -4, -44, 61, 9, 69, 119, -66, 120, -78, 78], KRAFT)
	d.p([-59, 92, -49, 0, 30, -14, 43, 105], G)
	d.l(-55, 27, 38, 81, CREAM, 2)
	for j in 2:
		var a = -46 + j * 67.
		var knee = a + 37. - fold * 31.
		var top = 115. - fold * 18.
		d.l(a, 76, knee, top, K, 53)
		d.l(a, 76, knee, top, G, 46)
		d.l(knee, top, knee - 26. * fold, 171., K, 45)
		d.l(knee, top, knee - 26. * fold, 171., KRAFT, 39)
		d.o(knee, top, 25, 24, K)
		d.o(knee, top, 22, 21, G)
		d.stud(knee, top, 7)
		var foot = knee - 26. * fold
		d.p([foot - 22, 155, foot + 19, 151, foot + 39, 173, foot + 35, 184, foot - 25, 184], K)
		d.p([foot - 19, 157, foot + 17, 154, foot + 35, 173, foot + 32, 181, foot - 22, 181], G)
		for i in 3:
			d.o(foot + 3. + i * 12., 176, 5, 6, CREAM)
	var h = Pen.new(c, dx + 158 + sway * 5. + lean * 10., dy + 266 + lean * 15.)
	h.p([-57, -21, -83, -68, -115, -60, -125, -17, -108, 37, -67, 50, -35, 32], K)
	h.p([-57, -14, -83, -63, -112, -57, -121, -17, -104, 34, -66, 46, -38, 31], G)
	h.p([-49, 8, -87, -42, -108, -32, -97, 16, -67, 34], KRAFT)
	h.o(1, -4, 71, 68, K)
	h.o(1, -5, 67, 64, G)
	h.p([-60, -31, -32, -48, 4, -54, -28, 5, -26, 39, -61, 28], KRAFT)
	h.l(-40, -41, 43, 38, CREAM)
	h.l(-56, 12, -11, -48, CREAM)
	h.stud(-51, -1, 7)
	h.o(16, -8, 17, 24, K)
	h.o(16, -8, 14, 20, W)
	h.o(21, -5, 7, 13, K)
	h.o(23, -10, 2, 3, W)
	h.q(-5, -29, 13, -47, 31, -35, K, 4)
	h.q(-11, 20, -1, 38, 28, 32, K, 3)
	h.p([12, 41, 33, 43, 53, 30, 41, 53, 18, 56], W)
	var tip = 77. + 8. * sin(t * 3.)
	h.q(46, 2, 51, 102, 103, tip, K, 36)
	h.q(46, 2, 51, 102, 103, tip, G, 29)
	h.q(95, tip + 3, 119, tip - 2, 119, tip - 23, K, 24)
	h.q(92, tip + 2, 119, tip - 2, 119, tip - 23, G, 19)
	h.o(119, tip - 23, 13, 6, K)
	h.o(119, tip - 22, 10, 4, KRAFT)
	h.l(36, 22, 62, 19, KRAFT, 3)
	h.l(42, 41, 68, 32, KRAFT, 3)
	h.l(53, 59, 75, 46, KRAFT, 3)
	h.l(69, 72, 84, 55, KRAFT, 3)


func _pencil(c, dx, dy, t, sway, lean):
	var rain = fposmod(t * .72, 1.)
	var keep = sin(PI * rain)
	var d = Pen.new(c, dx + 1084, dy + 300)
	d.q(-112, -161, -125, -150, -110, -141, G, 6)
	d.o(-113, -138 + 331. * rain * rain, 4, 8, GLASS)
	d.o(-113, 208, 32, 4, T)
	d.o(-113, 208, 25, 2, N)
	for side in [-1, 1]:
		d.q(16 * side, 101, 38 * side, 144, 32 * side, 197, K, 13)
		d.o(42 * side, 200, 23, 9, K)
		d.q(39 * side, 194, 54 * side, 191, 58 * side, 199, CREAM, 2)
	var h = Pen.new(c, dx + 1084 + 5. * sway + lean * 8., dy + 300 + lean * 10.)
	h.p([-36, -68, -2, -135, 38, -68, 38, 116, -36, 116], K)
	h.p([-32, -67, -1, -125, 34, -67, 34, 106, -32, 106], W)
	h.p([-15, -101, -2, -135, 16, -101], K)
	h.p([-32, -63, -16, -73, 0, -60, 17, -73, 34, -62, 34, 98, -32, 98], G)
	h.p([17, -72, 34, -62, 34, 98, 17, 98], KRAFT)
	h.l(-17, -69, -17, 89, CREAM)
	h.rect(-34, 52, 69, 42, N)
	h.rect(-34, 94, 69, 20, R)
	h.rect(-31, 87, 63, 4, G)
	h.p([-33, 13, 0, 36, 34, 11, 34, 53, -33, 53], K)
	h.p([-24, 22, 1, 35, 22, 21, 1, 56], W)
	h.p([-1, 32, -10, 46, 0, 56, 8, 46], R)
	for i in [-17, 4]:
		h.o(i, -26, 8, 16, K)
		h.o(i - 3, -32, 2, 4, W)
		h.l(i - 10, -41, i + 7, -51, K, 3)
	h.p([-8, -12, -38, -7, -9, -1], K)
	h.q(-14, 8, -9, 2, 0, 6, K, 2)
	h.q(31, 29, 91, 48, 36, 84, K, 10)
	h.o(38, 83, 10, 13, W)
	var hand = -88. + keep * 31.
	h.q(-33, 26, -66, 86, hand, 14, K, 14)
	h.q(-33, 26, -66, 86, hand, 14, W, 9)
	h.l(hand - 8, 18, hand + 8, 13, K, 8)
	h.o(hand, 2, 13, 15, K)
	h.o(hand, 2, 10, 12, W)
	h.l(hand - 4, 2, hand - 10, -18, K, 7)
	h.l(hand - 4, 2, hand - 10, -17, W, 4)


func _strap(c, dx, dip, sway, opened, age, motion):
	var rebound = 0.
	if age >= 0.:
		rebound = 44. * sin(age * 8.) * exp(-1.7 * age) * motion
	var end = 480. + dx + 6. * sway + rebound
	var y = 289. + dip - 24. * opened
	var anchor = 480. + dx
	var top = 139. + dip
	for side in [-1., 1.]:
		var a = anchor + 6. * side
		var b = end + (59. - 16. * opened) * side
		c.line(a, top, b, y, K, 20.)
		c.line(a, top, b, y, KRAFT, 14.)
		c.line(a, top, b, y, WOOD, 10.)
		c.line(a, top, b, y, G, 1.6)
	var d = Pen.new(c, end, y)
	d.o(anchor - end, top - y, 17, 16, K)
	d.o(anchor - end, top - y, 14, 11, G)
	d.rect(anchor - end - 10, top - y - 6, 20, 12, N)
	var width = 65. - 16. * opened
	d.l(-width, 0, width, 0, K, 21)
	d.l(3 - width, 0, width - 3, 0, WOOD, 15)
	d.l(3 - width, -4, width - 3, -4, G, 2)
	d.stud(6 - width, 0, 6)
	d.stud(width - 6, 0, 6)
	if age >= 1.7:
		return
	var relax = between_marks(age, .05, .34)
	var fall = between_marks(age, .44, 1.68)
	var palm = 469. + dx + 5. * sway + 75. * opened - 164. * fall
	var wrist = 300. + dip + relax * 84. + 388. * fall
	var g = Pen.new(c, palm, wrist)
	# One continuous hose. The ink lip inside the cuff hides the join.
	g.q(-39, 60, -192, 138, -374, 501, N, 74)
	g.q(-39, 60, -192, 138, -374, 501, K, 66)
	g.q(-33, 82, -155, 126, -278, 361, N, 7)
	g.o(-21, 59, 53, 23, K)
	g.o(-21, 58, 48, 18, W)
	g.o(-20, 54, 42, 11, K)
	g.o(-5, 7, 61, 59, K)
	g.o(-5, 7, 56, 54, W)
	g.o(-17, 35, 37, 24, W)
	for j in 3:
		var x = -37 + j * 35.
		var spread = (j - 1.) * relax * 15.
		var tip = -19. - relax * (45. if j == 1 else 37.)
		g.q(x, -2, x + spread, -65. - 20. * relax, x + spread + 8., tip, K, 37)
		g.q(x, -3, x + spread, -63. - 20. * relax, x + spread + 8., tip, W, 30)
		g.o(x + spread + 8., tip, 18.5, 17, K)
		g.o(x + spread + 8., tip - 1, 15, 14, W)
	g.q(18, 36, 77, 15, 56 + relax * 27., -14, K, 36)
	g.q(17, 33, 74, 13, 56 + relax * 27., -14, W, 29)
	g.o(54 + relax * 27., -14, 18, 20, K)
	g.o(54 + relax * 27., -13, 14.5, 16, W)
	for j in 3:
		var a = -31. + 13. * j
		g.q(a, 3, a + 2., 18, a - 8., 31, K, 3.)


func _camera(c, t, hero, dip, motion):
	if t <= 10.:
		return
	var offer = between_marks(t, 10., 13.)
	var hand = between_marks(t, 17., 19.7)
	var press = between_marks(t, 19.55, 19.88) - between_marks(t, 19.94, 20.36)
	var open = between_marks(t, 19.9, 20.74)
	var take = between_marks(t, 20.5, 22.)
	var forward = between_marks(t, 22., 25.)
	var x = hero - 70. * (1. - offer) + 35. * take
	var y = 705. - 259. * offer + dip + 24. * take + 4. * press
	var scale = .70 + .28 * offer + .38 * forward * motion
	var d = Pen.new(c, x, y, scale)
	# The offering pinion recedes as the white glove takes the weight.
	if take < 1.:
		var edge = -89. - 47. * take
		d.q(-59, -32, edge - 38, 67, edge + 37., 60, W, 26)
		d.q(-59, -32, edge - 38, 67, edge + 37., 60, K, 21)
	# Morocco leather, welt stitching, brass corners and a sprung latch.
	d.q(-42, -42, -43, -88, 0, -81, K, 17)
	d.q(42, -42, 43, -88, 0, -81, K, 17)
	d.l(-34, -76, 34, -76, K, 22)
	d.l(-30, -78, 30, -78, KRAFT, 5)
	d.p([-97, -49, -89, -57, 89, -57, 97, -49, 97, 57, 89, 65, -89, 65, -97, 57], W)
	d.rect(-94, -54, 188, 116, K)
	d.rect(-89, -49, 178, 106, N)
	d.rect(-85, -45, 170, 98, K)
	for i in range(-68, 70, 8):
		d.rect(i, 48, 5, 1, G)
	for side in [-1, 1]:
		var a = side * 81
		d.rect(a - 11, -51, 22, 13, G)
		d.rect(a - 11, 46, 22, 13, G)
		d.stud(a, 52, 3)
		d.l(a, -38, a, 43, N, 3)
	if take < 1.:
		for j in 3:
			var a = -88. - take * 21. + j * 9.
			d.o(a, 30. + j * 10., 17, 8, W)
			d.o(a - 2, 30. + j * 10., 16, 6, K)
	var lid = -14. - open * 69.
	d.rect(-94, lid - 26, 188, 28, K)
	d.rect(-88, lid - 21, 176, 14, N)
	d.l(-88, lid, 88, lid, KRAFT, 3)
	if open > 0.:
		# A nested lens rises from the case on its bellows.
		d.rect(-69, -57 * open, 138, 57 * open, N)
		d.rect(-61, -58 * open, 122, 12, G)
		d.rect(-51, -57 * open, 97, 9, K)
		d.rect(33, -67 * open, 18, 12, R)
		for ring in [[45, G], [42, K], [38, N], [33, G], [31, K], [25, JADE], [17, K]]:
			d.o(0, -6, ring[0] * open, ring[0] * open, ring[1])
		d.o(-7 * open, -6 - 11 * open, 8 * open, 8 * open, W)
		d.o(12 * open, -6 - 8 * open, 4 * open, 4 * open, CEL)
		d.q(6 * open, -6 + 22 * open, 16 * open, -6 + 19 * open, 20 * open, -6 + 10 * open, T, 2)
	# Four nested whorls on the catch, repeated on the approaching fingertip.
	d.rect(-16, lid - 13, 32, 33, K)
	d.rect(-14, lid - 12, 28, 30, G)
	for j in 4:
		var r = 3. + j * 2.4
		d.q(-r, lid + 10, -r, lid - r, 0, lid - r, KRAFT, 1.3)
		d.q(0, lid - r, r, lid - r, r, lid + 7, KRAFT, 1.3)
	if hand <= 0.:
		return
	var palm = Pen.new(
		c, x + scale * (112. + 82. * (1. - hand)), y + scale * (44. + 278. * (1. - hand)), scale
	)
	palm.q(37, 42, 157, 110, 280, 345, N, 62)
	palm.q(37, 42, 157, 110, 280, 345, K, 55)
	palm.o(42, 47, 39, 17, K)
	palm.o(42, 47, 35, 13, W)
	palm.o(14, 13, 43, 47, K)
	palm.o(14, 13, 39, 43, W)
	for j in 3:
		var a = -24. + 5. * j
		var b = -2. + 16. * j
		palm.l(a, b, 20, b, K, 23)
		palm.o(a, b, 12, 12, K)
		palm.l(a, b, 20, b, W, 17)
		palm.o(a, b, 9, 9, W)
	# The index pushes the catch up and folds away from the glass.
	var reach = -91. - 18. * press + 74. * take
	var high = -54. - 17. * open
	palm.q(23, 5, -3, -62, reach, high, K, 31)
	palm.q(23, 5, -3, -62, reach, high, W, 25)
	palm.o(reach, high, 16, 16, K)
	palm.o(reach, high, 13, 13, W)
	for j in 3:
		var r = 4. + j * 2.4
		palm.q(reach - r, high + 5, reach - r, high - r, reach, high - r, KRAFT, 1.3)
		palm.q(reach, high - r, reach + r, high - r, reach + r, high + 5, KRAFT, 1.3)
