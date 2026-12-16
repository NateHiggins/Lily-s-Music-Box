extends "res://showcase/relevo_cast.gd"
## ¡Relevo! Travelling theatre. The game owns the clock and all contacts.
## Draw the same instantaneous bill for a local player or a remote bystander.
const NAMES = ["MERCADO", "LA ESTACIÓN", "FUNDICIÓN"]
const SKY = [Color("352356"), Color("082c53"), Color("371831")]
const GLOW = [Color("e7576d"), Color("309fae"), Color("ff7441")]
const DARK = [Color("321930"), Color("101d3b"), Color("23162e")]
const ROAD = [Color("57314b"), Color("304062"), Color("51313d")]
const BANNERS = [Color("ff5357"), BRASS, MINT, Color("ca73e3")]
var escaped = -1


func _horizon(zone, scroll, time):
	box(0, 0, 960, 540, SKY[zone])
	for i in 12:
		box(0, 66 + i * 18, 960, 18, SKY[zone].lerp(GLOW[zone], (i + 1) / 12.))
	var moon = 660 - fposmod(scroll * .04, 1200.)
	if moon < -90:
		moon += 1200.
	dot(moon, 174, 81, Color(PAPER, .09))
	dot(moon, 174, 64, Color(PAPER, .18))
	dot(moon, 174, 54, PAPER)
	for j in 5:
		box(moon - 60, 187 + j * 8, 120, j + 1, GLOW[zone])
	for j in 15:
		var x = fposmod(37. + j * 167. - scroll * .06, 1080.) - 55.
		var y = 100 + j * 73 % 76
		rays(x, y, 4, 2.7 + sin(time * 2. + j), 1., PAPER)
	for j in 15:
		var x = j * 80. - fposmod(scroll * .15, 80.) - 70.
		var y = 172 + posmod(j + floori(scroll * .15 / 80.), 7) * 12
		box(x, y, 86, 280 - y, DARK[zone].lerp(GLOW[zone], .25))
		box(x + 16, y - 10, 53, 16, DARK[zone].lerp(GLOW[zone], .25))
		line(x + 42, y - 9, x + 42, y - 30, DARK[zone], 2.)
		for k in 6:
			box(x + 8 + (k % 3) * 19, y + 9 + floori(k / 3.) * 18, 6, 9,
				BRASS if (j + k) % 3 == 1 else DARK[zone])


func _market(scroll, time):
	for i in 5:
		var x = i * 279 - fposmod(scroll * .58, 279.) - 192.
		var n = i + floori(scroll * .58 / 279.)
		var accent = BANNERS[n % 4]
		box(x + 6, 190, 252, 108, DARK[0])
		box(x + 14, 226, 236, 59, PLUM)
		box(x + 18, 226, 228, 28, HENNA)
		for j in 4:
			box(x + j * 60 + 18, 225, 6, 55, INK)
			var lantern = x + j * 60 + 48
			line(lantern, 213, lantern, 238, INK)
			dot(lantern, 238, 13, Color(PAPER, .16))
			dot(lantern, 238, 6, PAPER)
		var nameplate = ["FLORES", "LA RONDA", "PAN DULCE", "TALLER"][n % 4]
		poly([x + 34, 191, x + 49, 161, x + 216, 161, x + 230, 191], INK, 3., accent)
		label(x + 132, 184, nameplate, 22, PAPER)
		for j in 9:
			var left = x + 28 * j + 6
			var tint = accent if j % 2 == 0 else DARK[0]
			poly([left + 6, 192, left + 34, 192, left + 28, 216, left, 216], tint)
			dot(left + 14, 214, 14, tint)
		for j in 7:
			var base = x + 31 + j * 34
			dot(base, 265, 13, DYES[j % 3])
			dot(base - 6, 251 + sin(time * 3. + j), 9, BANNERS[j % 4])
			dot(base + 7, 253, 9, BANNERS[(j + 1) % 4])
			box(base - 15, 267, 29, 18, INK)
		box(x, 280, 266, 13, DARK[0])
		box(x, 280, 266, 3, BRASS)


