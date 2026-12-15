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
var headlamp
var needle
var moon
var notes = []
var lights = []
var accents = []
var pendulum
var mobile
var engine
var disc
var displayed = -1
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
	headlamp = h.ball(car, .163, -.026, .034, .031, .031, .027, "Gold")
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

	flat_details(h)


func flat_details(h):
	# Each miniature has a life-size echo in the room, relative to the 4B floor.
	var room = Node3D.new()
	add_child(room)
	room.transform = (
		transform.affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(3., 3 * h.H, 0.))
	)
	for i in 6:
		var group = Node3D.new()
		room.add_child(group)
		group.hide()
		accents.append(group)
	# A strip of illuminated paper houses on the sill.
	for j in 11:
		var x = (j - 5) * .16
		var high = .14 + .049 * ((j * 7) % 5)
		h.box(accents[0], x, .99 + high * .5, -7.01, .15, high, .087)
		for r in floori(high / .065):
			for side in [-1, 1]:
				h.box(
					accents[0],
					x + side * .033,
					1.028 + r * .065,
					-6.96,
					.033,
					.041,
					.009,
					"Gold" if (r + j) % 3 else "Pearl"
				)
	# A long-case wall clock over the bed.
	var clock = accents[1]
	clock.position = Vector3(-2.25, 2.03, -7.33)
	h.box(clock, 0, -.27, 0, .39, .94, .19)
	h.box(clock, 0, -.35, .1, .31, .67, .018, "Gold")
	h.box(clock, 0, -.35, .115, .254, .63, .012)
	pendulum = Node3D.new()
	clock.add_child(pendulum)
	h.box(pendulum, 0, -.29, .135, .021, .56, .015, "Gold")
	h.ball(pendulum, 0, -.555, .14, .136, .136, .023, "Gold")
	h.ball(clock, 0, 0, .144, .58, .58, .11, "Gold")
	h.ball(clock, 0, 0, .183, .524, .524, .082, "Pearl")
	for j in 12:
		var a = j * TAU / 12.
		h.box(clock, .215 * sin(a), .215 * cos(a), .229, .026, .035, .009).rotation.z = -a
	h.box(clock, 0, .09, .235, .017, .18, .01)
	h.box(clock, -.065, 0, .236, .13, .018, .011)
	# An electric toy train on the valance.
	var rail = accents[2]
	rail.position = Vector3(0, 2.884, -7.11)
	h.box(rail, 0, 0, 0, 2.1, .04, .14, "Gold")
	engine = Node3D.new()
	rail.add_child(engine)
	for j in 3:
		h.box(engine, (j - 1) * .23, .115, 0, .212, .143, .1)
		for k in 3:
			h.box(engine, (j - 1) * .23 + (k - 1) * .051, .131, .055, .032, .048, .01, "Pearl")
		for d in [-1, 1]:
			h.ball(engine, (j - 1) * .23 + .065 * d, .05, .04, .055, .055, .03, "Gold")
	var plant = accents[3]
	plant.position = Vector3(1.78, .996, -4.18)
	h.ball(plant, 0, .115, 0, .311, .241, .31, "Gold")
	for j in 9:
		var leaf = h.ball(
			plant,
			.15 * sin(j * 2.),
			.29 + .06 * cos(j),
			.124 * cos(j * 2.),
			.104,
			.34,
			.081,
			"Pearl"
		)
		leaf.rotation.z = -.9 * sin(j * 2.)
	mobile = accents[4]
	mobile.position = Vector3(-1.51, 3.16, -4.72)
	h.box(mobile, 0, -.215, 0, .013, .43, .013, "Gold")
	h.box(mobile, 0, -.42, 0, 1.04, .021, .023, "Gold")
	for j in 5:
		var length = .18 + .13 * (j % 3)
		var x = (j - 2) * .24
		h.box(mobile, x, -.42 - length * .5, 0, .008, length, .01, "Pearl")
		h.box(mobile, x, -.42 - length, 0, .111, .111, .042, "Gold").rotation.z = PI * .25
	# Turntable on the washstand.
	var deck = accents[5]
	deck.position = Vector3(2.49, .991, -4.19)
	h.box(deck, 0, .064, 0, .415, .127, .42)
	h.box(deck, 0, .116, 0, .425, .021, .43, "Gold")
	disc = Node3D.new()
	deck.add_child(disc)
	h.ball(disc, 0, .143, 0, .359, .026, .359)
	h.ball(disc, 0, .156, 0, .127, .009, .127, "Pearl")
	h.ball(disc, .036, .161, 0, .024, .009, .024, "Gold")
	h.bar(deck, Vector3(.17, .19, -.15), Vector3(.09, .166, .07), .021, "Gold")


func wind(delta, s):
	phase += delta
	var bits = s.get("installed", (1 << s.stock) - 1)
	var earned = s.get("stamps", (1 << s.cases) - 1)
	for i in 6:
		var bit = 1 << i
		modules[i].visible = bool(bits & bit)
		lights[i].visible = bool(earned & bit)
		if displayed >= 0 and bits & bit and not displayed & bit:
			notes[i].play()
	displayed = bits
	for j in accents.size():
		accents[j].visible = s.has("installed") and bool(bits & (1 << j))
	pendulum.rotation.z = .22 * sin(phase * 3.)
	mobile.rotation.y = phase * .55
	engine.position.x = .65 * sin(phase * .77)
	disc.rotation.y = phase * 4.
	headlamp.visible = bool(earned & 64)
	car.position = Vector3(.667 * sin(phase * .72), -.144, .176)
	needle.rotation.z = -phase * .46
	moon.position = Vector3(.56 + .051 * sin(phase), .216 + .044 * cos(phase), .131)
	var j = floori(phase * 2.) % 16
	if bits == 63 and j != last_note and j < 6:
		notes[j].play()
	last_note = j
