extends RefCounted
## Four moving flats viewed broadside from the boat. The company's mechanism
## keeps running without input. Only the quieter story in front of it changes.
const INK := Color("101522")
const BLUE := Color("213344")
const JADE := Color("377e7c")
const GOLD := Color("ecae65")
const PAPER := Color("f5e9cd")
const ROSE := Color("cb594e")


func paint(c, beat: String, t: float, acted: float, taps: int):
	var travel = 0. if c.still else 1. - 2. * smoothstep(0., 11.5, t)
	var x = 640. + travel * 14.
	var accent = ROSE if beat in ["home", "freedom"] else JADE
	_hall(c, t, travel, accent)
	match beat:
		"work":
			_deliveries(c, x, t, acted)
		"home":
			_dollhouse(c, x, t, acted)
		"improvement":
			_sitting(c, x, t, acted)
		"freedom":
			_organ(c, x, t, acted, taps)
	_water(c, t, travel, accent)


func _hall(c, t, travel, accent):
	c.box(0, 0, 1280, 720, INK)
	# Two layers of painted scenery. Only the foreground pilasters move
	# appreciably against the high fanlight as the boat passes.
	var x = 640. + travel * 5.
	c.oval(x, 471, 565, 429, BLUE)
	for i in range(-6, 7):
		var angle = .229 * i
		var a = Vector2(x + sin(angle - .052) * 545., 473. - cos(angle - .052) * 410.)
		var b = Vector2(x + sin(angle + .052) * 545., 473. - cos(angle + .052) * 410.)
		c.poly([Vector2(x, 471), a, b], Color(accent, .22))
		c.oval((a.x + b.x) * .5, (a.y + b.y) * .5, 3.4, 3.4, GOLD)
	for s in [-1, 1]:
		for i in 5:
			var roof = 245. + (i * 79 % 146)
			var p = x + s * (391. + i * 58.)
			c.box(p - 32, roof, 64, 510 - roof, INK)
			c.box(p - 19, roof - 15, 38, 16, INK)
			c.line(p, roof - 36, p, roof, BLUE, 3.)
			for j in 3:
				c.box(p - 20 + j * 15, roof + 11, 8, 31, accent if j == 1 else BLUE)
		var post = 640. + s * 526. + travel * 29.
		c.box(post - 29, 116, 58, 410, INK)
		for j in 3:
			c.box(post - 12 + 11 * j, 173, 4, 305, GOLD if j == 1 else BLUE)
			c.box(post - 44 + j * 7, 118 + j * 17, 88 - j * 14, 12, accent)
			c.box(post - 30 - j * 7, 480 + j * 14, 60 + j * 14, 9, accent)
		var lamp = post - 24. * s
		c.line(post, 196, lamp, 218, GOLD, 3.)
		c.oval(lamp, 240, 30, 49, Color(GOLD, .09))
		c.poly([Vector2(lamp, 207), Vector2(lamp + 12, 235), Vector2(lamp, 270),
				Vector2(lamp - 12, 235)], PAPER)
		c.box(lamp - 15, 232, 30, 5, GOLD)
		for i in 6:
			var p = 640. + s * (165. + i * 56.) + travel * 10.
			var h = 103. + .00126 * (p - x) * (p - x)
			c.line(p, h - 32, p, h, Color(PAPER, .32))
			c.oval(p, h, 3., 4., PAPER if sin(t * PI * 2. - i) > .55 else GOLD)
	c.box(0, 518, 1280, 202, INK)
	c.box(x - 491, 512, 982, 9, GOLD)
	c.box(x - 478, 523, 956, 6, accent)


func _water(c, t, travel, accent):
	# Broken reflections, cut short beneath the centre of the caption strip.
	for s in [-1, 1]:
		for i in 14:
			var phase = t * 2.6 + i * 2.16 + s
			var y = 535 + i * 7
			var x = 640. + s * (489. + sin(phase) * 18.) + travel * 31.
			var w = 8. + 26. * (.5 + .5 * sin(phase * 1.7))
			c.line(x - w, y, x + w, y, Color(GOLD if i % 4 == 0 else accent, .49 - .029 * i), 3.)
			c.line(x + 48 * s, y + 3, x + (80 + w) * s, y + 3, BLUE, 2.)


