extends Node3D
## A miniature street in a brass shadow box above the 4B night desk wall.
const PLACE = Vector3(.182, 11.79, -3.15)
const STOCK = [
	"lit tenements",
	"station clock",
	"elevated local",
	"roof garden",
	"moon and stars",
	"music mechanism"
]
var modules = []
var car
var needle
var moon
var notes = []
var lights = []
var previous = -1
var phase = 0.
var last_note = -1


func mount(h):
	h.add_child(self)
	position = PLACE
	rotation.y = PI * .5
	h.box(self, 0, 0, 0, 1.92, 1.02, .094)
	for s in [-1, 1]:
		h.box(self, 0, s * .488, .07, 1.92, .052, .129, "Gold")
		h.box(self, s * .935, 0, .07, .052, .98, .129, "Gold")
		h.box(self, 0, s * .449, .065, 1.8, .01, .06, "Pearl")
	h.title(self, "FOUR   •   B", Vector3(0, .362, .089), .67)
	for j in 6:
		var module = Node3D.new()
		add_child(module)
		modules.append(module)
		lights.append(h.ball(self, (j - 2.5) * .18, -.382, .088, .055, .055, .031, "Gold"))
		notes.append(h.chime(self, 261.63 * pow(2., [4, 7, 12, 9, 2, 0][j] / 12.)))
	for j in 10:
		var x = (j - 4.5) * .166
		var rows = [3, 4, 6, 3, 4, 5, 3, 2, 3, 4][j]
		h.box(modules[0], x, -.29 + rows * .033, .068, .147, rows * .066, .034, "Pearl")
		for k in rows:
			for side in [-1, 1]:
				h.box(
					modules[0],
					x + side * .032,
					-.26 + k * .065,
					.092,
					.041,
					.042,
					.01,
					"Gold" if (j + k + side) % 3 == 0 else "Black"
				)
	h.box(modules[1], -.42, .149, .134, .202, .258, .045)
	h.ball(modules[1], -.42, .181, .157, .172, .172, .029, "Gold")
	needle = h.box(modules[1], -.42, .181, .178, .017, .112, .014)
	h.box(modules[2], 0, -.232, .126, 1.72, .031, .034, "Gold")
	car = Node3D.new()
	modules[2].add_child(car)
	h.box(car, 0, 0, 0, .352, .116, .043)
	for j in 5:
		h.box(car, (j - 2) * .064, .009, .035, .046, .06, .024, "Gold")
	for s in [-1, 1]:
		h.ball(car, s * .118, -.061, .025, .054, .054, .034, "Pearl")
	for j in 5:
		var x = .137 + j * .062
		h.bar(modules[3], Vector3(x, -.087, .136), Vector3(x, .031, .136), .013, "Pearl")
		h.ball(modules[3], x, .054 + .028 * sin(j), .136, .086, .135, .043, "Gold")
	moon = Node3D.new()
	modules[4].add_child(moon)
	h.ball(moon, 0, 0, 0, .18, .18, .042)
	h.ball(moon, .04, .021, .017, .149, .15, .033, "Black")
	for j in 9:
		var x = -.753 + j * .182
		h.box(modules[4], x, .214 + .079 * sin(j * 5.), .105, .032, .032, .018, "Gold").rotation.z = .785
	for j in 13:
		h.box(modules[5], (j - 6) * .045, -.292, .174, .041, .072, .021, "Pearl")
		if j % 7 not in [2, 6]:
			h.box(modules[5], (j - 5.5) * .045, -.277, .193, .026, .04, .018)


func wind(delta, s):
	phase += delta
	if previous != s.stock:
		if previous >= 0 and s.stock > previous:
			notes[previous].play()
		previous = s.stock
		for i in 6:
			modules[i].visible = i < s.stock
	for i in 6:
		lights[i].visible = i < s.cases
	car.position = Vector3(.667 * sin(phase * .72), -.144, .176)
	needle.rotation.z = -phase * .46
	moon.position = Vector3(.56 + .051 * sin(phase), .216 + .044 * cos(phase), .131)
	var j = floori(phase * 2.) % 16
	if s.stock == 6 and j != last_note and j < 6:
		notes[j].play()
	last_note = j
