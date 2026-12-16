extends Control
## Local cut-paper theatre. Characters, negative and gloved hands occupy separate planes.
const INK = Color("101522")
const SLATE = Color("213344")
const JADE = Color("377e7c")
const BONE = Color("f5e9cd")
const BRASS = Color("ecae65")
const ROSE = Color("cb594e")
const PEARL = Color("fff8e6")
const MINT = Color("92cfbd")
const FONT = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const Car = preload("res://showcase/v4/negative_car.gd")
const Acts = preload("res://showcase/v4/negative_tableaux.gd")
var car_art = Car.new()
var tableaux = Acts.new()
var origin = Vector2.ZERO
var unit = 1.
var still = false
var texture
var outfit = []
var composition = 0
var early = false
var winking = false
var talking = false


func plane(x = 0., y = 0., mag = 1., angle = 0.):
	draw_set_transform(origin + Vector2(x, y) * unit, angle, Vector2.ONE * mag * unit)


func box(x, y, w, h, color):
	draw_rect(Rect2(x, y, w, h), color)


func line(x1, y1, x2, y2, color, width = 2.):
	draw_line(Vector2(x1, y1), Vector2(x2, y2), color, width, true)


func oval(x, y, rx, ry, color):
	# Iris and belt details scale up from zero. The first fraction of a
	# pixel can collapse into coincident vertices at the far window.
	if rx < .5 or ry < .5:
		return
	var pts = PackedVector2Array()
	var count = clampi(int(maxf(rx, ry) * .36), 14, 64)
	for i in count:
		var a = TAU * i / count
		pts.push_back(Vector2(x + cos(a) * rx, y + sin(a) * ry))
	draw_colored_polygon(pts, color)


func poly(pts, color):
	draw_colored_polygon(PackedVector2Array(pts), color)


func type_at(x, y, words, px, color):
	draw_string(
		FONT, Vector2(x - 800, y), str(words), HORIZONTAL_ALIGNMENT_CENTER, 1600, int(px), color
	)


func arch(x, y, r, c, w):
	draw_arc(Vector2(x, y), r, PI, TAU, 48, c, w, true)


func rim(x, y, w, h, c, d = 2.):
	draw_rect(Rect2(x, y, w, h), c, false, d, true)


func ring(x, y, r, c, w = 2.):
	draw_arc(Vector2(x, y), r, 0., TAU, 48, c, w, true)


func rivet(x, y, r = 6.):
	draw_circle(Vector2(x, y + 2), r + 2, INK)
	draw_circle(Vector2(x, y), r, BRASS)
	line(x - r * .6, y, x + r * .6, y, SLATE, 1.8)


func waves(t):
	box(0, 458, 1280, 264, INK)
	for i in 104:
		var y = 462 + posmod(i * 41, 230)
		var x = posmod(i * 137, 1300) - 12 + sin(t * 1.6 + i) * 9
		var length = 9 + posmod(i * 31, 48)
		line(x, y, x + length, y, (JADE if i % 7 else BRASS) * Color(1, 1, 1, .42), 2 + i % 3)


func concourse(t):
	box(0, 0, 1280, 720, SLATE)
	for j in range(-1, 6):
		var x = j * 276 - fposmod(t * 12, 276)
		box(x, 176, 252, 300, INK)
		oval(x + 126, 172, 126, 126, INK)
		arch(x + 126, 172, 122, BRASS, 5)
		arch(x + 126, 172, 109, JADE, 13)
		for i in 11:
			var a = PI + i * PI / 10.
			line(
				x + 126 + cos(a) * 90,
				172 + sin(a) * 90,
				x + 126 + cos(a) * 115,
				172 + sin(a) * 115,
				BRASS
			)
		for i in 6:
			for k in 8:
				var u = x + 14 + i * 38
				var v = 180 + k * 32
				box(u, v, 35, 29, JADE if (i + k) % 3 else SLATE)
				box(u + 3, v + 2, 30, 18, SLATE if (3 * i + k) % 5 else INK)
				box(u + 13, v + 11, 10, 5, BRASS)
		for h in [166, 177, 439, 452]:
			box(x - 10, h, 272, 4, BRASS)
		line(x + 126, 0, x + 126, 101, INK, 4)
		oval(x + 126, 118, 52, 52, Color("efb15611"))
		oval(x + 126, 118, 30, 30, Color("efb15624"))
		oval(x + 126, 118, 12, 19, PEARL)
		box(x + 104, 100, 44, 7, BRASS)
	waves(t)