func _rod(c, a, b, width, color):
	c.line(a.x, a.y, b.x, b.y, color, width)
	c.oval(a.x, a.y, width * .5, width * .5, color)
	c.oval(b.x, b.y, width * .5, width * .5, color)


func _spark(c, x, y, radius, color):
	if radius < .5:
		return
	for i in 5:
		var v = Vector2.UP.rotated((i - 2.) * .64)
		c.line(x + v.x * radius, y + v.y * radius, x + v.x * radius * 1.55,
				y + v.y * radius * 1.55, color, 3.)


func _palm(c, x, y, s, side):
	# A horizontal palm with a folded thumb, three plump knuckles and a cuff.
	c.oval(x, y, 30 * s, 14 * s, INK)
	c.oval(x, y, 27 * s, 11 * s, PAPER)
	for i in 3:
		var p = x + side * (15 + 8 * i) * s
		c.oval(p, y - i * 3 * s, 7 * s, 9 * s, INK)
		c.oval(p, y - i * 3 * s, 5 * s, 7 * s, PAPER)
	c.oval(x - side * 4 * s, y + 3 * s, 15 * s, 8 * s, INK)
	c.oval(x - side * 5 * s, y + 2 * s, 14 * s, 6 * s, PAPER)
	c.oval(x - side * 26 * s, y + 1 * s, 9 * s, 16 * s, INK)
	c.oval(x - side * 26 * s, y + 1 * s, 6 * s, 13 * s, PAPER)


func _point(c, tip: Vector2, dir: Vector2, s):
	var d = dir.normalized() * s
	var n = Vector2(-d.y, d.x)
	var palm = tip - d * 38
	for shade in [INK, PAPER]:
		var pad = 3 if shade == INK else 0
		c.oval(palm.x, palm.y, (22 + pad) * s, (22 + pad) * s, shade)
		_rod(c, palm + d * 8, tip - d * 6, (13 + 2 * pad) * s, shade)
		_rod(c, palm - d * 19 - n * 18, palm - d * 19 + n * 18, (10 + 2 * pad) * s, shade)
		for i in 2:
			var end = palm + d * (16 - 6 * i) + n * (11 + i * 9)
			_rod(c, end - d * 8, end, (13 + pad * 2) * s, shade)
	for i in 3:
		var at = palm - d * 6 + n * (i - 1) * 6
		_rod(c, at, at + d * (12 - i), 2. * s, INK)


func _bottle(c, base: Vector2, s, angle, fill, capped):
	var u = Vector2.RIGHT.rotated(angle) * s
	var v = Vector2.UP.rotated(angle) * s
	var shape = []
	for p in [Vector2(-16, 0), Vector2(-16, 45), Vector2(-9, 56), Vector2(-9, 69),
			Vector2(9, 69), Vector2(9, 56), Vector2(16, 45), Vector2(16, 0)]:
		shape.append(base + u * p.x + v * p.y)
	c.poly(shape, INK)
	var centre = base + v * 33.
	for i in shape.size():
		shape[i] = centre.lerp(shape[i], .88)
	c.poly(shape, PAPER)
	if fill < 1.:
		var a = base + v * (5. + fill * 39.)
		var b = base + v * 45.
		c.poly([a - u * 12, b - u * 12, b + u * 12, a + u * 12], JADE)
	_rod(c, base + v * 69. - u * 9, base + v * 69. + u * 9, 6. * s, ROSE if capped else GOLD)
	var label = base + v * 24.
	c.oval(label.x, label.y, 10. * s, 10. * s, ROSE)
	c.oval(label.x, label.y, 6. * s, 6. * s, PAPER)
	c.oval(label.x, label.y, 3. * s, 3. * s, ROSE)


