extends RefCounted
## Printed silhouettes and jointed poses. All coordinates are local to the
## paper doll's planted foot until the scene painter restores the glass.
const FACE = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const INK = Color("120e26")
const PLUM = Color("371934")
const PAPER = Color("fff1c8")
const BRASS = Color("ffbb54")
const HENNA = Color("cf4d37")
const CORAL = Color("ff6b57")
const MINT = Color("71f8d4")
const CYAN = Color("6acbff")
const LIME = Color("f9fc87")
const DYES = [Color("fc415e"), Color("0fe2b3"), Color("ffc341"), CYAN]
const SHADES = [Color("97193f"), Color("106567"), Color("bd532b"), Color("4e3791")]
const TITLES = ["COLIBRÍ", "JAGUAR", "SOL", "LUNA"]
var glass: Control


func plane(parent, x, y, rotation = 0., sx = 1., sy = 1.):
	var basis = Transform2D(rotation, Vector2(sx, sy), 0., Vector2(x, y))
	var transform = parent * basis
	glass.draw_set_transform_matrix(transform)
	return transform


func box(x, y, w, h, color):
	glass.draw_rect(Rect2(x, y, w, h), color)


func line(x, y, u, v, tint, width = 2.):
	glass.draw_line(Vector2(x, y), Vector2(u, v), tint, width, true)


func dot(x, y, r, tint):
	glass.draw_circle(Vector2(x, y), r, tint, true, -1., true)


func ring(x, y, r, tint, width):
	glass.draw_arc(Vector2(x, y), r, 0., TAU, 36, tint, width, true)


func poly(points, tint, width = 0., edge = INK):
	var path = PackedVector2Array()
	for i in range(0, points.size(), 2):
		path.append(Vector2(points[i], points[i + 1]))
	glass.draw_colored_polygon(path, tint)
	if width > 0.:
		path.append(path[0])
		glass.draw_polyline(path, edge, width, true)


func label(x, y, caption, px, color, w = 300., plain = false):
	var font = ThemeDB.fallback_font if plain else FACE
	glass.draw_string(font, Vector2(x - w * .5, y), str(caption),
		HORIZONTAL_ALIGNMENT_CENTER, w, px, color)


func rays(x, y, tips, r, inner, col, rotation = 0.):
	var points = PackedVector2Array()
	for i in tips * 2:
		var a = rotation + i * PI / tips
		points.append(Vector2(x, y) + Vector2.from_angle(a) * (r if i % 2 == 0 else inner))
	glass.draw_colored_polygon(points, col)


func _headdress(slot, dye, shade):
	match slot:
		0: # Winged courier
			poly([-10, 4, -25, 0, -21, -4, -33, -12, -24, -11, -32, -22,
				-17, -16, -10, -9], dye, 2.5)
			poly([-27, -17, -12, -9, -15, -4], BRASS)
			poly([-12, -12, -18, -29, 4, -15], PAPER, 2.)
		1: # Porter
			for side in [-1, 1]:
				dot(side * 13, -13, 9, INK)
				dot(side * 13, -13, 6, dye)
				dot(side * 13, -13, 3, shade)
		2: # Foundryman
			rays(0, -2, 12, 28, 18, INK, PI / 12.)
			rays(0, -2, 12, 24, 15, dye, PI / 12.)
		3: # Night usher
			dot(-11, -17, 10, INK)
			dot(-11, -17, 7, shade)
			glass.draw_arc(Vector2(0, -3), 19, 2.1, 5.65, 25, PAPER, 5., true)
			rays(-20, 2, 4, 7, 2, BRASS)


