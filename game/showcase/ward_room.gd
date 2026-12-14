extends "res://showcase/ink_stage.gd"
## Title, enamel, stock, handoff, receipt, verb, work order.
const CARDS = [
	[
		"VIOLET TIDE",
		"843f78",
		["Indigo", "Madder", "Saffron"],
		"Show the keeper your colour",
		"A dress the colour of rain.",
		"Mix",
		[0, 1]
	],
	[
		"POLAR ICE",
		"285768",
		["Brine", "Frost", "Ice block"],
		"Ring up the ice wagon",
		"Cold enough for July.",
		"Load",
		[0, 1, 2]
	],
	[
		"SPINE & SON",
		"913d2c",
		["Sew", "Glue", "Gild"],
		"Deliver the first edition",
		"The last page comes first.",
		"Bind",
		[0, 1, 2]
	],
	[
		"LAST CUP",
		"88502d",
		["Milk", "Coffee", "Sugar"],
		"Serve the keeper",
		"Somebody left a very small tip.",
		"Pour",
		[1, 0]
	],
	[
		"PIGEON POST",
		"294e68",
		["Queens", "Bronx", "Brooklyn"],
		"Send the night mail",
		"No return address. Again.",
		"Sort",
		[0, 2]
	],
	[
		"BIAS CUT",
		"356d58",
		["Pin", "Cut", "Stitch"],
		"Fit the keeper",
		"Two sleeves. Three arms.",
		"Tailor",
		[0, 1, 2]
	],
	[
		"BORROWED TIME",
		"57334f",
		["Hours", "Seconds", "Minutes"],
		"Start the clock",
		"It runs a minute behind tomorrow.",
		"Wind",
		[0, 2, 1]
	],
	[
		"SUNDAY BEST",
		"62717c",
		["Steam", "Starch", "Fold"],
		"Hand in the collars",
		"Stiff enough to stand alone.",
		"Press",
		[1, 0, 2]
	],
	[
		"LOST LETTERS",
		"6a4433",
		["1930", "1928", "1929"],
		"Close the file",
		"The postmark is still wet.",
		"File",
		[1, 2, 0]
	],
	[
		"NIGHT EDITION",
		"8d3134",
		["Paper", "Ink", "Type"],
		"Run the press",
		"Tomorrow sold out yesterday.",
		"Print",
		[2, 1, 0]
	],
	[
		"BLUE NOTE",
		"253661",
		["Low C", "High C", "G"],
		"Play it back",
		"The neighbours applaud through the wall.",
		"Play",
		[0, 2, 1]
	],
	[
		"LEFT LUGGAGE",
		"3e5e52",
		["Pier 9", "Pier 2", "Pier 5"],
		"Dispatch the trunk",
		"One passenger. Sixteen hats.",
		"Route",
		[0, 1]
	]
]
var marks = [
	Vector3(-2.78, 1.28, 1.32),
	Vector3(-2.78, 1.28, -1.15),
	Vector3(2.78, 1.28, -1.15),
	Vector3(0, 1.42, -3.03)
]
var card
var items
var order
var kind
var flourish = 0.
var actor
var moving
var signals = []
var hands = []
var stock = []
var clicked = -1
var action = 0.
var lots = {}
var mats = []
var notes_played = []
var encore = false
var bell_queue = []
var beat_in = 0.


func invite_back():
	encore = true
	order = [1, 2, 0, 2, 1]
	bell_queue = order.duplicate()
	beat_in = .65


func celebrate():
	flourish = 2.3
	if kind == 10:
		# Answer the player's arch with a syncopated turnaround.
		bell_queue = [0, 2, 1, 2, 0, 2, 1] if encore else order.duplicate()
		beat_in = .16


func ring(j):
	clicked = j
	action = .53
	notes_played[j].play()


func block(x, y, z, w, h, d, c, angle = 0.):
	if not lots.has(c):
		lots[c] = []
	lots[c].append(
		Transform3D(Basis(Vector3.UP, angle).scaled_local(Vector3(w, h, d)), Vector3(x, y, z))
	)