func _deliveries(c, x, t, acted):
	# The same seven gloves and one endlessly recycled bottle.
	var cycle = fposmod(t, 6.) if c.still else fposmod(t * 2., 8.)
	var laps = floori(t * .25)
	c.box(x - 409, 310, 818, 58, INK)
	c.box(x - 403, 314, 806, 6, GOLD)
	for i in 7:
		var p = x + (i - 3.) * 111.
		var wave = maxf(0., 1. - absf(cycle - i))
		var lift = sin(wave * 1.571)
		var y = 267. - lift * 11.
		var crank = Vector2(p, 339)
		var hinge = crank + Vector2.UP.rotated(t * PI + i) * 12.
		c.oval(p, 339, 21, 21, JADE)
		c.oval(p, 339, 14, 14, BLUE)
		_rod(c, hinge, Vector2(p - 21, y + 2), 11., INK)
		c.oval(hinge.x, hinge.y, 5, 5, GOLD)
		_palm(c, p, y, .97, 1)
	for s in [-1, 1]:
		var p = x + s * 373
		c.box(p - 10, 166, 20, 151, INK)
		c.oval(p, 165, 21, 21, GOLD)
		c.oval(p, 165, 15, 15, INK)
		var spoke = Vector2.RIGHT.rotated(t * PI) * 11.
		_rod(c, Vector2(p, 165) - spoke, Vector2(p, 165) + spoke, 4., PAPER)
	c.line(x - 373, 155, x + 373, 155, GOLD, 4.)
	c.line(x - 373, 175, x + 373, 175, INK, 5.)
	var pos = floorf(cycle) + smoothstep(.06, .94, fposmod(cycle, 1.))
	var back = clampf((cycle - 6.) * .5, 0., 1.)
	var p = x + (minf(6., pos) - 3.) * 111. - 666. * smoothstep(0., 1., back)
	var y = 247. - 45. * sin(PI * back) - 15. * sin(PI * fposmod(pos, 1.))
	_bottle(c, Vector2(p, y), .89, .09 * sin(TAU * cycle), 1., true)
	c.box(x - 89, 102, 178, 70, INK)
	c.box(x - 86, 105, 172, 64, GOLD)
	for i in 3:
		var slot = x + (i - 1) * 53
		c.box(slot - 25, 110, 50, 54, INK)
		c.type_at(slot, 150, str(1 + laps) if i == 2 else "0", 40, PAPER)
	if t >= 4.:
		_spark(c, x + 94, 148, 26. * (1. - smoothstep(.0, .36, cycle)), GOLD)
	# A second, much larger bottle on this side of the scenery.
	c.box(x - 447, 468, 894, 42, BLUE)
	c.box(x - 449, 466, 898, 6, GOLD)
	var pass_it = smoothstep(.0, .7, acted)
	var pour = smoothstep(.68, 1.1, acted) - smoothstep(1.72, 2.16, acted)
	var filled = smoothstep(1.1, 1.77, acted)
	var sip = smoothstep(1.84, 2.6, acted)
	var base = Vector2(x - 253. + 246. * pass_it, 451. - 57. * pour)
	var cup = Vector2(x + 127. + 113. * sip, 449. - 35. * sip)
	_rod(c, Vector2(x - 404, 495), base + Vector2(-46, 15), 24., INK)
	_palm(c, base.x, base.y + 13., 1.5, 1)
	_bottle(c, base, 1.42, 1.463 * pour, 1. - filled * .8, pass_it < .9)
	if acted >= 1.03 and acted < 1.78:
		_rod(c, base + Vector2.UP.rotated(1.463 * pour) * 97., cup + Vector2(0, -12), 6., PAPER)
	_bird(c, x + 320, 429. + 3. * sin(PI * t), sip)
	_rod(c, Vector2(x + 327, 468), cup + Vector2(25, 15), 17., INK)
	_palm(c, cup.x, cup.y + 10, 1.04, -1)
	c.oval(cup.x + 25, cup.y - 20, 15, 13, PAPER)
	c.oval(cup.x + 25, cup.y - 20, 9, 8, BLUE)
	c.box(cup.x - 24, cup.y - 38, 48, 35, ROSE)
	c.oval(cup.x, cup.y - 4, 24, 5, ROSE)
	c.oval(cup.x, cup.y - 37, 24, 6, PAPER if filled > .1 else GOLD)