func gloves(x, y, s, side, grip):
	# Hose, rolled cuff, thumb on the inside, three overlapping finger pads.
	var end_x = x + side * s * 85
	line(end_x, maxf(740., y + 255 * s), x, y + 16 * s, INK, 56 * s)
	for outline in [true, false]:
		var c = INK if outline else BONE
		var d = (4 if outline else 0) * s
		oval(x + 5 * s * side, y + 35 * s, 43 * s + d, 14 * s + d, c)
		oval(x, y, 41 * s + d, 44 * s + d, c)
	for i in 3:
		var f = x + (i - 1) * side * s * (23 + 10 * (1 - grip))
		var h = y - s * (31 + (i % 2) * 10 + (1 - grip) * 29)
		line(x + side * (i - 1) * 17 * s, y - 9 * s, f, h, INK, 32 * s)
		oval(f, h, 16 * s, 17 * s, INK)
		line(x + side * (i - 1) * 17 * s, y - 8 * s, f, h, BONE, 25 * s)
		oval(f, h, 12.5 * s, 13.5 * s, BONE)
	oval(x - side * 36 * s, y - 3 * s, 19 * s, 24 * s, INK)
	oval(x - side * 35 * s, y - 2 * s, 16 * s, 21 * s, BONE)
	for i in range(-1, 2):
		line(x + 14 * s * i, y, x + (14 * i + 3 * side) * s, y + 15 * s, INK, 3 * s)


func wheel(x, y, phase):
	oval(x, y + 6, 57, 57, INK)
	ring(x, y, 46, BRASS, 12)
	ring(x, y, 53, BONE)
	for i in 6:
		var a = i * TAU / 6 + phase
		line(x, y, x + 42 * cos(a), y + 42 * sin(a), BRASS, 7)
	rivet(x, y, 16)


func reflection(t, stamp, look):
	concourse(t)
	var dip = 0. if still else 365. * (1. - smoothstep(0., 1.8, t))
	for i in range(6):
		var n = 203 + i * 44
		line(n, 0, n, 447 - dip, INK, 4)
		line(1280 - n, 0, 1280 - n, 447 - dip, INK, 4)
	plane(0, -dip)
	box(376, 70, 528, 442, INK)
	rim(388, 81, 504, 417, BRASS, 5.)
	rim(397, 90, 486, 398, JADE, 5.)
	oval(640, 282, 196, 202, BRASS)
	oval(640, 282, 189, 196, SLATE)
	oval(640, 282, 179, 188, JADE)
	oval(640, 307, 135, 139, MINT)
	for i in range(-1, 2):
		line(469 + i * 7, 260, 559 + i * 7, 125, Color("efe5c85b"), 3)
		line(716 + i * 7, 439, 813 + i * 7, 283, Color("efe5c85b"), 3)
	oval(640, 450, 96, 12, SLATE)
	draw_texture_rect(texture, Rect2(491, 81, 298, 383), false)
	box(447, 39, 386, 56, INK)
	rim(453, 45, 374, 44, BRASS)
	type_at(640, 77, "REMAIN AS PICTURED", 24, BONE)
	for side in [-1, 1]:
		for k in 9:
			oval(640 + 227 * side, 122 + k * 43, 7, 7, BRASS if k % 3 else PEARL)
		var x = 640 + side * 371
		var phase = outfit[0 if side < 0 else 3] * .45
		box(x - 108, 231, 216, 45, INK)
		rim(x - 106, 233, 212, 41, BRASS)
		type_at(x, 261, look[0 if side < 0 else 1], 18, BONE)
		wheel(x, 358, phase)
		gloves(x + side * 46, 388, .75, side, 1.)
	if stamp >= 0:
		plane(
			639,
			366 - dip,
			1. + (.35 * (1. - smoothstep(0., .25, stamp)) if not still else 0.),
			-.125
		)
		box(-153, -33, 306, 66, BONE)
		rim(-149, -29, 298, 58, ROSE, 4)
		type_at(0, 13, "PROVISIONAL", 35, ROSE)
	plane()