func bake():
	for i in lots:
		var node = MultiMeshInstance3D.new()
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = BoxMesh.new()
		mm.mesh.material = mats[i]
		mm.instance_count = lots[i].size()
		for j in lots[i].size():
			mm.set_instance_transform(j, lots[i][j])
		node.multimesh = mm
		add_child(node)
	lots.clear()


func signboard(words, at, w, yaw = 0.):
	var sign_text = title(self, words, at, w)
	sign_text.rotation.y = yaw
	sign_text.modulate = Color("ffe4ac")
	return sign_text


func light(at, tint, power):
	var bulb = OmniLight3D.new()
	bulb.position = at
	bulb.light_color = Color(tint)
	bulb.omni_range = 6.
	bulb.light_energy = power
	add_child(bulb)


func build(site):
	kind = site.kind
	card = CARDS[kind]
	items = card[2]
	order = card[6].duplicate()
	if kind in [0, 3, 4, 11]:
		order[1] = (order[0] + 1 + site.seed % 2) % 3
	var colors = ["211d23", "623d2d", "ba8851", "ece1bb", card[1], "ffc57e", "3a2928", "63ebcf"]
	for i in colors.size():
		var m = (
			MatLib
			. get_mat("brass" if i == 2 else ("wood_dark" if i in [1, 6] else "porcelain"))
			. duplicate()
		)
		m.albedo_color = Color(colors[i])
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 1.52 if i in [5, 7] else .12
		mats.append(m)
	block(0, -.13, 0, 7.6, .24, 9.4, 0)
	guard(Vector3(0, -.25, 0), Vector3(7.6, .25, 9.4))
	block(0, 4., 0, 7.6, .22, 9.4, 6)
	for x in 14:
		for z in 18:
			var tile = 3 if (x + z) % 2 == 0 else 0
			if kind % 3 == 1:
				tile = 4 if x in [1, 12] or z in [1, 16] else 3
			if kind % 3 == 2:
				tile = 1 if (x + site.seed) % 4 else 6
			block((x - 6.5) * .53, -.01, (z - 8.5) * .51, .523, .02, .504, tile)
	for s in [-1, 1]:
		block(0, 1.94, s * 4.65, 7.6, 4., .18, 4)
		block(s * 3.8, 1.94, 0, .18, 4., 9.4, 4)
		guard(Vector3(0, 0, s * 4.65), Vector3(7.6, 4., .18))
		guard(Vector3(s * 3.8, 0, 0), Vector3(.18, 4., 9.4))
		for y in [.13, 1.02, 3.32, 3.78]:
			block(s * 3.66, y, 0, .12, .089, 9.21, 2)
			block(0, y, s * 4.5, 7.46, .089, .13, 2)
		for j in 12:
			block(s * 3.68, .54, (j - 5.5) * .75, .08, .84, .69, 1)
			block((j - 5.5) * .61, .54, s * 4.52, .57, .84, .08, 1)
		for j in 4:
			block(s * 3.62, 1.94, 3. - 2. * j, .15, 3.88, .14, 6)
		for j in 3:
			var z = (j - 1) * 2.72
			block(0, 3.79, z, 7.4, .26, .19, 1)
			block(s * 1.36, 3.49, z, .047, .51, .047, 2)
			block(s * 1.36, 3.18, z, .51, .17, .51, 5)
			block(s * 1.36, 3.29, z, .59, .07, .59, 2)
		# Leaded window, pleated blinds and a brass radiator.
		block(s * 1.95, 1.95, 4.46, 1.69, 2., .12, 0)
		for j in 3:
			block(
				s * 1.95 + (j - 1) * .51, 2., 4.37, .46, 1.67, .045, 5 if (site.seed + j) % 3 else 4
			)
		for j in 7:
			block(s * 1.95, 2.91 - j * .12, 4.3, 1.67, .069, .09, 1)
		for j in 11:
			block(s * 1.95 + (j - 5) * .111, .54, 4.32, .081, .76, .19, 2)
		# Back stock is batched by surface, even when a shelf has dozens of tins.
		for j in 6:
			block(s * 2.51, .36 + j * .48, -4.21, 1.87, .064, .61, 1)
			for k in 7:
				var x = s * 2.51 + (k - 3) * .244
				var h = .17 + .035 * ((k * 7 + j + site.seed) % 7)
				block(
					x, .4 + j * .48 + h * .5, -4.12, .207, h, .32, [3, 6, 4, 2][(j + k + kind) % 4]
				)
				block(x, .45 + j * .48, -3.952, .132, .053, .017, 3 if k % 2 else 0)
		guard(Vector3(s * 2.51, 0, -4.2), Vector3(1.86, 2.96, .63))
	block(0, 1.29, 4.46, 1.79, 2.58, .19, 1)
	for x in [-.38, .38]:
		block(x, 1.37, 4.345, .67, 2.18, .055, 6)
		block(x, 1.75, 4.3, .54, .84, .05, 5)
		block(x * .39, 1.04, 4.25, .05, .33, .09, 2)
	signboard("STREET   •   " + site.address, Vector3(0, 2.83, 4.29), 2.07, PI)
	block(0, 2.96, -4.31, 3.21, .57, .28, 0)
	signboard(card[0], Vector3(0, 2.98, -4.14), 3.06)
	signboard("EST.  " + str(1874 + site.seed % 54), Vector3(0, 2.54, -4.18), 1.12)
	for j in marks.size():
		counter(j)
	decor()
	trade_trim()
	keeper()
	bake()
	light(Vector3(.3, 2.69, -1.9), "ffd4a8", 2.05)
	light(Vector3(-.6, 2.69, 2.1), "ffe0bf", 1.87)
	light(Vector3(2.94, 2.22, -2.71), "5bbac5", 1.68)


