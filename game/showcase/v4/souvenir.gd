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
var freight_badge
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
var player_box
var pegs = []
var keys = []
var bells = []
var scan
var select
var struck = -1
var last_score = PackedByteArray()
var played = [0, 0]
var drive = []
var rods = []
var card
var ivory
var brass
var jade
var dark


func enamel(tone):
	var finish = StandardMaterial3D.new()
	finish.albedo_color = Color(tone)
	finish.emission_enabled = true
	finish.emission = Color(tone) * .52
	finish.roughness = .42
	return finish


func colour(node, finish):
	for mesh in node.get_children():
		if mesh is MeshInstance3D:
			mesh.material_override = finish
	return node


func gear(h, x, radius, teeth):
	var axle = Node3D.new()
	player_box.add_child(axle)
	axle.position = Vector3(x, .81, .085)
	drive.append(axle)
	var rim = TorusMesh.new()
	rim.inner_radius = radius * .78
	rim.outer_radius = radius
	var wheel = MeshInstance3D.new()
	wheel.mesh = rim
	wheel.rotation.x = PI * .5
	wheel.material_override = brass
	axle.add_child(wheel)
	for tooth in teeth:
		var angle = TAU * tooth / teeth
		var centre = Vector2.from_angle(angle) * radius
		var block = colour(h.box(axle, centre.x, centre.y, 0, .037, .026, .025), brass)
		block.rotation.z = angle
	for i in 3:
		colour(h.box(axle, 0, 0, 0, radius * 1.7, .016, .012), brass).rotation.z = PI * i / 3.
	colour(h.ball(axle, 0, 0, .021, .076, .076, .046), ivory)
	colour(h.ball(axle, 0, 0, .039, .038, .038, .032), dark)


func inlay(h):
	ivory = enamel("fce5ab")
	brass = enamel("e7a349")
	jade = enamel("43e6ca")
	dark = enamel("22181e")
	gear(h, -.6, .158, 16)
	gear(h, .6, .158, 16)
	for i in 13:
		var x = (i - 6) * .059
		var length = .13 + .21 * sin(PI * (i + 1) / 14.)
		var pipe = colour(h.box(player_box, x, .64 + length * .5, .048, .041, length, .031), brass)
		rods.append(pipe)
		colour(h.box(player_box, x, .64 + length, .055, .047, .02, .047), ivory)
	for side in [-1, 1]:
		colour(h.box(player_box, side * .81, .81, .05, .014, .432, .016), brass)
		for y in [.594, 1.026]:
			colour(h.box(player_box, side * .81, y, .05, .063, .063, .02), ivory).rotation.z = (
				PI * .25
			)
	colour(h.box(player_box, 0, -.355, .032, 1.53, .153, .046), dark)
	for y in [-.423, -.288]:
		colour(h.box(player_box, 0, y, .057, 1.54, .009, .009), brass)
	card = h.title(player_box, "MUSIC", Vector3(0, -.353, .059), 1.43)
	card.pixel_size = .00083
	card.modulate = Color("ffe4a3")
	card.outline_size = 2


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
		keys.append(h.box(modules[5], (j - 6) * .045, -.292, .174, .041, .072, .021, "Pearl"))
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


func mechanism(h):
	player_box = Node3D.new()
	add_child(player_box)
	player_box.position = Vector3(0, -.81, .058)
	inlay(h)
	colour(h.box(player_box, 0, 0, 0, 1.69, .568, .118), dark)
	for pitch in 6:
		var label = h.title(
			player_box, str(pitch + 1), Vector3(-.788, (pitch - 2.5) * .069, .135), .032
		)
		label.modulate = Color("20131a")
		label.outline_size = 0
		label.pixel_size = .00086
	for signum in [-1., 1.]:
		h.box(player_box, 0, signum * .267, .066, 1.68, .034, .052, "Gold")
		h.box(player_box, signum * .72, .29, 0, .07, .13, .08, "Gold")
		h.box(player_box, signum * .788, 0, .079, .071, .485, .086, "Pearl")
		for end in [-1., 1.]:
			h.ball(player_box, signum * .788, end * .212, .126, .041, .041, .028, "Gold")
	var socket = enamel("453136")
	for beat in 16:
		var x = (beat - 7.5) * .091
		if beat % 4 == 0:
			h.box(player_box, x - .044, 0, .064, .008, .447, .012, "Gold")
		for note in 6:
			var y = (note - 2.5) * .069
			colour(h.box(player_box, x, y, .066, .074, .049, .015), socket)
			for part in 2:
				var stud = h.ball(
					player_box,
					x + (part - .5) * .03,
					y,
					.091,
					.032,
					.036,
					.04,
					"Gold" if part == 0 else "Black"
				)
				pegs.append(colour(stud, brass if part == 0 else jade))
	for n in 6:
		var hz = 261.63 * pow(2., [0, 2, 4, 7, 9, 12][n] / 12.)
		bells.append([h.chime(player_box, hz), h.chime(player_box, hz * 2.)])
		keys[2 * n + 1].position.z = .195
	scan = colour(h.box(player_box, 0, 0, .122, .009, .493, .023, "Gold"), ivory)
	select = colour(h.box(player_box, 0, 0, .1, .08, .46, .012), jade)
	select.position.z = .075