func bell_jar(t, x, y, s, talk):
	plane(x, y, s)
	line(0, -800, 0, -206, INK, 42)
	line(-8, -800, -8, -206, BRASS, 5)
	for i in range(-6, 7):
		var a = t * .65 + i * PI / 6.
		line(39 * cos(a), -212 + 39 * sin(a), 54 * cos(a), -212 + 54 * sin(a), BRASS, 14)
	oval(0, -212, 42, 42, INK)
	rivet(0, -212, 22)
	arch(0, -30, 162, MINT, 8)
	for i in [-162, 162]:
		line(i, -30, i, 174, MINT, 8)
	box(-161, -30, 322, 196, Color("9cdede29"))
	oval(0, -30, 162, 161, Color("9cdede20"))
	for i in range(-1, 2):
		var off = (1. - smoothstep(.05, .9, t)) * (i * 73 + 41) if not still else 0.
		var yy = i * 83
		box(-132, yy - 41, 264, 83, INK)
		box(-113 + off, yy - 39, 226, 79, [BONE, BRASS, PEARL][i + 1])
		for sign_ in [-1, 1]:
			for k in 5:
				box(sign_ * 123 - 4, yy - 31 + k * 14, 8, 8, BRASS)
	for side in [-1, 1]:
		var xx = side * 51
		var glance = -14. * smoothstep(7., 10., t) + 9. * smoothstep(14., 15., t)
		var lid = 1. - .93 * pow(maxf(0., cos(t * 1.8)), 80)
		oval(xx, -80, 37, 22 * lid, INK)
		oval(xx, -80, 34, 18 * lid, PEARL)
		oval(xx + glance, -81, 10, 16 * lid, INK)
		oval(xx + glance - 3, -84, 3, 4 * lid, BONE)
		line(xx - 30 * side, -111, xx + 31 * side, -103, INK, 7)
		line(xx - 22, -56, xx + 22, -57, ROSE, 2)
		oval(side * 81, 4, 17, 12, ROSE)
	oval(0, -8, 27, 28, INK)
	oval(0, -10, 24, 25, BONE)
	var late = 0. if still else (1. - smoothstep(3.4, 3.82, t)) * 350
	for side in [-1, 1]:
		oval(side * 37 + late, 27, 43, 12, INK)
		oval(side * 71 + late, 20, 11, 12, INK)
	var gap = 14. + (9. * sin(t * 23.) if talk else 0.)
	oval(0, 76, 66, 14 + gap, ROSE)
	oval(0, 76, 61, 11 + gap, INK)
	oval(0, 67, 54, gap * .65, PEARL)
	for j in 7:
		line((j - 3) * 14, 66, (j - 3) * 14, 67 + gap * .6, SLATE, 1.)
	for z in [141, 162, 184]:
		box(-187, z - 5, 374, 20, INK)
		box(-183, z - 2, 366, 11, BRASS)
	for z in range(-4, 5):
		rivet(z * 41, 165, 4)
	draw_arc(Vector2(0, -30), 149, 3.24, 4.13, 24, Color("fff8e6bf"), 6., true)
	line(-149, -27, -149, 114, Color("fff8e6af"), 5.)
	plane()


func company(t):
	concourse(t)
	var y = 289 if still else 286 - (1. - smoothstep(0., 1.95, t)) * 497 + 4 * sin(t)
	bell_jar(t, 640, y, 1., talking)
	for side in [-1, 1]:
		var x = 640 + side * 366
		box(x - 110, 230, 220, 89, INK)
		rim(x - 103, 237, 206, 75, BRASS)
		type_at(x, 283, "COMPANY" if side < 0 else "PERSONNEL", 24, BONE)
	line(0, 502, 1280, 502, INK, 34)
	line(0, 493, 1280, 493, BRASS, 9)