func _station(scroll, time):
	# Riveted bridge and a late elevated train above the iron passenger hall.
	for j in 7:
		var x = j * 172 - fposmod(scroll * .39 + time * 67., 172.)
		box(x, 144, 168, 54, DARK[1])
		box(x, 145, 168, 4, MINT)
		box(x, 186, 168, 5, HENNA)
		for k in 6:
			var dx = x + k * 27 + 8
			box(dx, 155, 18, 23, PAPER if k % 3 else BRASS)
			dot(dx + 10, 173, 6, DARK[1])
	box(0, 198, 960, 14, INK)
	box(0, 196, 960, 3, MINT)
	for i in 5:
		var x = i * 252 - fposmod(scroll * .72, 252.)
		box(x + 10, 227, 243, 62, SKY[1])
		for j in 5:
			box(x + j * 49 + 21, 238, 33, 48, GLOW[1])
			box(x + j * 49 + 24, 242, 26, 6, MINT)
		glass.draw_arc(Vector2(x + 126, 339), 126, PI, TAU, 28, INK, 17., true)
		glass.draw_arc(Vector2(x + 126, 339), 119, PI, TAU, 28, CYAN, 2., true)
		box(x - 14, 200, 28, 98, INK)
		box(x - 9, 212, 3, 84, CYAN)
		for j in 5:
			dot(x, 218 + j * 16, 3., BRASS)
		if (i + floori(scroll * .72 / 252)) % 2 == 0:
			box(x + 29, 226, 194, 34, INK)
			label(x + 126, 251, "ESTACIÓN", 23, MINT)
		else:
			dot(x + 126, 243, 31, INK)
			dot(x + 126, 243, 25, PAPER)
			line(x + 126, 243, x + 115, 232, PLUM, 4.)
			line(x + 126, 243, x + 139, 241, HENNA, 3.)


func _foundry(scroll, time):
	for i in 7:
		var x = i * 168 - fposmod(scroll * .5, 168.)
		var top = 128 + (i + floori(scroll * .5 / 168.)) % 3 * 27
		box(x + 32, top, 32, 153, INK)
		box(x + 26, top, 44, 13, DARK[2])
		line(x + 40, top + 15, x + 40, 239, HENNA, 3.)
		for j in 4:
			var q = fposmod(time * .55 + j * .25, 1.)
			dot(x + 48 + q * 42, top - 6 - q * 76, 15 + 17 * q, Color(INK, .46 * (1. - q)))
		poly([x, 229, x + 166, 175, x + 168, 294, x, 294], DARK[2])
		box(x + 18, 234, 121, 46, HENNA)
		for j in 5:
			box(x + 24 + 23 * j, 245, 16, 35, BRASS)
		var spin = time * (-.52 if i % 2 else .52)
		rays(x + 14, 248, 14, 52, 41, INK, spin)
		dot(x + 14, 248, 33, PLUM)
		for j in 3:
			var v = Vector2.from_angle(j * PI / 3 + spin) * 34.
			line(x + 14 - v.x, 248 - v.y, x + 14 + v.x, 248 + v.y, INK, 8.)
		dot(x + 14, 248, 11, BRASS)
		dot(x + 14, 248, 6, INK)


func _festival(scroll, time):
	# A continuous scalloped cord of punched paper. The foreground silk
	# catches the counterlight, leaving the sky visible through each cut.
	for i in 21:
		var n = i + floori(scroll * .8 / 52.)
		var x = i * 52 - fposmod(scroll * .8, 52.)
		var a = n * PI / 7.
		var y = 79 + 26 * sin(a)
		var next = 79 + 26 * sin(a + PI / 7.)
		var tint = BANNERS[n % 4]
		line(x, y, x + 52, next, INK, 3.)
		dot(x, y, 6, Color(tint, .28))
		dot(x, y, 2.8, PAPER)
		plane(Transform2D.IDENTITY, x + 26, (y + next) * .5, atan2(next - y, 52),
			1., .8 + sin(time * 3 + a) * .12)
		poly([-19, 1, 19, 1, 19, 27, 14, 23, 7, 29, 0, 24,
			-7, 29, -14, 23, -19, 27], tint)
		rays(0, 13, 6, 9., 4., SKY[0], a)
		dot(0, 13, 2.4, PAPER)
		for side in [-13, 13]:
			box(side - 1, 6, 3, 13, SKY[0])
		glass.draw_set_transform_matrix(Transform2D.IDENTITY)