func counter(j):
	var p = marks[j]
	var side = j != 3
	var w = .94 if side else 2.66
	var d = 1.73 if side else 1.
	guard(Vector3(p.x, 0, p.z), Vector3(w, 1.02, d))
	for y in [.12, .49, .87, 1.]:
		block(p.x, y, p.z, w, .065, d, 2 if y in [.12, .87] else 1)
	block(p.x, .51, p.z, w - .1, .94, d - .1, 6)
	var front = Vector3.ZERO
	var yaw = 0.
	if side:
		front = Vector3.RIGHT * (-signf(p.x))
		yaw = front.x * PI * .5
	else:
		front = Vector3.BACK
	var plaque = Vector3(p.x, .72, p.z) + front * .507
	signboard(items[j] if side else "NIGHT SHIFT", plaque, 1.22, yaw)
	var bead = ball(self, plaque.x, .41, plaque.z, .09, .09, .09, "Gold")
	signals.append(bead)
	if not side:
		return
	var item = Node3D.new()
	add_child(item)
	item.position = p
	item.rotation.y = yaw
	stock.append(item)
	wares(item, j)
	for k in [-1, 1]:
		block(p.x, 1.122, p.z + k * .66, .51, .171, .171, 4 if k < 0 else 3)


func wares(item, j):
	match kind:
		0, 3:
			ball(item, 0, -.031, 0, .43, .4, .43)
			box(item, 0, .19, 0, .156, .143, .156, "Gold")
			box(item, 0, .28, 0, .21, .054, .21)
			ball(item, 0, 0, .19, .22, .19, .057, "Black")
		1:
			# Cut ice, with the two curved jaws of the ice tongs.
			for i in j+1:
				box(item, (i-j*.5)*.19, -.09, 0, .18, .26, .32, "Pearl")
			for side in [-1,1]:
				bar(item,Vector3(side*.12,.06,0),Vector3(side*.26,.19,0),.029)
				bar(item,Vector3(side*.26,.19,0),Vector3(-side*.12,.42,0),.029)
			ball(item,0,.347,0,.064,.064,.082,"Gold")
		4, 8:
			# Wax-sealed mail and bound year files.
			if kind==8:
				for i in j+1:
					box(item,0,-.185+i*.081,0,.66,.074,.38,"Gold")
			var lift_y = .08*(j+1) if kind==8 else 0.
			box(item,0,lift_y,0,.61,.419,.103,"Pearl")
			for side in [-1,1]:
				bar(item,Vector3(side*.3,lift_y+.19,.06),Vector3(0,lift_y-.04,.06),.016)
			ball(item,0,lift_y-.04,.074,.114,.114,.058,"Gold")
			box(item,.217,lift_y+.118,.065,.092,.109,.023)
		5:
			if j==0:
				ball(item,0,-.093,0,.49,.27,.38)
				for i in [-1,0,1]:
					var tip=Vector3(i*.2,.21-.04*i*i,0)
					bar(item,Vector3(i*.06,-.06,0),tip,.012)
					ball(item,tip.x,tip.y,0,.068,.068,.068,"Gold")
			elif j==1:
				for side in [-1,1]:
					cast(item,"Hoop",Vector3(side*.11,-.106,0),.17)
					bar(item,Vector3(side*.09,-.041,0),Vector3(-side*.17,.386,0),.043)
				ball(item,0,.11,.026,.075,.075,.061,"Gold")
			else:
				ball(item,0,0,0,.33,.51,.33)
				for y in [-.195,.195]:
					box(item,0,y,0,.37,.054,.37,"Gold")
				for i in 6:
					box(item,0,-.13+i*.052,.146,.246,.015,.032)
		11:
			box(item, 0, .01, 0, .59, .47, .39, "Pearl")
			box(item, 0, .01, 0, .062, .49, .411, "Gold")
			box(item, 0, .01, 0, .6, .059, .411, "Gold")
			cast(item, "Hoop", Vector3(0, .23, 0), .28)
		2, 7, 9:
			for layer in 4:
				var book = box(
					item,
					0,
					-.186 + .091 * layer,
					0,
					.62,
					.085,
					.39,
					"Pearl" if layer % 2 else "Gold"
				)
				book.rotation.y = sin(layer + j) * .2
		6:
			ball(item, 0, .049, 0, .61, .61, .132, "Gold")
			ball(item, 0, .049, .063, .52, .52, .043)
			box(item, 0, .14, .093, .028, .185, .022)
			box(item, .068, .049, .093, .14, .028, .022)
		10:
			bar(item, Vector3(0, -.19, 0), Vector3(0, .225, 0), .029)
			ball(item, -.086, -.132, 0, .23, .16, .088, "Black")
			box(item, .093, .22, 0, .194, .075, .048, "Gold")
	if kind == 10:
		notes_played.append(chime(item, [261.63, 523.25, 392.][j]))