func _bird(c, x, y, sip):
	c.oval(x + 12, y + 42, 61, 40, INK)
	c.poly([Vector2(x - 44, y), Vector2(x + 44, y - 6), Vector2(x + 9, y + 37)], PAPER)
	c.oval(x, y - 23, 47, 43, INK)
	c.oval(x - 16, y - 28, 21, 24, PAPER)
	c.oval(x - 23, y - 28, 6, maxf(2., 13. - 11. * sip), INK)
	c.poly([Vector2(x - 36, y - 24), Vector2(x - 79, y - 12), Vector2(x - 37, y - 6)], GOLD)
	c.oval(x + 6, y + 25, 7, 7, ROSE)


func _dollhouse(c, x, t, acted):
	# From a clasp and carpet sides to three hinged, matching parlours.
	var opened = 1. if c.still else smoothstep(.0, 1.5, t)
	var width = 296. + 162. * opened
	var top = 257. - 96. * opened
	c.oval(x, top, 95, 55, GOLD)
	c.oval(x, top, 83, 45, INK)
	c.poly([Vector2(x - width, 497), Vector2(x - width + 35, top + 8),
			Vector2(x + width - 35, top + 8), Vector2(x + width, 497)], ROSE)
	for side in [-1, 1]:
		c.oval(x + side * 14, top - 11, 13, 13, GOLD)
		c.oval(x + side * 14, top - 15, 7, 5, PAPER)
	c.box(x - width + 17, top, 2. * width - 34., 20, GOLD)
	c.box(x - width + 21, top + 5, 2. * width - 42., 6, INK)
	for side in [-1, 1, 0]:
		var p = x + side * (110. + 175. * opened)
		var y = top + 19
		c.box(p - 139, y, 278, 301, INK)
		c.box(p - 132, y + 5, 264, 286, JADE)
		for i in 11:
			var u = p + (i - 5) * 24.
			c.box(u, y + 6, 4, 250, BLUE)
			c.oval(u + 2, y + 18, 5, 7, GOLD)
		for k in [-1, 1]:
			var r = p + k * 110
			c.box(r - 18, y + 11, 36, 234, ROSE)
			c.oval(r, y + 104, 26, 14, GOLD)
			c.box(p + k * 57 - 10, y + 159, 20, 119, GOLD)
			c.box(p + k * 57 - 6, y + 159, 12, 119, BLUE)
		c.box(p - 87, y + 146, 174, 14, GOLD)
		c.box(p - 82, y + 157, 164, 6, INK)
		c.box(p - 47, y + 163, 94, 114, INK)
		for i in 3:
			var h = 27. + 8. * sin(6. * t + i * 2.)
			c.oval(p - 18 + i * 18, y + 251 - h, 12, h, GOLD if i == 1 else ROSE)
		var place = 1. if c.still else smoothstep(1.14, 2.35, t)
		var flip = 0.
		if side == 0 and acted >= 0.:
			flip = smoothstep(.13, 1., minf(acted, t - 2.35))
		var cy = y + 85. + (1. - place) * 130
		var w = maxf(.054, absf(cos(PI * flip)))
		_picture(c, p, cy, w, flip > .5)
		# Three hands with the same movement. Only the middle one turns
		# the frame, leaving the drawing visible for the rest of the ride.
		var hold = 1. - smoothstep(2.29, 3., t)
		if side == 0 and acted >= 0.:
			hold = maxf(hold, 1. - smoothstep(.72, 1., flip))
		var tip = Vector2(p - 54. * w, lerpf(y + 260, cy + 23, hold))
		var elbow = Vector2(p - 105, y + 246)
		var shoulder = Vector2(p - 75, y + 286)
		_rod(c, shoulder, elbow, 13., INK)
		_rod(c, elbow, tip, 14., INK)
		_point(c, tip, tip - elbow, .71)
		for k in [-1, 1]:
			c.oval(p + k * 87, y + 293, 44, 47, BLUE)
			c.oval(p + k * 87, y + 237 + sin(t * PI) * 3, 32, 34, INK)
			c.oval(p + k * 58, y + 241, 10, 8, INK)
	# Rolled carpet edge hides the lower links as the bag opens.
	c.box(x - width, 476, width * 2., 35 + 120 * (1. - opened), INK)
	c.box(x - width, 476, width * 2., 6, GOLD)
	for i in range(-10, 11):
		var p = x + i * (width - 21.) * .1
		c.poly([Vector2(p - 12, 496), Vector2(p, 486), Vector2(p + 12, 496),
				Vector2(p, 506)], GOLD if i % 2 == 0 else ROSE)