func _street(zone, scroll):
	box(0, 287, 960, 253, ROAD[zone])
	box(0, 284, 960, 19, INK)
	line(0, 286, 960, 286, GLOW[zone], 3.)
	for j in 24:
		box(j * 46 - fposmod(scroll, 46.), 292, 31, 6, BRASS if j % 2 else PAPER)
	for i in range(-8, 9):
		var v = i * 92 - fposmod(scroll, 92.)
		line(480 + v, 304, 480 + v * 1.65, 540, DARK[zone], 2.)
		line(480 + v + 3, 304, 480 + v * 1.65 + 3, 540, Color(PAPER, .1))
	for j in [310, 332, 361, 399, 450, 515]:
		line(0, j, 960, j, DARK[zone], 3.)
		line(0, j + 2, 960, j + 2, Color(PAPER, .14))
	for i in 60:
		var x = fposmod(i * 193. - scroll, 1100.) - 65
		var y = 315 + (i * 89) % 190
		line(x, y, x + 8 + (i * 7) % 46, y, Color(BANNERS[i % 4], .21), 2.)
	box(0, 518, 960, 22, INK)
	line(0, 518, 960, 518, BRASS, 3.)


func _payroll(s, time):
	# A getaway tram on the rear track. Roll it back into view as the
	# next arena approaches so the job never disappears between handoffs.
	var x = 785.
	if not s.go or s.tick < escaped:
		escaped = -1
	if s.go:
		if escaped < 0:
			escaped = s.tick
		var remaining = (s.wave + 1) * 1260. - s.camera
		x += minf(pow((s.tick - escaped) * .7, 2.), remaining * 1.2)
	if x > 1090:
		return
	var car = plane(Transform2D.IDENTITY, x, 271 + sin(time * 10.) * 1.6)
	for side in [-1, 1]:
		dot(side * 53, 6, 18, INK)
		dot(side * 53, 6, 13, HENNA)
		rays(side * 53, 6, 6, 12., 3., BRASS, time * (12. if s.go else 1.))
		dot(side * 53, 6, 5, PAPER)
	poly([-88, -74, 68, -74, 81, -12, 81, -2, -83, -2], INK, 3., BRASS)
	box(-80, -68, 90, 59, HENNA)
	box(-75, -63, 80, 49, PLUM)
	box(-95, -79, 179, 9, INK)
	line(-94, -79, 80, -79, BRASS, 3.)
	poly([16, -68, 61, -68, 67, -31, 16, -31], MINT)
	box(35, -68, 5, 37, INK)
	dot(57, -45, 10, INK)
	box(40, -57, 28, 4, INK)
	dot(63, -46, 3, CORAL)
	box(15, -25, 62, 9, HENNA)
	dot(79, -20, 9, INK)
	dot(79, -20, 6, LIME)
	poly([87, -23, 209, -48, 209, -4, 87, -16], Color(LIME, .24))
	label(-36, -43, "PAY", 19, BRASS)
	label(-36, -22, "ROLL", 19, PAPER)
	for i in 4:
		var life = fposmod(time * 1.2 + i * .25, 1.)
		plane(car, -92 - life * 91, -40 + life * 44 - sin(life * TAU) * 18, -life * TAU)
		box(-10, -6, 20, 12, Color(PAPER, 1. - life))
		line(-9, -5, 0, 1, Color(HENNA, 1. - life))
		line(0, 1, 9, -5, Color(HENNA, 1. - life))
	glass.draw_set_transform_matrix(Transform2D.IDENTITY)


func _underfoot(actor, x):
	var scale = 1.7 if actor.kind == "boss" else 1.
	plane(Transform2D.IDENTITY, x, actor.y, 0., scale, .21 * scale)
	dot(0, 0, 35 - minf(actor.z * .1, 16.), Color(INK, .68))
	glass.draw_set_transform_matrix(Transform2D.IDENTITY)
	if actor.pose != "charge":
		return
	var length = 88.
	var depth = 32.
	var center = x + actor.face * 33.
	if actor.move == "slam":
		center = x
		length = 165. if actor.kind == "boss" else 124.
		depth = 65.
	elif actor.move == "rush":
		length = 192.
		center = x + actor.face * 167.
	else:
		length = 55.
	# Ghost the wind-up on the boards before a committed swing.
	box(center - length, actor.y - depth, 2 * length, 2 * depth, Color(CORAL, .15))
	for side in [-1, 1]:
		var y = actor.y + side * depth
		line(center - length, y, center + length, y, CORAL, 2.)
		line(center - length, y, center - length, y - side * 10., CORAL, 3.)
		line(center + length, y, center + length, y - side * 10., CORAL, 3.)