func decor():
	# One wall is reserved for the trade's oversize equipment.
	var x = 3.38
	guard(Vector3(x, 0, 1.87), Vector3(.62, 2.15, 3.34))
	match kind:
		0, 5, 7:
			for j in 13:
				var z = .39 + j * .243
				block(x, 2.98, z, .64, .07, .062, 2)
				block(x - .19, 2.14 + .13 * sin(j), z, .09, 1.51, .221, [3, 4, 6][j % 3])
				block(x - .24, 1.47 + .13 * sin(j), z, .073, .085, .214, 2)
		1, 3:
			for j in 3:
				var z = .81 + j * 1.07
				block(x, 1.24, z, .54, 2.42, .99, 6)
				block(x - .3, 1.52, z, .081, 1.64, .91, 3)
				block(x - .35, 1.6, z, .058, 1.29, .77, 4)
				block(x - .4, 1.4, z - .29, .061, .57, .056, 2)
				for k in 4:
					block(x - .31, .33 + k * .076, z, .081, .027, .69, 2)
		4, 8, 11:
			for j in 7:
				for k in 5:
					var z = .61 + k * .613
					block(x, .36 + j * .37, z, .56, .344, .576, 6 if (j + k) % 3 else 1)
					block(x - .299, .4 + j * .37, z, .052, .095, .213, 3)
					block(x - .32, .29 + j * .37, z, .07, .044, .17, 2)
		6, 10:
			for j in 15:
				var z = .37 + j * .212
				var h = 1.5 + 1.61 * absf(cos(j * .257))
				block(x, h * .5, z, .31, h, .16, 2 if j % 3 else 6)
				block(x - .17, h - .29, z, .047, .176, .139, 0)
			for y in [.43, 1.12]:
				block(x - .235, y, 1.86, .1, .102, 3.29, 1)
		2, 9:
			for j in 4:
				block(x, .63 + j * .61, 1.87, .67, .081, 3.29, 1)
				for k in 17:
					block(
						x - .09,
						.92 + j * .61,
						.46 + k * .18,
						.39,
						.48,
						.156,
						[6, 4, 3, 1][(j + k) % 4]
					)
					block(x - .293, .96 + j * .61, .46 + k * .18, .026, .047, .158, 2)