func _picture(c, x, y, w, secret):
	c.box(x - 64 * w, y - 47, 128 * w, 96, BLUE)
	c.box(x - 61 * w, y - 46, 122 * w, 91, GOLD)
	c.box(x - 55 * w, y - 40, 110 * w, 79, PAPER if secret else BLUE)
	if secret:
		c.oval(x + 30 * w, y - 23, 14 * w, 13, GOLD)
		c.oval(x + 37 * w, y - 28, 11 * w, 11, PAPER)
		for i in 3:
			var p = x + (i - 1) * 27 * w
			var h = y - 12 + [0, 15, 6][i]
			var pen = [JADE, ROSE, INK][i]
			c.oval(p, h, 9 * w, 9, pen)
			c.oval(p + w, h, 6 * w, 6, PAPER)
			c.line(p, h + 7, p, y + 19, pen, 3.)
			for s in [-1, 1]:
				c.line(p, h + 12, p + s * 14 * w, y + 12, pen, 2.)
				c.line(p, y + 18, p + s * 8 * w, y + 30, pen, 2.)
	else:
		c.oval(x - 25 * w, y - 16, 12 * w, 12, ROSE)
		c.box(x - 54 * w, y + 12, 108 * w, 25, JADE)
		c.poly([Vector2(x + 2 * w, y - 29), Vector2(x + 2 * w, y + 7),
				Vector2(x + 34 * w, y + 7)], PAPER)
		c.poly([Vector2(x - 4 * w, y - 21), Vector2(x - 4 * w, y + 7),
				Vector2(x - 26 * w, y + 7)], GOLD)
		c.poly([Vector2(x - 35 * w, y + 11), Vector2(x + 36 * w, y + 11),
				Vector2(x + 24 * w, y + 22), Vector2(x - 23 * w, y + 22)], INK)