func skyline(t):
	for i in 18:
		var x = 71 * i
		var h = 86 + (69 * i) % 125
		box(x, 385 - h, 73, h + 32, SLATE)
		box(x + 9, 375 - h, 52, 10, SLATE)
		if i % 4 == 0:
			line(x + 31, 384 - h, x + 31, 319 - h, SLATE, 5)
		for j in 4:
			for k in range(1, int(h / 26.)):
				if (i * 17 + j + k * 5) % 9 < 4:
					box(x + 6 + j * 16, 385 - h + k * 24, 9, 14, BRASS)
	for i in 9:
		var x = fposmod(t * 93 + i * 189, 1600) - 190
		if x < 0 or x > 1098:
			continue
		box(x, 344, 182, 51, INK)
		for j in 8:
			box(x + 7 + j * 22, 351, 16, 24, PEARL if j % 3 else BRASS)
	box(0, 389, 1280, 19, INK)


func clerk(n, x, y, a):
	var suit = [SLATE, INK, JADE, ROSE, INK][n % 5]
	var face = [PEARL, BONE, BRASS][n % 3]
	var xx = x + a * 16
	var yy = y - 76
	for side in [-1, 1]:
		line(x + side * 13, y, x + side * 10, y + 57, INK, 10)
		oval(x + side * 17, y + 57, 16, 7, INK)
		line(x + side * 34, y - 39, x + side * 43, y + 5, INK, 12)
		oval(x + side * 44, y + 7, 10, 12, BONE)
	oval(x, y - 15, 38, 35, INK)
	oval(x, y - 17, 35, 34, suit)
	poly([Vector2(x - 16, y - 42), Vector2(x, y - 8), Vector2(x + 16, y - 42)], PEARL)
	oval(x, y - 31, 5, 8, ROSE)
	var r = 26 + (n % 3) * 4
	if n % 4 == 1:
		for j in [-1, 1]:
			oval(xx + j * 22, yy - 22, 13, 16, INK)
	if n % 4 == 2:
		for j in [-1, 1]:
			poly(
				[Vector2(xx + j * 30, yy), Vector2(xx + j * 31, yy - 49), Vector2(xx, yy - 19)], INK
			)
	oval(xx, yy, r + 3, 36, INK)
	oval(xx, yy + 2, r - 2, 31, face)
	for j in [-1, 1]:
		var q = xx + j * 10
		if n % 3 == 0:
			ring(q, yy - 4, 10, INK, 2.5)
		oval(q + a * 3, yy - 5, 3.4, 7, INK)
	oval(xx, yy + 5, 5, 4, INK)
	draw_arc(Vector2(xx, yy + 7), 12, .35, PI - .35, 14, INK, 3, true)
	if n % 4 == 3:
		box(xx - 19, yy - 48, 38, 22, INK)
		box(xx - 19, yy - 35, 38, 4, ROSE)
		box(xx - 34, yy - 29, 68, 5, INK)
	elif n % 4 == 0:
		oval(xx, yy - 30, 31, 10, INK)
		oval(xx + 9, yy - 26, 28, 4, JADE)