func _loot(item, x):
	var y = item.y - item.z
	line(x - 12, item.y, x + 12, item.y, PLUM, 5.)
	if item.kind == "food":
		plane(Transform2D.IDENTITY, x, y - 6, -.28)
		poly([-16, -3, -13, -10, -4, -14, 6, -14, 14, -9, 17, 4, -16, 4], BRASS, 3.)
		line(-15, -2, 13, -2, HENNA, 4.)
		line(-17, 2, 16, 1, MINT, 4.)
		box(-16, 4, 32, 5, BRASS)
		box(15, -25, 5, 15, PAPER)
		box(10, -20, 15, 5, PAPER)
	else:
		var squish = .3 + .7 * absf(cos(item.age * .18))
		plane(Transform2D.IDENTITY, x, y - 4, 0., squish, 1.)
		dot(0, 0, 14, INK)
		dot(0, 0, 12, BRASS)
		dot(0, 0, 9, HENNA)
		rays(0, 0, 5, 8., 4., LIME, -.31)
	glass.draw_set_transform_matrix(Transform2D.IDENTITY)


func _print_hit(e, x):
	var t = e.age / float(e.life)
	var y = e.y - e.z
	var glow = Color(PAPER, 1. - t)
	match e.kind:
		"big", "hit", "ko", "star":
			var r = 52. if e.kind in ["big", "ko"] else 32.
			rays(x, y, 10, r * (1. - t * .65), 12. * (1. - t), Color(CORAL, 1. - t), t)
			rays(x, y, 7, r * .72 * (1. - t), r * .21 * (1. - t), glow, -t)
			for i in 6:
				var ray = Vector2.from_angle(i * TAU / 6. + x)
				var p = Vector2(x, y) + ray * (12. + r * t)
				glass.draw_line(p, p + ray * (1. - t) * 14., glow, 3., true)
			if e.kind == "ko":
				label(x + 2, y - 24 - 30 * t, "¡KO!", 27, INK)
				label(x, y - 27 - 30 * t, "¡KO!", 27, LIME)
		"speed":
			for i in 4:
				var u = x - e.face * (i % 2 * 15 + 8)
				line(u, y, u - e.face * (55. + t * 55.), y, glow, 3.)
				y += 7.
		"ring":
			plane(Transform2D.IDENTITY, x, y, 0., 1., .4)
			ring(0, 0, 19. + 146. * t, glow, 9. - 8. * t)
			glass.draw_set_transform_matrix(Transform2D.IDENTITY)
		"heal", "rescue", "coin":
			var words = {"coin": "+50", "heal": "HEAL", "rescue": "¡VIVA!"}[e.kind]
			label(x + 2, y - 22 - t * 29, words, 22, INK)
			label(x, y - 24 - t * 29, words, 22, LIME)


func _procession(s, time):
	var crowd = s.foes.duplicate()
	for h in s.heroes:
		if s.mask & (1 << h.id):
			crowd.append(h)
	crowd.sort_custom(func(a, b): return a.y < b.y if a.y != b.y else a.id > b.id)
	for actor in crowd:
		_underfoot(actor, actor.x - s.camera)
	for item in s.drops:
		if absf(item.x - s.camera - 480.) <= 510.:
			_loot(item, item.x - s.camera)
	for actor in crowd:
		_figure(actor, actor.id if actor.id < 4 else -1, actor.x - s.camera, time)
	for e in s.effects:
		_print_hit(e, e.x - s.camera)


func _portrait(h, playing, x, time):
	var i = h.id
	var accent = DYES[i] if playing else Color("917579")
	var width = 178
	box(x, 8, width, 56, INK)
	box(x, 8, width, 3, accent)
	box(x, 61, width, 3, accent)
	if playing:
		plane(Transform2D.IDENTITY, x + 25, 38, 0., .89, .89)
		mask_at(i, h.flash > 0)
		glass.draw_set_transform_matrix(Transform2D.IDENTITY)
		label(x + 109, 30, "%d  %s" % [i + 1, TITLES[i]], 19, accent, 137.)
		box(x + 51, 36, 117, 10, Color("562d47"))
		box(x + 51, 36, 117. * h.hp / h.max_hp, 10, PAPER if h.hp else CORAL)
		box(x + 51, 49, 117, 6, Color("443451"))
		box(x + 51, 49, 117. * h.meter / 100., 6, accent)
		for j in range(1, 4):
			line(x + 51 + j * 29, 35, x + 51 + j * 29, 46, INK, 2.)
		if h.meter == 100:
			rays(x + 163, 52, 4, 7 + 1.5 * sin(time * 8.), 3., PAPER)
		if not h.hp:
			label(x + 107, 46, "DOWN", 13, PAPER)
	else:
		label(x + width * .5, 33, "%d  %s" % [i + 1, TITLES[i]], 18, accent)
		label(x + width * .5, 52, "OPEN", 14, PAPER, 120., true)