func _sitting(c, x, t, acted):
	var edge = x + 108.
	var erase = smoothstep(1.64, 2.94, t)
	var fall = smoothstep(2.83, 3.87, t)
	var save = minf(t - 4.07, acted)
	var reach = smoothstep(.0, .51, save) - smoothstep(.71, 1.65, save)
	var fetch = smoothstep(.68, 1.64, save)
	var crawl = smoothstep(3.84, 6.85, t)
	var wag = sin(t * 5. if c.still else t * 10.) * (1. - fall + fetch)
	# A brass portrait gauge with an open crawlspace underneath.
	c.box(edge - 472, 115, 488, 306, INK)
	c.box(edge - 463, 125, 470, 285, GOLD)
	c.box(edge - 450, 139, 443, 257, JADE)
	c.oval(edge - 243, 271, 116, 116, PAPER)
	c.box(edge - 460, 371, 474, 28, BLUE)
	for i in 17:
		c.box(edge - 440 + i * 26, 129, 3., 9 if i % 4 == 0 else 4, INK)
	for s in [edge - 455, edge]:
		for h in [131, 403]:
			c.oval(s, h, 7, 7, ROSE)
		c.box(s - 13, 419, 26, 92, INK)
		c.box(s - 24, 496, 48, 14, GOLD)
	# The loose tail moves below the set at its own pace.
	var root = Vector2(edge - 55 + 176. * fall - 68. * crawl, 338. + fall * 143.)
	root = root.lerp(Vector2(edge - 94, 346), fetch)
	var angle = -.25 + .26 * wag - .56 * fetch
	var bend = Vector2.RIGHT.rotated(angle)
	var length = 123. - 67. * fall + 26. * fetch
	var tail = root
	for i in 5:
		var target = root + bend * length * ((i + 1) * .2)
		target.y -= 33. * sin((i + 1) * .48) * (1. - fall + fetch)
		target.y += 8. * fall * (1. - fetch) * sin(9. * t + i * 1.52)
		_rod(c, tail, target, 15., INK if i < 4 else PAPER)
		tail = target
	# A terrier with one raised ear and a collar borrowed for the sitting.
	var snout = edge - 282. + 14. * reach
	var y = 258. + 5. * sin(PI * t) + 21. * reach
	c.oval(edge - 148, 331, 112, 56, INK)
	c.oval(edge - 222, 294, 57, 75, INK)
	c.oval(snout + 28, y, 63, 57, INK)
	c.oval(snout + 8, y - 56, 17, 41, INK)
	c.oval(snout + 50, y - 58, 21, 37, INK)
	c.oval(snout + 68, y - 45, 31, 16, INK)
	c.oval(snout + 47, y - 11, 24, 29, PAPER)
	c.oval(snout + 13, y - 11, 20, 27, PAPER)
	for i in [13, 47]:
		c.oval(snout + i + 7 * erase, y - 7 + 7 * fall, 6, 13, INK)
	c.oval(snout - 19, y + 17, 46, 23, PAPER)
	c.oval(snout - 60, y + 6, 15, 12, INK)
	c.oval(snout - 5, y + 23, 4, 3, INK)
	_rod(c, Vector2(edge - 254, 300), Vector2(edge - 188, 279), 13., ROSE)
	c.oval(edge - 243, 310, 10, 10, GOLD)
	for d in [230, 201]:
		c.oval(edge - d, 380, 22, 12, PAPER)
	c.box(edge - 474, 407, 500, 15, GOLD)
	c.box(edge - 482, 417, 516, 11, INK)
	# A pencil carriage swings its eraser through the edge of the frame.
	var slide = .32 if c.still else sin(erase * PI)
	var eraser = Vector2(edge + 260. - 244. * slide, 208. + 96. * slide + 55. * erase)
	var hinge = Vector2(edge + 311., 172.)
	c.line(hinge.x, 104., hinge.x, 414., INK, 22.)
	c.line(hinge.x, 104., hinge.x, 414., GOLD, 4.)
	_rod(c, hinge, eraser, 28., INK)
	_rod(c, hinge, eraser, 14., GOLD)
	c.oval(hinge.x, hinge.y, 23, 23, INK)
	c.oval(hinge.x, hinge.y, 13, 13, ROSE)
	_point(c, eraser, Vector2(-1, .24), 1.29)
	c.box(eraser.x - 28, eraser.y - 15, 40, 62, INK)
	c.box(eraser.x - 24, eraser.y - 11, 32, 54, ROSE)
	c.box(eraser.x - 24, eraser.y - 7, 32, 10, PAPER)
	if slide > .8:
		_spark(c, eraser.x - 35, eraser.y - 10, 34. * slide, GOLD)
	var paw = Vector2(edge - 97, 373).lerp(Vector2(edge + 125. - 68. * crawl, 472), reach)
	_rod(c, Vector2(edge - 135, 329), paw, 30., INK)
	for j in 3:
		c.oval(paw.x - 12 + j * 12, paw.y + sin(j) * 4, 11., 12., PAPER)