func mask_at(slot, flash = false):
	var dye = PAPER if flash else DYES[slot]
	var shade = SHADES[slot]
	_headdress(slot, dye, shade)
	dot(0, -1, 18, INK)
	dot(0, -1, 15.5, shade)
	dot(3, -2, 13.8, dye)
	poly([-10, 5, 12, 2, 13, 10, 7, 16, -2, 15, -8, 11], shade, 2.)
	poly([-10, -11, 4, -7, 15, -12, 16, -3, 6, 4, -6, 2], PAPER)
	poly([-12, -7, 5, -4, 16, -9, 14, -1, 8, 5, -7, 3], INK)
	poly([-6, -3, 3, -1, 0, 1, -5, 0], PAPER)
	poly([9, -2, 15, -6, 12, -1, 9, 0], PAPER)
	poly([0, 8, 11, 6, 9, 10, 3, 11], INK)
	line(3, 9, 9, 8, PAPER, 1.5)
	match slot:
		0:
			poly([5, -8, 11, 2, 6, 7, 2, 2], BRASS)
			line(-12, -9, -5, -3, dye)
		1:
			for p in [Vector2(-8, -10), Vector2(-3, -12), Vector2(9, -12), Vector2(-11, 4)]:
				dot(p.x, p.y, 2, INK)
			line(4, 6, 6, 9, PAPER)
			line(9, 5, 10, 8, PAPER)
			poly([2, 2, 10, 1, 7, 5], INK)
		2:
			rays(4, -10, 6, 6, 3, HENNA)
			dot(4, -10, 2, PAPER)
			line(1, 2, -6, 9, PAPER)
		3:
			dot(3, -10, 5, PAPER)
			dot(5, -12, 4, dye)
			rays(-7, 4, 4, 4, 1, PAPER)


func _punch_clock(boss, blink, age):
	var color = PAPER if blink else BRASS
	if boss:
		for i in 12:
			var a = i * PI / 6.
			line(18 * cos(a), 18 * sin(a), 23 * cos(a), 23 * sin(a), INK, 9.)
			line(18 * cos(a), 18 * sin(a), 22 * cos(a), 22 * sin(a), HENNA, 5.)
		dot(0, 0, 21, INK)
		dot(0, 0, 19, color)
		dot(0, 0, 16, PLUM)
		dot(0, 0, 14, PAPER)
		for i in 12:
			var a = i * PI / 6.
			dot(12 * cos(a), 12 * sin(a), 1., PLUM)
		line(0, 0, -7, -8, INK, 3.)
		var hand = Vector2.from_angle(-.6 + age * .05) * 11.
		line(0, 0, hand.x, hand.y, INK)
		dot(0, 0, 2., HENNA)
		poly([-10, 0, -3, 3, -6, 5], INK)
		poly([5, 2, 11, -1, 9, 4], INK)
		line(-6, 8, 5, 7, HENNA, 3.)
	else:
		poly([-14, -15, 14, -12, 14, 11, 6, 16, -12, 9], color, 3.)
		poly([-14, -15, 13, -12, 8, -5, -12, -8], HENNA)
		box(-12, -3, 26, 7, INK)
		for i in [0, 8]:
			line(-1 + i, -1, 2 + i, 2, CORAL, 3.)
		for i in 3:
			line(-2 + 4 * i, 6, -3 + 4 * i, 9, PLUM, 1.8)
		poly([-17, -9, -13, -20, 7, -23, 15, -14, 23, -10, 21, -7, -5, -10], PLUM, 2.)
		line(-13, -14, 12, -15, BRASS)
		dot(5, -17, 3, BRASS)


# A single bent stroke keeps the leading glove and boot readable at cabinet scale.
func _limb(a, b, end, width, tint):
	var path = PackedVector2Array([a, b, end])
	for i in 2:
		var w = width + 5. if i == 0 else width
		var col = INK if i == 0 else tint
		glass.draw_polyline(path, col, w, true)
		dot(b.x, b.y, w * .55, col)
		dot(a.x, a.y, w * .5, col)


func _leg(base, ankle, side, dye, striker, skate):
	glass.draw_set_transform_matrix(base)
	var hip = Vector2(side * 8, -38)
	var knee = hip.lerp(ankle, .52) + Vector2(6, -4)
	_limb(hip, knee, ankle, 12., PLUM)
	var middle = knee.lerp(ankle, .4)
	glass.draw_line(middle, ankle, dye, 11., true)
	dot(knee.x, knee.y, 6, dye)
	dot(knee.x - 1, knee.y - 2, 2, PAPER)
	plane(base, ankle.x, ankle.y, -.52 if striker else 0.)
	poly([-6, -5, 5, -6, 8, -2, 16, 0, 16, 5, -6, 5], dye, 2.5)
	line(-4, 2, 13, 2, PAPER)
	if skate:
		for q in [-3, 11]:
			dot(q, 5, 5, INK)
			dot(q, 5, 2, BRASS)