func group_photo(t, developed, framing, lean):
	# Five in back. Five on the bench. The bird has the last seat.
	box(0, 0, 1280, 720, JADE)
	for j in 7:
		oval(640, 250, 490 - j * 51, 246 - j * 23, [Color("427d78"), Color("49847e")][j % 2])
	oval(642, 263, 198, 198, BRASS)
	ring(642, 263, 212, BONE, 3)
	skyline(1. if developed else t * .24)
	if developed:
		box(0, 458, 1280, 262, INK)
	else:
		waves(t)
	box(87, 404, 1106, 128, INK)
	box(114, 400, 1052, 13, BRASS)
	for i in 9:
		box(165 + i * 117, 417, 8, 97, SLATE)
	if developed:
		# Only the selected doll is rendered here. No screen or camera capture.
		var px = 632. + framing * 20
		draw_texture_rect(texture, Rect2(px - 116, 66, 232, 290), false)
		line(px + 44, 150, px + 61, 201, INK, 13)
		for k in [0, 1]:
			oval(px + 43 + k * 18, 148 + 53 * k, 17, 10, INK)
		oval(px + 51, 179, 12, 14, PEARL)
	for i in 5:
		var x = [358, 465, 790, 896, 1002][i] - framing * 20
		clerk(i, x, 301, -lean + .07 * sin(t * 2 + i))
	box(220, 366, 840, 49, SLATE)
	box(220, 380, 840, 6, BRASS)
	for i in 5:
		clerk(i + 5, 408 + i * 125 - framing * 22, 427 - 4 * sin(i * 2 + t), lean * .9)
	var b = 1. if developed else smoothstep(1., 6., t)
	var bx = 293 - 83 * b + 58 * (1. - lean) - framing * 32
	car_art.bird(self, bx, 484, .55, t)
	oval(bx, 354, 57, 11, JADE)
	box(bx - 36, 338, 72, 11, INK)
	box(bx - 29, 339, 58, 6, MINT)
	var fall = 1. if developed else smoothstep(1.5, 6., t)
	var sx = bx + 51 if developed else bx + 48 + fall * 42
	var sy = 431. if developed else 369 + fall * 92
	box(sx - 26, sy - 22, 52, 49, INK)
	box(sx - 24, sy - 20, 48, 45, PEARL)
	oval(sx, sy, 11, 13, SLATE)
	oval(sx + 3, sy - 3, 7, 6, BONE)
	oval(sx + 5, sy - 4, 2, 2, INK)
	if not developed:
		line(29, 486, 294, 486, BRASS, 11)
		oval(sx + 45, 476, 32, 12, INK)


func finder(t, framing, age):
	var lean = 1. - smoothstep(5., 17., t)
	group_photo(t, false, framing, lean)
	var m = 155 + framing * 40
	for j in [0, 1]:
		var x = m + 970 * j
		box(0 if j == 0 else x, 0, m if j == 0 else 1280 - x, 720, Color("101522bf"))
		var side = 1 - j * 2
		for k in [0, 1]:
			var y = 83 + k * 426
			line(x, y, x + side * 74, y, BONE, 4)
			line(x, y, x, y + 41 * (1 - k * 2), BONE, 4)
		gloves(x - side * 25, 486, .85, -side, .86)
	rim(m, 83, 970, 426, BONE, 1.3)
	oval(640, 69, 59, 59, INK)
	ring(640, 69, 55, BRASS, 4)
	for i in 12:
		var v = Vector2.RIGHT.rotated(i * TAU / 12.)
		line(640 + 46 * v.x, 69 + 46 * v.y, 640 + 51 * v.x, 69 + 51 * v.y, BONE)
	line(640, 69, 680, 69, BONE, 3)
	line(640, 69, 667, 57, BONE, 5)
	type_at(640, 100, "2:15", 17, BRASS)
	if age >= 0:
		box(
			0,
			0,
			1280,
			720,
			Color(1., .89, .68, (.12 if still else .56) * (1. - smoothstep(0., .8, age)))
		)


