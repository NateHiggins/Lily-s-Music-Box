extends RefCounted
## Five pocket prints. All marks are expressed on a 200 x 300 plate and
## mapped directly to the card. The caller's CanvasItem transform stays put.
const TITLES = ["WYRM-STACK", "PAPER JAM", "LILY’S MIDWAY", "¡RELEVO!", "BRASS ORBIT"]
const SPOTS = [Color("047969"), Color("ce3927"), Color("b32c54"),
	Color("e1771b"), Color("3178a5")]
const INK = Color("172135")
const STOCK = Color("f9eac8")
const DISPLAY = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const ROMAN = preload("res://assets/fonts/oldstandardtt/OldStandard-Bold.ttf")


static func paint(c: Control, rect: Rect2, index: int) -> void:
	if index < 0 or index >= TITLES.size() or not rect.has_area():
		return
	var plate = Plate.new()
	plate.c = c
	plate.unit = minf(rect.size.x / 200., rect.size.y / 300.)
	plate.origin = rect.get_center() - Vector2(100, 150) * plate.unit
	plate.spot = SPOTS[index]
	plate.print_card(index)


class Plate:
	var c: Control
	var origin: Vector2
	var unit: float
	var spot: Color

	func pt(x, y):
		return origin + Vector2(x, y) * unit

	func box(x, y, w, h, ink):
		c.draw_rect(Rect2(pt(x, y), Vector2(w, h) * unit), ink)

	func dot(x, y, r, ink):
		c.draw_circle(pt(x, y), r * unit, ink, true, -1., true)

	func line(x, y, u, v, ink, width = 1.):
		c.draw_line(pt(x, y), pt(u, v), ink, width * unit, true)

	func mark(points, ink, width):
		if width > 0.:
			c.draw_polyline(points, ink, width * unit, true)
		else:
			if points[0] == points[-1]:
				points.resize(points.size()-1)
			c.draw_colored_polygon(points, ink)

	func cut(xy, ink, width = 0.):
		var points = PackedVector2Array()
		for i in range(0, xy.size(), 2):
			points.append(pt(xy[i], xy[i+1]))
		mark(points, ink, width)

	# Pen path: a start point followed by one or more cubic segments.
	func pen(xy, ink, width = 0.):
		var points = PackedVector2Array([pt(xy[0], xy[1])])
		for i in range(2, xy.size(), 6):
			var a = points[-1]
			var b = pt(xy[i], xy[i+1])
			var u = pt(xy[i+2], xy[i+3])
			var v = pt(xy[i+4], xy[i+5])
			for j in range(1, 13):
				points.append(a.bezier_interpolate(b, u, v, j / 12.))
		mark(points, ink, width)

	func oval(x, y, w, h, ink, tilt = 0., width = 0., start = 0., end = TAU):
		var points = PackedVector2Array()
		var count = 40 if w + h > 32 else 20
		for i in count + (1 if width else 0):
			var a = lerpf(start, end, float(i) / count)
			points.append(pt(x, y) + Vector2(w * cos(a), h * sin(a)).rotated(tilt) * unit)
		mark(points, ink, width)

	func star(x, y, r, ink, tips = 4, pinch = .26):
		var points = PackedVector2Array()
		for i in 2 * tips:
			var distance = r if i % 2 == 0 else r * pinch
			points.append(pt(x, y) + Vector2.UP.rotated(PI * i / tips) * distance * unit)
		mark(points, ink, 0.)

	func type_at(words, y, maximum, size, font, ink):
		var px = maxi(1, roundi(size * unit))
		var span = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if span > maximum * unit:
			px = maxi(1, floori(px * maximum * unit / span))
		var w = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		c.draw_string(font, pt(100, y) - Vector2(w * .5, 0), words,
			HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)

	func print_card(index):
		box(0, 0, 200, 300, STOCK)
		box(4, 4, 192, 292, INK)
		box(6, 6, 188, 288, STOCK)
		box(8, 8, 184, 284, spot)
		box(10, 10, 180, 280, STOCK)
		box(13, 36, 174, 186, INK)
		box(15, 38, 170, 182, STOCK)
		match index:
			0: wyrm()
			1: paper()
			2: midway()
			3: relay()
			4: orbit()
		# The same stepped mounts hold the five different illustrated plates.
		for s in [-1, 1]:
			for t in [-1, 1]:
				var x = 100 + 85*s
				var y = 129 + 91*t
				cut([x,y, x-21*s,y, x-21*s,y-4*t, x-12*s,y-4*t,
					x-12*s,y-12*t, x-4*s,y-12*t, x-4*s,y-21*t, x,y-21*t], INK)
				star(x-6*s, y-6*t, 5., STOCK)
				star(100+86*s, 150+136*t, 6., INK)
			for i in 3:
				var end = 85 - i * 5
				line(100+s*61, 22+i*3, 100+s*end, 22+i*3, spot, 1.6)
				line(100+s*30, 272+i*3, 100+s*end, 272+i*3, INK, 1.6)
			star(100+s*54, 25, 5., INK)
			star(100+s*24, 275, 5., spot)
		type_at("VANTRY ARCADE", 29, 94, 12, ROMAN, INK)
		cut([13,225, 187,225, 187,254, 178,263, 22,263, 13,254], INK)
		line(18, 229, 182, 229, spot, 1.6)
		line(25, 259, 175, 259, spot, 1.6)
		type_at(TITLES[index], 251, 161, 21, DISPLAY, STOCK)
		type_at("%02d / 05" % (index + 1), 280, 38, 13, ROMAN, INK)

	# A serpentine press roller, a falling piece and the last gold pellet.
	func wyrm():
		dot(102, 124, 72, spot)
		for i in 8:
			line(28, 125+i*9, 176, 125+i*9, STOCK, 1.+i*.4)
		for p in [[26,99,6], [161,69,7], [175,85,3], [120,60,6]]:
			star(p[0], p[1], p[2], INK)
		var tail = [144,187, 88,211, 14,165, 68,143, 119,123, 157,172, 113,176,
			57,182, 31,116, 73,98]
		pen(tail, INK, 33)
		pen(tail, STOCK, 27)
		pen(tail, spot, 19)
		pen(tail, INK, 2)
		pen([39,115, 14,95, 23,79, 38,83, 23,74, 38,55, 57,77,
			44,72, 54,87, 54,99], INK)
		pen([39,104, 34,98, 34,89, 39,87], STOCK, 2)
		# Horns and the swept crest.
		cut([48,100, 32,91, 49,89, 36,70, 65,79, 59,49, 83,70, 94,51,
			99,76, 117,80, 91,103], INK)
		cut([67,61, 83,77, 94,62, 96,85, 71,86], STOCK)
		oval(81, 94, 35, 25, INK, -.25)
		oval(83, 92, 33, 22, spot, -.23)
		for p in [[83,90], [101,85]]:
			oval(p[0], p[1], 11, 15, INK, .21)
			oval(p[0], p[1], 9, 13, STOCK, .21)
			oval(p[0]+4, p[1]+2, 4, 8, INK, .06)
			dot(p[0]+5, p[1]-1, 1.55, STOCK)
		pen([69,99, 65,132, 108,151, 139,119, 100,126, 118,97, 69,99], INK)
		cut([101,126, 114,121, 111,130], STOCK)
		pen([83,111, 93,128, 108,110, 123,115, 110,108, 96,113, 83,111], STOCK)
		oval(116, 101, 26, 15, INK, -.18)
		oval(117, 100, 23, 12, STOCK, -.18)
		oval(132, 97, 3, 4, INK, .5)
		dot(121, 97, 2, INK)
		pen([61,97, 40,108, 48,133, 70,126], INK, 2)
		pen([61,100, 54,111, 43,110, 36,116], INK, 1.8)
		star(159, 114, 17, INK, 8, .52)
		dot(159, 114, 8, STOCK)
		dot(159, 114, 5, spot)
		for column in 8:
			for i in [2,1,3,2,1,2,3,4][column]:
				var x = 20 + column*20
				var y = 201-i*19
				box(x, y, 20, 19, INK)
				box(x+1.5, y+1.5, 17, 16, STOCK if (i+column)%3 == 0 else spot)
				cut([x+3,y+12, x+3,y+3, x+14,y+3, x+7,y+6], INK)
				line(x+2, y+15, x+17, y+15, INK, 1.1)

	# A runaway invoice follows its pinball into the jaws of two staplers.
	func paper():
		box(15, 38, 170, 182, spot)
		for i in 9:
			var x = 23+i*19
			cut([99,171, x-8,38, x+2,38], INK)
		for s in [-1,1]:
			dot(100+s*54, 83, 21, INK)
			dot(100+s*54, 81, 17, STOCK)
			dot(100+s*54, 81, 14, spot)
			star(100+s*54, 81, 10, STOCK, 5, .46)
			for i in 6:
				dot(100+s*75, 103+i*10, 2.5, STOCK)
		cut([35,95, 121,53, 155,126, 69,177], INK)
		cut([39,96, 120,57, 145,125, 71,172], STOCK)
		for i in 6:
			line(47+i*4, 99+i*9, 79+i*4, 81+i*9, spot, 1.5)
		# Folded corner, carbon copy, eyes and trembling quill marks.
		cut([60,59, 121,48, 148,68, 160,137, 75,153], INK)
		cut([63,61, 119,51, 123,74, 146,71, 156,134, 78,149], STOCK)
		cut([122,53, 143,68, 125,71], spot)
		line(72, 73, 107, 67, INK, 3)
		line(73, 77, 108, 71, INK)
		for p in [[95,105], [122,100]]:
			oval(p[0], p[1], 15, 23, INK, -.16)
			oval(p[0], p[1], 12, 20, STOCK, -.16)
			oval(p[0]+3, p[1]+8, 6, 10, INK)
			dot(p[0]+4, p[1]+5, 2, STOCK)
		oval(109, 125, 13, 7, spot, -.18)
		dot(103, 124, 2, STOCK)
		cut([141,133, 166,103, 163,132, 180,125, 164,151, 183,156, 145,170], INK)
		cut([144,142, 160,116, 158,141, 170,135, 156,157], STOCK)
		for i in 5:
			line(34, 135+i*9, 85, 152+i*6, INK, 3.8-i*.52)
		# The chrome ball reflects the office window in negative.
		dot(115, 159, 31, INK)
		dot(115, 158, 27, STOCK)
		dot(119, 155, 23, INK)
		pen([91,163, 92,186, 125,193, 137,166, 120,187, 104,175, 91,163], spot)
		oval(107, 143, 9, 4, STOCK, -.56)
		dot(122, 142, 3, STOCK)
		star(137, 158, 12, STOCK)
		box(15, 207, 170, 13, INK)
		for s in [-1,1]:
			var x = 100 + s*61
			cut([x+s*12,165, x-s*50,193, x-s*45,210, x+s*14,187], INK)
			cut([x+s*10,170, x-s*46,195, x-s*44,200, x+s*10,181], STOCK)
			line(x, 188, x-s*37, 202, spot, 2)
			dot(x, 183, 13, INK)
			dot(x, 183, 9, spot)
			dot(x, 183, 4, STOCK)

	# The continuous-chain theatre in silhouette. Lily's scarf and hair
	# trail into the previous panel as her leading foot finds the next.
	func midway():
		box(15, 38, 170, 182, INK)
		dot(103, 123, 72, STOCK)
		for i in 9:
			line(25, 137+i*6, 181, 137+i*6, spot, .5+i*.54)
		for p in [[38,65,9],[161,63,6],[171,98,4],[24,119,5],[72,51,3]]:
			star(p[0], p[1], p[2], STOCK)
		for i in 10:
			var x = 15+i*17
			var y = [144,155,165,177,197,187,189,174,161,145][i]
			box(x, y, 17, 220-y, INK)
			box(x+3, y-5, 11, 5, INK)
			for j in 3:
				box(x+4, y+4+5*j, 3, 2, spot)
				box(x+10, y+4+5*j, 3, 2, spot)
		# High kick and a pointed shoe on the trailing leg.
		pen([86,136, 77,151, 68,164, 54,169, 45,174, 39,160, 33,151], STOCK, 12)
		pen([86,136, 77,151, 68,164, 54,169, 45,174, 39,160, 33,151], INK, 8)
		cut([36,163, 31,153, 24,158, 27,145, 39,144, 36,150, 45,157], INK)
		pen([92,134, 121,151, 141,134, 158,122], STOCK, 14)
		pen([92,134, 121,151, 141,134, 158,122], INK, 10)
		cut([148,129, 154,119, 149,113, 160,112, 168,119, 174,120, 175,124,
			159,127, 157,132, 154,132, 154,127], INK)
		# Swooping, fringed skirt.
		pen([99,105, 75,100, 57,106, 37,134, 56,120, 72,148, 84,150,
			95,160, 109,147, 125,154, 122,137, 119,111, 99,105], INK)
		pen([93,108, 77,102, 56,119, 49,126, 70,123, 89,151, 96,144,
			106,138, 111,146, 119,148, 114,126, 112,115, 93,108], spot)
		pen([89,112, 78,110, 73,118, 62,120], STOCK, 2)
		pen([94,112, 90,119, 106,135, 92,139], INK, 2)
		pen([91,115, 83,116, 78,133, 86,135], STOCK, 1.4)
		cut([85,107, 95,84, 106,84, 115,97, 103,111, 109,121], INK)
		# Arms cross the moon at different angles.
		pen([99,92, 128,90, 137,73, 147,70], INK, 6)
		pen([97,94, 84,102, 53,93, 44,107], INK, 5)
		for p in [[42,108],[148,69]]:
			dot(p[0], p[1], 6, INK)
			dot(p[0], p[1], 4, STOCK)
		cut([141,69, 141,60, 145,64, 150,53, 154,55, 152,63, 161,62, 157,68], STOCK)
		# Ringlets, profile, sash and feather.
		pen([106,68, 70,45, 63,100, 32,83, 45,99, 74,102, 96,82], spot)
		pen([98,66, 80,54, 70,93, 51,89], STOCK, 2.3)
		dot(103, 76, 16, INK)
		pen([109,67, 117,67, 114,77, 120,78, 114,80, 120,86, 103,87,
			110,80, 100,76, 109,67], STOCK)
		oval(112, 75, 1.5, 2.8, INK)
		line(112, 73, 115, 71, INK, 1.2)
		line(112, 82, 115, 81, spot, 1.7)
		pen([92,82, 87,73, 93,65, 110,62], spot, 3.6)
		star(91, 79, 5, STOCK)
		for i in 4:
			dot(97+i*3.2, 91+sin(i)*3, 1.5, STOCK)
		# Footlights and sprockets in the paper stage.
		for i in 12:
			dot(26+i*13.5, 211, 2, STOCK)
		for x in [51, 149]:
			dot(x, 198, 9, spot)
			dot(x, 198, 6, INK)
			star(x, 198, 5, STOCK, 6, .51)

	# Jaguar, with Colibrí, Sol and Luna on three ringside medallions.
	func relay():
		for i in 16:
			var a = PI*i/8.
			var b = a+.18
			var r = 85. / maxf(absf(cos(a)), absf(sin(a)))
			var t = 85. / maxf(absf(cos(b)), absf(sin(b)))
			cut([100,126, 100+r*cos(a),126+r*sin(a), 100+t*cos(b),126+t*sin(b)], spot)
		# Broad shoulders and the crossing straps of the porter's singlet.
		pen([17,212, 17,157, 37,135, 100,135, 163,135, 183,157, 183,212], INK)
		for s in [-1,1]:
			cut([100+s*18,142, 100+s*29,136, 100+s*65,159, 100+s*59,169], STOCK)
			cut([100+s*26,145, 100+s*30,141, 100+s*58,159], spot)
			var x = 100 + s*43
			dot(x, 83, 19, INK)
			dot(x, 83, 15, spot)
			dot(x, 83, 10, INK)
			oval(x, 82, 4, 7, STOCK, -s*.5)
		oval(100, 112, 54, 60, INK)
		oval(100, 110, 50, 55, spot)
		cut([56,114, 64,127, 78,131, 91,122, 109,122, 122,131, 136,127,
			144,114, 141,138, 119,162, 100,169, 81,162, 59,138], INK)
		for s in [-1,1]:
			for p in [[21,69,4], [10,78,3], [29,80,5], [18,87,3], [40,86,2]]:
				dot(100+s*p[0], p[1], p[2], INK)
			# The brows extend into the cat's ears.
			cut([100,105, 100+s*45,86, 100+s*48,105, 100+s*21,122, 100+s*5,116], STOCK)
			cut([100,111, 100+s*51,90, 100+s*42,108, 100+s*22,126, 100,118], INK)
			cut([100+s*12,111, 100+s*34,104, 100+s*26,114, 100+s*17,115], STOCK)
			oval(100+s*21, 109, 3., 5., INK, s*.15)
			oval(100+s*13, 129, 15, 9, STOCK, s*.25)
			for i in 3:
				dot(100+s*(13+i*5), 126+2*(i%2), 1.4, INK)
				line(100+s*24, 128+3*i, 100+s*50, 119+9*i, INK, 1.2)
			cut([100+s*15,137, 100+s*25,134, 100+s*19,146], STOCK)
		cut([89,119, 94,116, 106,116, 111,119, 100,130], INK)
		cut([94,119, 103,119, 99,122], spot)
		pen([87,142, 96,146, 104,146, 113,142, 111,156, 89,156, 87,142], spot)
		star(100, 66, 8, INK)
		for x in [54, 100, 146]:
			var y = 190 if x == 100 else 184
			dot(x, y, 25, STOCK)
			dot(x, y, 23, INK)
			dot(x, y, 21, spot)
			if x == 54:
				for j in 3:
					cut([43,178+j*5, 32,157+j*7, 51,174+j*5], STOCK)
			elif x == 100:
				star(x, y, 21, STOCK, 12, .68)
			else:
				dot(143, 180, 17, STOCK)
				dot(149, 178, 15, INK)
				star(155, 174, 6, STOCK)
			dot(x, y+1, 13, INK)
			cut([x-11,y-4, x,y, x+11,y-4, x+7,y+3, x-7,y+3], STOCK)
			line(x-4, y+7, x+4, y+7, STOCK, 1.4)
		cut([51,184, 56,182, 58,190, 53,187], spot)

	# The star peg becomes an observatory. Draw the far half of the tilted
	# ring first so the brass spindle really passes through it.
	func orbit():
		box(15, 38, 170, 182, INK)
		dot(60, 87, 31, STOCK)
		dot(70, 78, 28, INK)
		for p in [[90,56,7], [151,61,10], [167,97,5], [33,130,6], [165,160,8],
			[138,148,3], [44,170,4], [59,130,2], [67,77,6], [119,69,3]]:
			star(p[0], p[1], p[2], STOCK)
		for i in 17:
			dot(28+posmod(i*37,145), 51+posmod(71*i,127), .96, spot)
		oval(100, 126, 76, 29, spot, -.48, 1.)
		oval(100, 126, 76, 21, STOCK, -.48, 1.5)
		oval(100, 126, 72, 17, spot, -.48, 10, PI, TAU)
		oval(100, 126, 72, 17, STOCK, -.48, 2, PI, TAU)
		# Concentric brass steps, with arched windows in the rotating deck.
		oval(100, 201, 73, 15, spot)
		oval(100, 199, 66, 12, INK)
		oval(100, 197, 63, 10, STOCK)
		oval(100, 196, 58, 9, INK)
		box(62, 178, 76, 16, spot)
		oval(100, 194, 38, 7, spot)
		oval(100, 178, 38, 7, STOCK)
		oval(100, 177, 35, 6, INK)
		for i in 7:
			var x = 70+i*10
			var y = 185+4*sin(i*PI/6.)
			dot(x, y, 2.7, INK)
			box(x-2.7, y, 5.4, 7., INK)
		for s in [-1,1]:
			var x = 100+s*53
			oval(x, 195, 9, 2, STOCK)
			box(x-2, 179, 4, 16, spot)
			dot(x, 179, 5, STOCK)
			dot(x, 179, 3, spot)
			for i in 3:
				var u = 100 + s*(48-i*7)
				var v = 101 + 6*i
				cut([100+s*10,v, u,v, u-s*8,v+4, 100+s*12,v+4], STOCK)
		cut([78,177, 90,157, 94,105, 106,105, 110,157, 122,177], STOCK)
		cut([86,177, 96,156, 97,105, 103,105, 104,156, 114,177], spot)
		box(100, 98, 2, 61, INK)
		for y in [158,164,170]:
			oval(100, y, y-143, 3, INK)
			oval(100, y-1, y-145, 2, STOCK)
		dot(100, 94, 22, INK)
		dot(100, 94, 20, STOCK)
		dot(100, 94, 18, spot)
		star(100, 94, 17, INK, 5, .44)
		star(100, 94, 12, STOCK, 5, .44)
		oval(100, 126, 72, 17, INK, -.48, 15, 0., PI)
		oval(100, 126, 72, 17, STOCK, -.48, 10, 0., PI)
		oval(100, 126, 72, 17, spot, -.48, 4, 0., PI)
		star(130, 130, 12, STOCK)
		star(130, 130, 5, INK)
