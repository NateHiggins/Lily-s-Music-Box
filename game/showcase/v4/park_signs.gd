extends RefCounted
## Painted midway signs. All strokes use the same 64-unit emblem grid on
## tickets and in the park book, even on a pad or a low-resolution screen.
const INK = Color("221c33")
const SUN = Color("ffcb63")
const RED = Color("f66a49")
const FOAM = Color("fff5d7")
const MINT = Color("6ed4bf")
var board
var center
var unit


func _init(canvas, at, radius):
	board = canvas
	center = at
	unit = radius / 32.


func point(x, y):
	return center + Vector2(x, y) * unit


func dot(x, y, r, color):
	board.draw_circle(point(x, y), r * unit, color, true, -1., true)


func block(x, y, w, h, color):
	board.draw_rect(Rect2(point(x, y), Vector2(w, h) * unit), color)


func path(coords, color, width = 0):
	var points = PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(point(coords[i], coords[i + 1]))
	if width:
		board.draw_polyline(points, color, width * unit, true)
	else:
		board.draw_colored_polygon(points, color)


func eyes(y):
	for x in [-5, 5]:
		dot(x, y, 3, INK)
		dot(x + .8, y - 1., 1, FOAM)


func paint(shape):
	dot(0, 1, 32, INK)
	dot(0, 0, 31, SUN)
	dot(0, 0, 29, INK)
	for x in [-25, 25]:
		dot(x, 0, 1.3, SUN)
	match shape:
		"ticket":
			block(-19,-12,38,24,RED)
			for x in [-19,19]:
				dot(x,0,4,INK)
			for y in [-9,9]:
				block(-15,y,30,1,FOAM)
			for i in 5:
				dot(8,i*4-8,1,FOAM)
			path([-5,-7, -3,-2, 3,-2, -2,1, 0,7, -5,4, -10,7, -8,1, -13,-2, -7,-2], SUN)
		"bear", "cat":
			for x in [-12,12]:
				if shape == "bear":
					dot(x,-11,7,SUN)
					dot(x,-11,4,RED)
				else:
					path([x*1.22,-20, x*1.22,0, 0,-7],MINT)
			dot(0,1,16,SUN if shape == "bear" else MINT)
			eyes(-2)
			dot(0,7,7,FOAM)
			path([-4,4,4,4,0,9],INK)
		"petals", "stars":
			for i in 8:
				var axis = Vector2.from_angle(i*PI/4.)
				path([axis.x*6,axis.y*6,axis.x*16,axis.y*16], [RED,SUN][i%2],3)
				dot(axis.x*20,axis.y*20,2,MINT if shape == "petals" else SUN)
			dot(0,0,4,FOAM)
		"rocket":
			path([-13,14, -9,-8, 0,-21, 9,-8, 13,14, 0,8], FOAM)
			path([-6,10, 6,10, 0,22], RED)
			dot(0,-4,6,MINT)
			dot(0,-4,4,INK)
		"globe":
			dot(0,-3,17,MINT)
			path([-14,5, -5,-7, 0,-2, 6,-11, 14,5],FOAM)
			block(-14,11,28,6,RED)
			for i in 4:
				dot(-9+i*5,-10-i%2*4,1.5,FOAM)
		"circus", "crown":
			if shape == "crown":
				path([-19,-12,-8,-3,0,-16,8,-3,19,-12,14,9,-14,9],SUN)
				block(-14,11,28,3,RED)
				dot(0,1,4,RED)
			else:
				block(-15,-4,30,21,FOAM)
				for i in 3:
					block(i*12-15,-6,6,23,RED)
				path([-21,-3,0,-19,21,-3],SUN)
				path([-5,17,0,2,5,17],INK)
		"balloons":
			for i in 3:
				var x = (i-1)*11
				path([0,20,x,-6],FOAM,1.5)
				dot(x,-6-i%2*6,8,[RED,SUN,MINT][i])
				dot(x-3,-9-i%2*6,2,FOAM)
		"gift":
			block(-16,-8,32,25,RED)
			block(-18,-10,36,6,MINT)
			block(-3,-10,6,27,SUN)
			for x in [-6,6]:
				dot(x,-14,6,SUN)
				dot(x,-14,3,INK)
		"candy":
			for x in [-18,18]:
				path([x,-11,x,11,0,0],MINT)
			dot(0,0,11,FOAM)
			path([-9,-4,4,9,9,4,-4,-9],RED)
		"milk":
			path([-7,-18, 7,-18, 7,-9, 13,0, 13,18, -13,18, -13,0, -7,-9], FOAM)
			block(-9,-20,18,5,RED)
			block(-13,12,26,3,MINT)
			eyes(1)
			path([-3,6, 0,8, 3,6], INK, 1.5)
		"gum":
			path([-13,18, -9,4, 9,4, 13,18], RED)
			dot(0,-6,14,FOAM)
			for i in 3:
				dot(i*7-7,-3,3,[MINT,SUN,RED][i])
			dot(-4,-10,4,RED)
			dot(4,-10,4,MINT)
			block(-5,11,10,4,INK)
		"pinball":
			for x in [-12,12]:
				dot(x,-10,7,RED)
				dot(x,-10,4,SUN)
				path([x*1.4,8, x*.28,15],MINT,5)
			dot(3,3,5,FOAM)
		"keys":
			block(-19,-11,38,24,FOAM)
			block(-19,-14,38,4,RED)
			for x in [-12,-6,0,6,12]:
				block(x,-10,1,23,INK)
				if x != 0:
					block(x-2,-10,5,13,INK)
		"scope":
			path([-11,18, -2,2, 7,18], SUN, 3)
			path([-21,5, 11,-14, 17,-1, -19,9], FOAM)
			path([10,-16,18,1], MINT, 5)
			dot(-2,2,4,RED)
			dot(-12,-12,2,SUN)
		"bird":
			path([-21,-2, 1,2, 0,15], RED)
			dot(-2,5,11,SUN)
			dot(6,-6,10,SUN)
			dot(9,-8,3,INK)
			path([15,-6, 22,-2, 15,0], RED)
			path([-13,2, 3,1, -2,10], FOAM)
		"ladder", "heat", "lift":
			for x in [-11, 11]:
				block(x-2,-18,4,36,FOAM)
			if shape == "lift":
				path([-7,-7, 0,-16, 7,-7], MINT, 3)
				path([-7,7, 0,16, 7,7], RED, 3)
				block(-9,-2,18,4,SUN)
			elif shape == "heat":
				for x in [-6, 0, 6]:
					block(x-2,-15,4,30,RED)
			else:
				for y in [-13,-4,5,14]:
					block(-9,y-1,18,3,SUN)
		"radio":
			path([-15,16, 0,-12, 15,16, -15,16, 7,3, -7,3, 15,16], FOAM, 2)
			dot(0,-12,4,RED)
			for s in [-1,1]:
				path([s*10,-18, s*13,-12, s*10,-6], SUN, 2.5)
				path([s*15,-21, s*19,-12, s*15,-3], MINT, 2)
		"paper", "book":
			block(-17,-14,34,30,FOAM)
			block(-14,-11,28,6,RED)
			block(-14,-2,12,14,MINT)
			for y in [-2,4,10]:
				block(2,y,12,2,INK)
			if shape == "book":
				block(-1,-15,2,32,INK)
		"phone":
			path([-18,-2, -16,-10, 0,-15, 16,-10, 18,-2], RED, 8)
			path([-15,15, -8,-6, 8,-6, 15,15], FOAM)
			dot(0,5,7,INK)
			dot(0,5,4,SUN)
		"note", "duet":
			path([-10,13, -10,-11, 13,-17, 13,7], FOAM, 4)
			path([-10,-6, 13,-12], FOAM, 3)
			dot(-14,13,6,RED)
			dot(9,7,6,MINT)
		"disc", "target", "ball":
			dot(0,0,19, FOAM if shape != "ball" else MINT)
			dot(0,0,16, RED if shape == "target" else INK)
			if shape == "ball":
				dot(0,0,11,FOAM)
				for y in [-4,4]:
					dot(0,y,5,INK)
					dot(0,y,2,FOAM)
			else:
				dot(0,0,11, FOAM if shape == "target" else MINT)
				dot(0,0,7,RED)
				dot(0,0,2,INK)
				if shape == "target":
					path([0,0,19,-17], INK, 5)
					path([0,0,19,-17], SUN, 2)
		"train", "till", "game":
			block(-14,-18,28,32,MINT)
			block(-11,-14,22,12,INK)
			if shape == "game":
				dot(0,-8,4,SUN)
				path([-5,9, -6,2], INK, 3)
				dot(-6,2,4,RED)
				block(3,6,7,3,FOAM)
			elif shape == "train":
				block(-1,-14,2,12,MINT)
				for x in [-8,8]:
					dot(x,6,4,FOAM)
					block(x-2,14,4,5,RED)
			else:
				for i in 4:
					dot(i*6-9,3,2,INK)
				block(-17,8,34,8,RED)
				block(-5,11,10,2,FOAM)
		"light", "lamp":
			if shape == "light":
				block(-10,-21,20,42,FOAM)
				for i in 3:
					dot(0,i*13-13,6,[RED,SUN,MINT][i])
			else:
				dot(0,0,16,RED)
				block(-8,-19,16,4,FOAM)
				block(-8,15,16,4,FOAM)
				for y in [-8,-2,4]:
					block(-13,y,26,2,SUN)
		"shop", "stage", "home":
			block(-17,-10,34,26,FOAM)
			block(-6,0,12,16,INK)
			if shape == "shop":
				for i in 5:
					block(i*8-20,-14,8,11,[MINT,RED][i%2])
					dot(i*8-16,-3,4,[MINT,RED][i%2])
			elif shape == "home":
				path([-22,-7, 0,-21, 22,-7], RED)
				dot(2,8,1.5,SUN)
			else:
				for s in [-1,1]:
					path([20*s,-15, 0,-15, 11*s,1, 7*s,17, 20*s,17], RED)
					block(14*s-5,-1,10,3,SUN)
		"stone", "bug", "pal":
			if shape == "stone":
				path([-18,-19, 0,-6, 18,-19, 14,9, -14,9], MINT)
			if shape == "bug":
				for s in [-1,1]:
					for y in [-8,0,8]:
						path([10*s,y, 18*s,y+4], SUN, 4)
			dot(0,0,15,MINT if shape != "pal" else FOAM)
			eyes(-2)
			path([-6,5, 0,9, 6,5], INK, 2)
			if shape == "pal":
				block(-18,-12,36,4,RED)
				block(-10,-20,20,9,RED)
				path([-11,12, 0,16, 11,12, 11,22, 0,17, -11,22], SUN)
		"brush":
			path([-14,19, 2,-3], SUN, 5)
			path([-4,-5, 5,-20, 19,-11, 6,3], FOAM)
			path([-4,-5, 6,3], RED, 5)
		"ring":
			for s in [-1,1]:
				block(s*9-2,-9,4,24,FOAM)
				dot(9*s,-9,4,RED)
			block(-17,14,34,4,SUN)
			board.draw_arc(point(-6,-6),12*unit,0.,TAU,32,MINT,4*unit,true)
		"camera":
			block(-19,-11,38,25,FOAM)
			block(-14,-16,11,6,RED)
			block(-19,-5,38,13,MINT)
			dot(2,1,10,INK)
			dot(2,1,6,SUN)
			dot(4,-1,2,FOAM)
		"stack":
			for p in [[-16,6],[-5,6],[6,6],[-16,-5],[6,-5],[6,-16]]:
				block(p[0],p[1],10,10,MINT)
			dot(-10,-12,5,SUN)
		"seat":
			path([-15,18, -8,-1, 8,-1, 15,18], FOAM, 4)
			block(-12,7,24,3,SUN)
			block(-18,-11,36,10,RED)
		"bath":
			path([-21,-1, 21,-1, 13,13, -13,13], MINT)
			block(-21,-3,42,4,FOAM)
			for i in 3:
				dot(-10+i*9,-9-i*3,6-i,FOAM)
		"flower":
			path([0,-5, 0,18, 12,9], MINT, 4)
			for i in 6:
				var axis = Vector2.from_angle(i*PI/3.)*10
				dot(axis.x,axis.y-5,6,RED)
			dot(0,-5,6,SUN)
		"coin":
			dot(0,0,19,SUN)
			dot(0,0,16,RED)
			dot(0,0,13,SUN)
			path([6,-6,-4,-6,-7,0,-4,6,6,6],INK,3)
			block(-1,-10,2,20,INK)
		"cloud":
			dot(6,-7,12,SUN)
			dot(-3,0,11,FOAM)
			dot(-13,4,7,FOAM)
			dot(8,3,8,FOAM)
			block(-13,3,21,8,FOAM)
			for x in [-10,0,10]:
				path([x,14,x-3,19],MINT,2)
		"stamp":
			dot(0,-11,9,RED)
			block(-5,-5,10,10,RED)
			block(-15,2,30,7,FOAM)
			block(-17,13,34,4,MINT)
		"arrow":
			path([-18,0,18,0,5,-13,18,0,5,13],FOAM,5)
		_:
			push_error("Missing park sign " + str(shape))