func revisions(t, acted):
	box(0, 0, 1280, 720, INK)
	var slide = 0. if still else sin(t * .14) * 42
	for i in range(-1, 10):
		var x = i * 150 + slide
		for k in 4:
			var y = 122 * k - 24
			var height = sin(i * 132 + k * 436 + t) * 4
			box(x, y, 143, 115, SLATE)
			box(x + 7, y + 6, 129, 100, INK)
			box(x + 26, y + 14 + height, 88, 80, Color("807563"))
			oval(x + 70, y + 44 + height, 19, 22, SLATE)
			oval(x + 70, y + 83 + height, 32, 18, SLATE)
			box(x + 12, y + 70, 120, 34, Color("172a35"))
			rim(x + 46, y + 77, 50, 19, BRASS)
			line(x + 60, y + 87, x + 82, y + 87, BONE)
	waves(t)
	var reach = smoothstep(0., 1.3, acted)
	oval(576, 256, 239, 236, Color("f2ce8e14"))
	oval(576, 256, 210, 202, Color("f2ce8e16"))
	box(432, 91, 291, 339, INK)
	box(441, 100, 273, 319, Color("b59977"))
	box(458, 114, 239, 297, BONE)
	rim(468, 124, 219, 277, SLATE)
	type_at(578, 161, "REVISIONS", 21, SLATE)
	var tilt = sin(t * 3.1) * (1. - reach)
	var x = 568 + tilt * 38
	line(567, 373, x, 276, SLATE, 17)
	oval(x, 257, 37, 44, SLATE)
	oval(x, 257, 34, 41, BONE)
	for i in range(-1, 3):
		var f = x + i * 18 - 9
		var h = 195 + absf(i - .5) * 9 + tilt * (i * 5 - 2)
		line(x + i * 12 - 6, 250, f, h, SLATE, 19)
		oval(f, h, 9.6, 10, SLATE)
		line(x + i * 12 - 6, 250, f, h, BONE, 15)
		oval(f, h, 7.4, 8, BONE)
	box(413, 355, 324, 84, SLATE)
	rim(420, 362, 310, 70, BRASS)
	type_at(576, 408, "UNCLAIMED", 26, BRASS)
	bell_jar(t + 9, 1089, 177, .58, talking)
	if acted >= 0:
		gloves(783 - 186 * reach, 561 - 294 * reach, .92, 1, 0.)
		if reach > .91:
			oval(574, 261, 53, 63, Color("d1895a2b"))


func print_at(x, y, s, angle = 0.):
	plane(x, y, s, angle)
	box(-12, -12, 1304, 748, INK)
	box(-6, -6, 1292, 736, PEARL)
	# Keep the print below its hand-cut corners.
	group_photo(5., true, composition, 1. if early else 0.)
	box(0, 514, 1280, 210, PEARL)
	rim(8, 8, 1264, 496, BONE, 12)
	type_at(640, 593, "PHOTO SUPPLIES     •     VANTRY ARCADE", 42, SLATE)
	line(176, 625, 1104, 625, ROSE, 3)
	type_at(640, 679, "QUEENS      /      NEGATIVE 215", 30, ROSE)
	rim(0, 0, 1280, 724, INK, 7)
	plane()


func collection(t, phone, answered):
	box(0, 0, 1280, 720, Color("924545"))
	for i in range(7):
		oval(640, 417, 770 - 86 * i, 628 - 65 * i, Color("efc18021"))
	oval(640, 393, 221, 221, BONE)
	skyline(t * .3)
	waves(t)
	if not phone:
		var shift = 0. if still else smoothstep(2., 11., t) * 980
		line(0, 40, 1280, 40, SLATE, 9.)
		box(728 + shift, 46, 380, 82, INK)
		for i in 14:
			for y in [53, 115]:
				box(733 + i * 27 + shift, y, 11, 7, BONE)
			oval(744 + i * 26 + shift, 93, 9, 13, MINT)
			box(734 + i * 26 + shift, 99, 20, 12, JADE)
		for i in [778, 1064]:
			box(i + shift, 17, 30, 52, BRASS)
			rivet(i + shift + 15, 40, 8)
	var pos = 0. if still or phone else 450. * (1. - smoothstep(0., 3., t))
	var x = 148 if phone else 275
	var y = 133 + pos
	print_at(x, y, .57, .016)
	gloves(x + 32, y + 343, 1., -1, .86)
	if not phone:
		gloves(x + 717, y + 345, 1., 1, .9)
	if phone:
		var h = 0. if answered < 0 else smoothstep(0., 1., answered)
		var fy = 368 - 180 * h + (sin(t * 28) * 3 if h == 0 and not still else 0.)
		box(945, 380, 260, 141, INK)
		rim(953, 388, 244, 125, BRASS, 4)
		for i in range(11):
			ring(1126 + 9 * sin(i), int(lerpf(fy + 46, 441, i * .1)), 9, SLATE, 5)
		line(996, fy, 1158, fy, INK, 32)
		for xx in [999, 1155]:
			oval(xx, fy + 12, 34, 36, INK)
			oval(xx, fy + 40, 44, 12, INK)
			oval(xx, fy + 47, 41, 7, BRASS)
		gloves(1076, fy + 28, .74, 1, 1.)