func keeper():
	actor = Node3D.new()
	add_child(actor)
	actor.position = marks[3]
	var round_body = kind in [0, 3, 6, 10]
	if round_body:
		ball(actor, 0, .097, 0, .82, .82, .65)
	else:
		box(actor, 0, .09, 0, .79, .78, .55, "Pearl")
	moving = Node3D.new()
	actor.add_child(moving)
	moving.position.y = .51
	match kind:
		0:  # dye stopper
			box(moving, 0, .075, 0, .31, .21, .3, "Gold")
			ball(moving, 0, .22, 0, .44, .12, .44, "Black")
		1:
			for j in 5:
				box(moving, (j - 2) * .123, .055, 0, .101, .19 + .09 * sin(j), .37, "Gold")
		2, 9:
			for j in 3:
				box(moving, 0, j * .066, 0, .79, .065, .42, "Black" if j == 1 else "Gold").rotation.y = (
					.14 * j
				)
		3:
			cast(actor, "Hoop", Vector3(.44, .19, 0), .56)
			notes(actor, Vector3(-.31, .72, 0), .54)
			ball(moving, 0, 0, 0, .72, .108, .63, "Black")
		4, 8:
			box(moving, 0, .09, 0, .056, .39, .056)
			box(moving, .16, .21, 0, .33, .19, .079, "Gold")
		5, 7:
			for k in [-1, 1]:
				box(moving, k * .14, .025, 0, .31, .17, .31, "Gold").rotation.z = k * .32
		6:
			for k in [-1, 1]:
				ball(moving, k * .22, .009, 0, .29, .19, .24, "Gold")
		10:
			cast(moving, "Hat", Vector3.ZERO, .8)
			notes(actor, Vector3(.46, .48, .12), .63)
		11:
			cast(moving, "Hoop", Vector3.ZERO, .35)
			for s in [-1, 1]:
				box(actor, s * .317, .09, 0, .071, .795, .579, "Gold")
	var depth = .326 if round_body else .284
	face(actor, 0, .165, depth, 2.38)
	cast(actor, "Lip", Vector3(0, -.021, depth), .33)
	for s in [-1, 1]:
		hands.append(arm(actor, Vector3(s * .36, .02, 0), s, .81))


func task(step, progress):
	if step == 3:
		return "Return to the keeper"
	return "%s   %d/%d   •   %s" % [card[5], progress + 1, order.size(), items[step]]


func operate(j):
	if kind == 10:
		bell_queue.clear()
		ring(j)
	else:
		clicked = j
		action = .53