func _arm(base, hand, front, dye, shade, heavy):
	glass.draw_set_transform_matrix(base)
	var shoulder = Vector2(-13 if front else 13, -61)
	var elbow = shoulder.lerp(hand, .5) + Vector2(-5, 9)
	var width = 17. if heavy else 13.
	_limb(shoulder, elbow, hand, width, shade)
	var cuff = elbow.lerp(hand, .48)
	glass.draw_line(cuff, hand, INK, width + 4, true)
	glass.draw_line(cuff, hand, PAPER, width, true)
	dot(shoulder.x, shoulder.y, width * .55, dye)
	var r = 13. if heavy else 10.
	dot(hand.x, hand.y, r + 2, INK)
	dot(hand.x, hand.y, r, shade)
	dot(hand.x + 1, hand.y - 2, r - 2, dye)
	for i in 3:
		line(hand.x - 4 + i * 4, hand.y - 6, hand.x - 3 + i * 4, hand.y - 3, PAPER, 1.6)


func _tunic(slot, dye, shade, sway):
	if slot in [0, 3]:
		var trail = -45 + sway
		poly([-6, -68, -34, -77, -52, trail - 18, -39, trail - 17,
			-53, trail, -26, -55, -10, -53], shade, 2.)
		line(-13, -66, -36, -61, dye, 3.)
	poly([-17, -65, 2, -71, 20, -62, 11, -35, -11, -35], shade, 3.)
	poly([-13, -65, 0, -68, 18, -63, 14, -53, 5, -49], dye)
	poly([-13, -64, 4, -57, 17, -64, 6, -51], PAPER)
	if slot < 0:
		poly([-3, -66, 4, -68, 9, -49, 5, -45], CORAL)
	elif slot == 2:
		rays(3, -54, 7, 9, 5, BRASS)
		dot(3, -54, 4, CORAL)
	else:
		poly([1, -58, 7, -61, 2, -49, -2, -52], INK)
	box(-13, -46, 26, 9, INK)
	box(-12, -44, 24, 4, BRASS)
	dot(4, -42, 5, INK)
	dot(4, -42, 3, PAPER)


func _pose(actor, slot, time):
	var pose = actor.pose
	var age = float(actor.age)
	var stage = time * 5. + actor.id
	var step = sin(stage * 2.7) if pose in ["walk", "rush"] else 0.
	var bounce = sin(stage) * 1.75 - absf(step) * 3.
	var rear = Vector2(-18 + step * 14, -6 - maxf(0., step * 8))
	var toe = Vector2(17 - step * 13, -6 + minf(0., step * 8))
	var fist = Vector2(30 - step * 6, -68 + step * 9)
	var guard = Vector2(-25 + step * 6, -51 - step * 7)
	var lean = .05
	var kick = false
	var flare = 0.
	var move = pose
	if pose == "special":
		move = ["dive", "rush", "slam", "spin"][slot] if slot >= 0 else "slam"
	if actor.z > 3.:
		rear = Vector2(-28, -28)
		toe = Vector2(21, -20)
	match move:
		"jab", "hook":
			var hook = move == "hook"
			var strike = 3. if hook else 2.
			flare = clampf(1. - absf(age - strike) / (strike + 2.), 0., 1.)
			lean = flare * .16
			if hook:
				guard = guard.lerp(Vector2(64, -72), flare)
				fist = Vector2(19, -54)
			else:
				fist = fist.lerp(Vector2(60, -63), flare)
				guard = Vector2(-20, -57)
		"kick", "spin":
			kick = true
			var distance = absf(fmod(age, 6.) - 3.) if move == "spin" else absf(age - 5.)
			flare = clampf(1. - distance / (4. if move == "spin" else 5.), 0., 1.)
			lean = -.23 * flare
			toe = toe.lerp(Vector2(85, -60), flare)
			rear.x += 12.
			guard = Vector2(-34, -45)
			fist = Vector2(25, -64)
		"jump":
			guard = Vector2(-27, -82)
			fist = Vector2(24, -106)
			lean = .19
		"dive":
			lean = .85
			guard = Vector2(-40, -33)
			fist = Vector2(35, -73)
			toe = Vector2(-19, -14)
			flare = 1.
		"rush":
			lean = .42
			fist = Vector2(45, -78)
			guard = Vector2(-41, -43)
			rear = Vector2(-36, -8)
			flare = 1.
		"charge":
			lean = -.20
			bounce = 8 + sin(time * 41.)
			guard = Vector2(-37, -76)
			fist = Vector2(25, -84)
		"slam":
			flare = smoothstep(0., 2., age) if slot < 0 else smoothstep(9., 12., age)
			fist = Vector2(22, -104).lerp(Vector2(34, -23), flare)
			guard = Vector2(-18, -101).lerp(Vector2(-24, -24), flare)
			lean = .23 * flare
			bounce = 10. * flare
		"hurt":
			lean = -.25
			guard = Vector2(-41, -52)
			fist = Vector2(28, -47)
		"won":
			guard = Vector2(-31, -90)
			fist = Vector2(28, -111 + bounce * 3.)
		"down":
			guard = Vector2(-30, -40)
			fist = Vector2(38, -47)
	return [rear, toe, guard, fist, lean, bounce, kick]