func _score(s, time):
	box(0, 0, 960, 69, INK)
	for h in s.heroes:
		var x = [10, 195, 587, 772][h.id]
		_portrait(h, s.mask & (1 << h.id), x, time)
	label(480, 20, "%02d   %s" % [s.wave + 1, NAMES[s.zone]], 17, MINT, 204.)
	label(480, 43, "%07d" % s.score, 24, PAPER)
	if s.chain >= 2:
		label(480, 61, "%d HITS" % s.chain, 17, BRASS)
	else:
		label(480, 61, "LIVES   %d" % s.lives, 15, BRASS)
	if s.go:
		var x = 848 + 6 * sin(time * 8.)
		plane(Transform2D.IDENTITY, x, 145)
		poly([-69, -21, 21, -21, 21, -35, 77, 0, 21, 35, 21, 21, -69, 21], LIME, 5.)
		label(-12, 12, "GO!", 33, INK, 109.)
		glass.draw_set_transform_matrix(Transform2D.IDENTITY)


func _marquee(s, time):
	var start = s.phase == "title"
	var victory = s.phase == "won"
	var headline = "¡RELEVO!" if start else ("¡VICTORIA!" if victory else "¡SE ACABÓ!")
	var sub = "THE RUNAWAY PAYROLL" if start else "PAYROLL RECOVERED" if victory else "FINAL BELL"
	var color = BRASS if start else MINT if victory else CORAL
	var center = 164 if start else 194
	plane(Transform2D.IDENTITY, 480, center, -.045)
	# Painted dovetail, riveted double border, four portraits and marquee bulbs.
	for side in [-1., 1.]:
		poly([side * 221, -1, side * 405, -25, side * 378, 13,
			side * 414, 47, side * 221, 58], HENNA, 5.)
		line(side * 323, 34, side * 386, 32, BRASS, 2.)
		for j in 3:
			line(side * 316, -18 - 5 * j, side * (357 + j * 19), -70 + j * 15, color, 6.)
	poly([-314, -55, -191, -74, 0, -93, 191, -74, 314, -55, 306, 47,
		121, 72, -121, 72, -306, 47], INK, 6., color)
	line(-292, 45, -148, 60, MINT, 2.)
	line(292, 45, 148, 60, MINT, 2.)
	for i in 23:
		var x = (i - 11) * 26
		dot(x, -79 + absf(x) * .112, 3.5, PAPER if (int(time * 4) + i) % 4 else HENNA)
	var px = 99 if start else 79
	for i in range(6, 0, -1):
		label(i, 25 + i, headline, px, HENNA, 608.)
	label(0, 25, headline, px, PAPER, 608.)
	label(0, 56, sub, 23, color, 430.)
	glass.draw_set_transform_matrix(Transform2D.IDENTITY)
	if start:
		for i in 4:
			var x = (62 if i < 2 else 806) + (i % 2) * 92
			plane(Transform2D.IDENTITY, x, 83 + 4 * sin(time * 5. + i), .12, 1.45, 1.45)
			dot(0, 0, 27, INK)
			ring(0, 0, 26, DYES[i], 2.)
			mask_at(i)
		glass.draw_set_transform_matrix(Transform2D.IDENTITY)
	else:
		box(320, center + 88, 320, 34, INK)
		label(480, center + 113, "SCORE   %07d" % s.score, 22, color)


func paint(c: Control, s: Dictionary) -> void:
	glass = c
	var time = s.tick / 30.
	var scroll = s.camera
	var zone = s.zone
	_horizon(zone, scroll, time)
	match zone:
		0:
			_market(scroll, time)
		1:
			_station(scroll, time)
		2:
			_foundry(scroll, time)
	_festival(scroll, time)
	_street(zone, scroll)
	_payroll(s, time)
	_procession(s, time)
	if s.phase == "play":
		_score(s, time)
	else:
		_marquee(s, time)
	glass.draw_set_transform_matrix(Transform2D.IDENTITY)
	glass = null