func perform(delta, step, focus):
	tick(delta)
	action = maxf(0., action - delta)
	if not bell_queue.is_empty():
		beat_in -= delta
		if beat_in <= 0.:
			ring(bell_queue.pop_front())
			beat_in = .32 if bell_queue.size() % 2 else .19
	if kind == 10 and action > .28:
		step = clicked
	flourish = maxf(0., flourish - delta)
	var joy = sin(flourish * PI / 2.3)
	actor.position.y = 1.42 + .026 * pulse + joy * .24 * absf(sin(age * 9.))
	actor.rotation.z = .065 * lift + joy * .21 * sin(age * 9.)
	moving.rotation.z = .15 * sin(age * 3.) + .23 * joy
	for i in hands.size():
		var point = step < 3 and (i == 0) == (marks[step].x < 0)
		hands[i].position.y = .1 + (.25 if point else 0.) + .062 * sin(age * 3. + i) + joy * .32
	for i in signals.size():
		signals[i].scale = Vector3.ONE * (.16 + .03 * pulse if i == step else .061)
		if i == 3:
			continue
		stock[i].position.y = (
			1.31
			+ (.07 + .055 * sin(age * 4.) if step == i else 0.)
			+ (.34 * sin(action * PI / .53) if clicked == i else 0.)
		)
		stock[i].rotation.z = .13 * sin(age * 3.) if i == focus else 0.


func trade_trim():
	# Raise the working silhouette above the counters without pinching the aisle.
	for s in [-1, 1]:
		match kind:
			0, 5, 7:
				block(s * 2.13, 3.11, 0, .055, .064, 6.37, 2)
				for i in 9:
					var z = i * .68 - 2.71
					var end = 2.32 + .13 * sin(i * 1.7)
					block(s * 2.13, 3., z, .066, .22, .08, 1)
					if kind == 7:
						block(s * 2.13, 2.62, z, .054, .62, .39, 3)
						block(s * 2.13, 2.83, z, .064, .23, .626, 3)
					elif kind == 5:
						block(s * 2.13, 2.72, z, .066, .36, .48, 1 if i % 2 else 6)
						for j in [-1, 1]:
							block(s * 2.13, 2.44, z + .135 * j, .061, .32, .194, 1 if i % 2 else 6)
					else:
						block(s * 2.13, 2.67, z, .056, .64, .59, [6, 3, 4][i % 3])
						for j in 5:
							block(s * 2.13, end, z - .22 + j * .11, .063, .17, .064, 2)
			2, 8, 9:
				for j in 6:
					var z = 2.87 - 1.06 * j
					block(s * 2.08, 2.86, z, .04, .99, .036, 2)
					block(s * 2.08, 2.45, z, .85, .53, .073, 3)
					for line in 5:
						block(
							s * 2.08,
							2.61 - line * .078,
							z + .041,
							.57,
							.031,
							.018,
							0 if line else 4
						)
				if kind == 9:
					for i in 19:
						block(s * 1.68, 3.4, i * .32 - 3., .28, .31, .218, 3 if i % 3 else 2)
			1, 3:
				for i in 8:
					block(s * 2.54, 2.57, i * .76 - 2.72, .18, .53, .32, 6)
					block(s * 2.54, 2.24, i * .76 - 2.72, .16, .14, .22, 2)
				for i in 3:
					block(s * (2.42 + .13 * i), 2.89, 0, .097, .098, 6.4, 2 if kind == 3 else 7)
			4, 11:
				for i in 12:
					var z = i * .49 - 2.9
					block(s * 2., 3.07, z, .1, .1, .45, 2)
					block(s * 2., 2.84, z, .027, .46, .024, 0)
					block(s * 2., 2.51, z, .394, .311, .042, 3 if kind == 4 else 1)
					block(s * 2., 2.52, z + .026, .299, .047, .019, 4 if kind == 4 else 3)
			6, 10:
				for j in 13:
					var x = 1.12 + .159 * j
					var h = .58 + .49 * absf(sin(j * .37))
					block(s * x, 3.68 - h * .5, -2.42, .129, h, .213, 2 if kind == 6 else 3)
					if kind == 10 and j % 7 not in [0, 3]:
						block(s * (x - .079), 3.35, -2.28, .074, .54, .128, 0)
		if kind in [2, 3, 6, 10]:
			for j in 14:
				var x = 1.34 + .134 * j
				block(s * x, 2.6 + .37 * sin(j * .24), -3.6, .144, .83, .18, 4 if j % 2 else 6)
	# Additional job-specific inlays along the walkway.
	for i in 21:
		for s in [-1, 1]:
			block(s * 1.06, .005, (i - 10) * .346, .073, .006, .28, 2 if i % 3 else 4)