func _figure(actor, slot, x, time):
	var hero = slot >= 0
	var boss = actor.kind == "boss"
	var brute = boss or actor.kind == "heavy"
	var skate = actor.kind == "skater"
	var size = [1., 1., 1.10, 1.][slot] if hero else (1.60 if boss else 1.15 if brute else .86)
	var girth = [1., 1.04, 1.22, .96][slot] if hero else (1.3 if brute else 1.)
	var flash = actor.flash > 0
	var dye = DYES[slot] if hero else (BRASS if boss else CORAL if skate else Color("ca8566"))
	var shade = SHADES[slot] if hero else (HENNA if boss else Color("643356"))
	var down = actor.pose == "down" or actor.hp <= 0
	var p = _pose(actor, slot, time)
	var base = plane(Transform2D.IDENTITY, x, actor.y - actor.z - (14 if down else 0),
		0., actor.face * size, size)
	if down:
		base = plane(base, -31, -4, PI * .44, .8, .78)
	if actor.pose == "special" and not down:
		# A comb of speed lines and a foil ring behind the silhouette.
		ring(0, -55, 55 + sin(time * 28) * 5., dye, 3.)
		for j in 5:
			line(-30, -40 - j * 10, -77 + 9 * (j % 3), -35 - j * 10, dye, 3.)
	if flash:
		dye = PAPER
		shade = Color("ff8a5f")
	_leg(base, p[0], -1, shade, false, skate)
	_leg(base, p[1], 1, dye, p[6], skate)
	var trunk = plane(base, 0, p[5], p[4], girth, 1.)
	_arm(trunk, p[3], false, dye, shade, brute)
	glass.draw_set_transform_matrix(trunk)
	_tunic(slot, dye, shade, sin(time * 15) * 6)
	plane(trunk, 3, -83, -.08 - p[4] * .4)
	if hero:
		mask_at(slot, flash)
	else:
		_punch_clock(boss, flash, time * 30.)
	_arm(trunk, p[2], true, dye, shade, brute)
	glass.draw_set_transform_matrix(Transform2D.IDENTITY)
	if down:
		if hero:
			_rescue(x, actor)
		return
	var y = actor.y - actor.z - size * (113. - p[5])
	if hero:
		# Never lose a jumper's player number behind the top rail.
		y = maxf(99., y)
		poly([x - 13, y - 17, x + 13, y - 17, x + 13, y, x, y + 6, x - 13, y], dye, 2.)
		label(x, y - 2, slot + 1, 16, INK, 32.)
	else:
		var span = 88 if boss else 46
		box(x - span / 2 - 2, y - 5, span + 4, 9, INK)
		box(x - span / 2, y - 3, span * actor.hp / float(actor.max_hp), 5, CORAL)
		if actor.pose == "charge":
			poly([x, y - 44, x + 14, y - 12, x - 14, y - 12], LIME, 2.)
			label(x, y - 15, "!", 22, INK)
		elif boss:
			label(x, y - 10, "EL PATRÓN", 16, BRASS)


func _rescue(x, actor):
	var y = actor.y - 68
	box(x - 42, y - 14, 84, 24, INK)
	label(x, y + 1, "HOLD HIT", 14, PAPER, 84., true)
	box(x - 37, y + 5, 74 * actor.get("rescue", 0) / 30., 3, MINT)