func proscenium(t, m):
	# The mouldings on the carriage become the gunwale as the scenery lifts.
	if m and t < 1.4 and not still:
		var top = -693 * smoothstep(0., 1.4, t)
		plane(0., top)
		car_art.paint(self, 31., 20., 1.)
		box(0, 685, 1280, 35, INK)
		box(0, 688, 1280, 7, BRASS)
		plane()
	var lift = 0. if still else 3. * sin(t * 2.)
	for side in [-1, 1]:
		var x = 640 + side * 470
		line(x, 531 + lift, x + side * 99, 780, SLATE, 28)
		line(x, 531 + lift, x + side * 99, 780, BRASS, 4)
		for i in range(7):
			rivet(x + side * 14 * i, 541 + lift + 36 * i, 5)
	line(0, 542 + lift, 1280, 542 + lift, INK, 27)
	line(0, 538 + lift, 1280, 538 + lift, BRASS, 7)
	line(0, 550 + lift, 1280, 550 + lift, JADE, 3)
	# A familiar clasp at the end of the leather strap.
	var ax = 93
	arch(ax, 572 + lift, 42, INK, 16)
	arch(ax, 572 + lift, 42, BRASS, 5)
	box(6, 565 + lift, 175, 140, INK)
	box(13, 571 + lift, 161, 128, Color("914429"))
	for j in 5:
		for k in 3:
			oval(28 + j * 32, 592 + lift + k * 42, 14, 18, SLATE)
			oval(28 + j * 32, 592 + lift + k * 42, 8, 12, BRASS if (j + k) % 2 else JADE)
	line(16, 580 + lift, 172, 580 + lift, BRASS, 5)
	rivet(ax, 580 + lift, 14)


func fly_loft(age):
	var a = smoothstep(.04, .6, age)
	if a <= .01 or still:
		return
	var top = -286 * (1. - a)
	box(0, top, 1280, 268, SLATE)
	for i in range(11):
		var x = 60 + 116 * i
		line(x, top, x - 40, top + 271, INK, 4)
		line(x + 25, top, x + 25, top + 280, BONE, 1.1)
		oval(x, top + 49, 14, 14, INK)
		rivet(x, top + 49)
		oval(x, top + 151, 22, 25, INK)
		oval(x, top + 174, 38, 49, INK)
		oval(x - 7, top + 147, 4, 7, PEARL)
		oval(x + 4, top + 147, 4, 7, PEARL)
		var raised = top + 108 + sin(3 * age + i) * 8.
		line(x + 20, top + 175, x + 25, raised, INK, 13)
		oval(x + 25, raised, 10, 13, BONE)
	box(0, top + 203, 1280, 65, INK)
	line(0, top + 260, 1280, top + 260, BRASS, 3)


func passing_title(t):
	var pos = (
		0. if still else 1390 * (1. - smoothstep(.4, 2.65, t)) - 1480 * smoothstep(7.5, 9.5, t)
	)
	plane(pos, 0.)
	var left = 246
	var title = "PLEASE STAY ON THE LINE"
	box(left - 23, 95, 842, 98, INK)
	rim(left - 18, 100, 832, 88, BRASS)
	for i in title.length():
		var x = left + i * 35
		var light = BRASS if i % 5 == 3 else BONE
		box(x, 114, 32, 55, light)
		type_at(x + 16, 151, title[i], 24, INK)
	for i in range(5):
		var x = left + 25 + i * 186
		oval(x, 196, 14, 14, INK)
		rivet(x, 196)
	line(0, 210, 1280, 210, INK, 5)
	plane()