func _organ(c, x, t, acted, taps):
	var phase = fposmod(t * 2., 1.)
	var note = floori(t * 2.)
	var strike = 1. - smoothstep(.03, .46, phase)
	# Flared pipes, eleven stops, one recording. The needle returns to
	# the same groove whichever key the mechanism presses.
	for s in [-1, 1]:
		for i in 6:
			var p = x + s * (131. + 44. * i)
			var top = 124. + absf(3 - i) * 27. + 5. * sin(t * PI + i)
			c.box(p - 17, top, 34, 366 - top, INK)
			c.box(p - 14, top, 28, 354 - top, GOLD)
			c.box(p - 7, top, 6, 335 - top, PAPER)
			c.box(p + 6, top, 6, 335 - top, ROSE)
			c.oval(p, top, 21, 9, GOLD)
			c.oval(p, top, 17, 6, INK)
			c.box(p - 15, top + 21, 30, 6, INK)
			c.box(p - 10, top + 39, 20, 43, BLUE)
			c.box(p - 10, top + 39, 20, 5. + 36. * strike, JADE)
		var throat = x + s * 378.
		c.oval(throat, 265, 76, 90, INK)
		c.oval(throat, 259, 70, 84, GOLD)
		c.oval(throat, 259, 63, 77, ROSE)
		c.oval(throat - s * 13., 266, 44, 53, BLUE)
		c.oval(throat - s * 21., 266, 26. + strike * 6., 30. + strike * 9., INK)
		for i in 4:
			var p = throat + s * (47. + i * 14.)
			c.line(p, 251 - i * 9, p, 267 + i * 9, PAPER if i == 0 else Color(GOLD, strike), 3.)
	c.oval(x, 224, 124, 124, GOLD)
	c.oval(x, 224, 118, 118, INK)
	for i in 4:
		var r = 110 - i * 9
		c.oval(x, 224, r, r, BLUE)
		c.oval(x, 224, r - 3, r - 3, INK)
	c.oval(x, 224, 48, 48, ROSE)
	c.oval(x, 224, 8, 8, PAPER)
	var turn = Vector2.RIGHT.rotated(PI * t) * 31.
	c.oval(x + turn.x, 224 + turn.y, 5, 5, GOLD)
	for s in [-1, 1]:
		c.poly([Vector2(x + s * 37, 178), Vector2(x + s * 67, 140),
				Vector2(x + s * 95, 179)], Color(PAPER, .15))
	var head = Vector2(x + 68 - 5 * strike, 196 - 7 * strike)
	_rod(c, Vector2(x + 151, 288), head, 17., INK)
	_rod(c, Vector2(x + 151, 288), head, 9., GOLD)
	c.oval(head.x, head.y, 15, 15, PAPER)
	c.oval(head.x, head.y, 8, 8, INK)
	c.box(x - 400, 315, 800, 109, INK)
	c.box(x - 394, 319, 788, 4, GOLD)
	for i in 11:
		var p = x + (i - 5) * 66.
		var dy = (10. * strike if i == posmod(note * 7, 11) else 0.)
		c.box(p - 31, 329 + dy, 62, 76, GOLD)
		c.box(p - 31, 329 + dy, 62, 68, PAPER)
		c.oval(p, 382 + dy, 7, 7, ROSE)
		if i not in [2, 6, 9]:
			c.box(p + 23, 328, 19, 38, INK)
			c.box(p + 26, 331, 4, 27, BLUE)
	# The played answer is under the stage, half a second after the tap.
	c.box(x - 427, 423, 854, 89, INK)
	c.box(x - 432, 416, 864, 10, ROSE)
	var tap = 1. - smoothstep(.02, .23, acted) if acted >= 0. else 0.
	var reply = 1. - smoothstep(.03, .25, acted - .5) if acted >= .5 else 0.
	var from_x = x - 181.
	var to_x = x + 146.
	for s in [-1, 1]:
		c.box(x + 384 * s - 9, 421, 18, 91, GOLD)
		c.oval(x + 384 * s, 445, 18, 18, GOLD)
	_rod(c, Vector2(x - 424, 444), Vector2(x + 424, 444), 17., GOLD)
	c.line(x - 422, 441, x + 422, 441, PAPER, 3.)
	if acted >= 0. and acted < .54:
		var hit = lerpf(from_x, to_x, smoothstep(.0, .5, acted))
		c.oval(hit, 443, 21, 7, PAPER)
	for i in range(mini(taps, 8)):
		c.oval(x - 73 + i * 20, 467, 4, 4, PAPER if i % 2 else GOLD)
	var near = Vector2(from_x, 411. + tap * 26.)
	_rod(c, Vector2(x - 435, 332), near + Vector2(-41, -30), 25., INK)
	_point(c, near, Vector2(1., .8), 1.21)
	var far = Vector2(to_x, 484. - reply * 31.)
	_rod(c, Vector2(x + 323, 505), far + Vector2(30, 19), 21., BLUE)
	_point(c, far, Vector2(-1., -.62), .93)
	_spark(c, from_x, 436., 26. * tap, ROSE)
	_spark(c, to_x, 441., 29. * reply, PAPER)
