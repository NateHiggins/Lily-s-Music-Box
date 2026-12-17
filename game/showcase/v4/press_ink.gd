extends RefCounted
## Newspaper line work in local printer's units. Only the text is reflowed.
const BLACK = Color("261e19")
const WHITE = Color("f7eccf")
const RED = Color("8e211b")
var canvas: Control


func imprint(sheet, data, box, font):
	canvas = sheet
	var units = 250. if data.has("grid") else 200.
	canvas.draw_set_transform(box.position, 0., Vector2.ONE * box.size.x / units)
	if data.has("grid"):
		_puzzle(data.grid, font)
	elif data.has("marks"):
		_panel(data.marks, data.beat)
	else:
		for i in 12:
			_line(100, i*10, 100, i*10+4, 1.)
		_heart(100, 29, 1.15)
		canvas.draw_arc(Vector2(100,22), 11, 0, TAU, 32, BLACK, 3., true)
		_brick(100, 55)
	canvas.draw_set_transform(Vector2.ZERO)
	canvas = null


func _puzzle(rows, font):
	var n = 0
	for y in 5:
		for x in 5:
			var cell = Rect2(x*50, y*50, 50, 50)
			var blank = rows[y][x] == "#"
			canvas.draw_rect(cell, BLACK if blank else WHITE)
			canvas.draw_rect(cell, BLACK, false, 2.)
			if blank:
				continue
			var across = (x == 0 or rows[y][x-1] == "#") and x < 4 and rows[y][x+1] != "#"
			var down = (y == 0 or rows[y-1][x] == "#") and y < 4 and rows[y+1][x] != "#"
			if across or down:
				n += 1
				canvas.draw_string(font, cell.position+Vector2(4,19), str(n), 0, -1, 18, BLACK)


func _line(x,y,u,v,w=2.,c=BLACK):
	canvas.draw_line(Vector2(x,y),Vector2(u,v),c,w,true)


func _dot(x,y,r,c=BLACK):
	canvas.draw_circle(Vector2(x,y),r,c,true,-1.,true)


func _heart(x,y,s):
	var path = PackedVector2Array()
	for i in 65:
		var t = TAU*i/64.
		path.append(Vector2(x,y+19*s)+Vector2(16*pow(sin(t),3),-13*cos(t)+5*cos(2*t)+2*cos(3*t)+cos(4*t))*2.*s)
	canvas.draw_polyline(path, BLACK, 4., true)
	canvas.draw_polyline(path, RED, 1.5, true)


func _brick(x,y):
	canvas.draw_rect(Rect2(x-17,y-8,34,16),BLACK)
	canvas.draw_rect(Rect2(x-15,y-6,30,12),RED)
	for i in 3:
		_line(x-12+i*4,y+3,x-9+i*4,y-2,1.,WHITE)


func _panel(m, beat):
	canvas.draw_rect(Rect2(0,0,200,120),WHITE)
	canvas.draw_rect(Rect2(0,0,200,120),BLACK,false,2.)
	_line(2,99,198,99)
	if "snow" in m or "rain" in m:
		for i in 14:
			var x = 7+i*14
			var y = 5+(i*23+beat*11)%46
			if "snow" in m:
				_dot(x,y,1.7)
			else:
				_line(x,y,x-4,y+9,1.)
	if "wind" in m or "flight" in m:
		for j in 3:
			_line(69+j*6,24+j*5,95+j*5,24+j*5,1.)
	if "clock" in m:
		_dot(103,18,14)
		_dot(103,18,12,WHITE)
		_line(103,18,103,8)
		_line(103,18,110,17+beat*2)
	if "paper" in m:
		canvas.draw_rect(Rect2(66,77,63,22),BLACK)
		for i in 4:
			_line(68,80+i*5,127,80+i*5,3.,WHITE)
		_line(93,77,93,99,3.,RED)
	# The folder leans into the throw. Her tail curls away from the bundle.
	var h = 50 + [0,-8,4][beat]
	var x = 43 + [0,7,3][beat]
	canvas.draw_arc(Vector2(26,78),15,0.,4.4,24,BLACK,5.,true)
	_line(43,76,36,98,6.)
	_line(43,76,54,98,6.)
	_line(43,81,x,h+10,16.)
	_line(x,h+17,74,78 if beat!=1 else 52,5.)
	for s in [-1,1]:
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(x+s*19,h-28),
			Vector2(x+s*4,h-14),Vector2(x+s*18,h-6)]), BLACK)
	_dot(x,h,21)
	for s in [-1,1]:
		_dot(x+7*s,h,7,WHITE)
		if "quiet" in m:
			_line(x+7*s-5,h,x+7*s+4,h)
		else:
			_dot(x+7*s+3,h-2,3)
		for j in [-1,1]:
			_line(x+s*14,h+7,x+s*29,h+6+j*4,1.5)
	if "smile" in m or beat==2:
		canvas.draw_arc(Vector2(x,h+6),7,.2,2.8,14,WHITE,2.,true)
	if "hat" in m:
		_line(x-23,h-18,x+23,h-18,4.)
		_dot(x,h-23,10)
	if "alone" not in m:
		var y = 68 + [3,-5,1][beat]
		_line(163,y+6,166,94,9.)
		_line(165,92,151,98,4.)
		_line(165,92,178,98,4.)
		_line(163,y+13,137,y+[-1,-15,10][beat],4.)
		canvas.draw_arc(Vector2(177,84),11,-1.,3.,18,BLACK,2.,true)
		for s in [-1,1]:
			_dot(164+10*s,y-10,8)
		_dot(161,y,14)
		_dot(161,y,12,WHITE)
		_dot(155,y-3,2.5)
		_dot(147,y+2,4)
	if "heart" in m:
		_heart(98,42,.62)
	if "brick" in m:
		_brick([123,108,98][beat], 29 if "flight" in m or "high" in m else (68 if "paper" in m else 90))
		if "two" in m:
			_brick(98,51)
	if "flower" in m or "music" in m:
		_line(142,36,142,16)
		_dot(138,36,5)
		if "flower" in m:
			for i in 5:
				_dot(142+cos(i*TAU/5)*5,16+sin(i*TAU/5)*5,4,RED)