func roll_music(jam):
	var enabled = jam and jam.home and jam.voices and modules[5].visible
	if not enabled and not player_box:
		return
	if not player_box:
		mechanism(get_parent())
	player_box.visible = bool(enabled)
	if not enabled:
		if struck >= 0:
			for pair in bells:
				for bell in pair:
					bell.stop()
		struck = -1
		for key in keys:
			key.position.y = -.292
		return
	var tick = floori(jam.clock / jam.STEP)
	for i in 2:
		drive[i].rotation.z = (1. - 2 * i) * jam.clock * .75
	for i in rods.size():
		var energized = jam.roll[tick % 16] & (1 << (i % 6))
		rods[i].position.y = .64 + rods[i].scale.y * .5 + (.025 if energized else 0.)
	card.text = (
		"BEAT %02d   ·   4B" % (jam.column + 1)
		if jam.editing
		else ("COUNTERPOINT" if jam.voices == 7 else "PIANOLA")
	)
	if not jam.listening:
		card.text = "QUIET"
	# Fold the pipework back as the other miniatures fill the same stage.
	for i in drive:
		i.visible = displayed == 32
	if player_box.get_meta("installed", -1) != displayed:
		player_box.set_meta("installed", displayed)
		for child in player_box.get_children():
			if child.position.y > .45:
				child.visible = displayed == 32
	var beat = tick % 16
	var fraction = fposmod(jam.clock / jam.STEP, 1.)
	scan.position.x = (beat - 7.5 + fraction - .5) * .091
	select.visible = jam.editing
	select.position.x = (jam.column - 7.5) * .091
	if jam.roll != last_score:
		last_score = jam.roll.duplicate()
		for i in 16:
			for n in 6:
				for part in 2:
					pegs[(i * 6 + n) * 2 + part].visible = bool(jam.roll[i + 16 * part] & (1 << n))
	var quiet = (
		not jam.listening
		or (jam.shared and jam.muted.has(jam.partner))
		or (jam.pressings.active >= 0 and not jam.editing and jam.voices != 7)
	)
	for n in 6:
		var down = false
		for part in 2:
			var bell = bells[n][part]
			if quiet or (part == 1 and jam.voices != 7):
				if bell.playing:
					bell.stop()
				continue
			if jam.roll[beat + 16 * part] & (1 << n):
				down = true
				if tick != struck:
					bell.play()
					played[part] += 1
		keys[n * 2 + 1].position.y = -.292 - (.024 * (1. - fraction) if down else 0.)
	struck = tick


func mount_badge(h):
	freight_badge = Node3D.new()
	add_child(freight_badge)
	freight_badge.position = Vector3(.713, .347, .222)
	for side in [-1, 1]:
		for j in 3:
			var feather = h.box(
				freight_badge, side * (.122 - .013 * j), .03 - .025 * j, 0,
				.135 - .026 * j, .019, .012, "Gold"
			)
			feather.rotation.z = side * .22
	h.ball(freight_badge, 0, 0, 0, .153, .153, .035, "Gold")
	h.ball(freight_badge, 0, 0, .016, .126, .126, .026, "Black")
	for j in 6:
		var a = j * TAU / 6.
		var petal = h.ball(freight_badge, .034 * cos(a), .034 * sin(a), .031, .046, .025, .012, "Pearl")
		petal.rotation.z = a
	h.ball(freight_badge, 0, 0, .042, .042, .042, .02, "Gold")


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
	var worked = s.has("installed") and bool(earned & 128)
	if worked and not freight_badge:
		mount_badge(get_parent())
	if freight_badge:
		freight_badge.visible = worked
		freight_badge.rotation.z = .058 * sin(phase * 2.)
	car.position = Vector3(.667 * sin(phase * .72), -.144, .176)
	needle.rotation.z = -phase * .46
	moon.position = Vector3(.56 + .051 * sin(phase), .216 + .044 * cos(phase), .131)
	var j = floori(phase * 2.) % 16
	var jam = s.get("instrument")
	roll_music(jam)
	if bits == 63 and j != last_note and j < 6 and not jam:
		notes[j].play()
	last_note = j
