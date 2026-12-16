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
const BOTANIST = [
	"THE CONSERVATORY", "28564b", ["Iris", "Marigold", "Moonflower"],
	"Show your cuttings to the gardener", "Three blooms for the last local.", "Tend", [0, 1, 2]
]
var garden
var public_hall = false
# The clerk changes. Work, letters, flower beds and freight belong to the desk.
var duty = -1
var duty_minute = 0.
var duty_card
var handover = 0.
var _clerks = {}
var _clerk_cues = []
const RELIEF_SECONDS = 1.1
const HOURS = ["06–14", "14–22", "22–06"]
const GARDENERS = ["Sprout", "Watering Can", "Moonflower"]
const PORTERS = ["Trunk", "Hatbox", "Mailbag"]
var freight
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
var envelope
var envelope_label
var ticket
var postmark


func show_letter(address):
	if not envelope:
		envelope = Node3D.new()
		add_child(envelope)
		box(envelope, 0, 0, 0, .51, .29, .033, "Pearl")
		for side in [-1, 1]:
			var flap = box(envelope, side * .124, .069, .021, .274, .009, .008)
			flap.rotation.z = side * .44
		ball(envelope, 0, .018, .028, .075, .075, .019, "Gold")
		envelope_label = title(envelope, address, Vector3(0, -.079, .021), .28)
		envelope_label.modulate = Color("2b1723")
		envelope_label.outline_size = 0
	envelope_label.text = address
	envelope_label.pixel_size = .28/(64.*maxi(1,address.length())*.81)
	envelope.show()


func stamp_letter(address):
	if envelope:
		envelope.hide()
	if not postmark:
		postmark = title(self, "", Vector3(marks[3].x+.86, .49, -2.507), .7)
		postmark.modulate = Color("79efdc")
		postmark.rotation.z = .09
	postmark.text = "FROM " + address
	postmark.pixel_size = .00133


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
	# Leave the turning circle into the shared laundry clear.
	if has_node("Annex"):
		marks[3].x = -.72
	kind = site.kind
	var hall = site.get("hall", "")
	card = BOTANIST if hall == "conservatory" else CARDS[kind]
	items = card[2]
	order = card[6].duplicate()
	if not hall and kind in [0, 3, 4, 11]:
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
	if hall:
		public_hall = true
		if hall == "conservatory":
			garden = preload("res://showcase/ward_bloom.gd").new()
			preload("res://showcase/ward_conservatory.gd").dress(self)
		else:
			preload("res://showcase/ward_porter.gd").dress(self)
		for j in marks.size():
			counter(j)
		if conductor.demo.get("stand"):
			_staff_station()
		else:
			keeper()
		if garden:
			garden.mount(self)
		freight = preload("res://showcase/ward_freight.gd").new()
		freight.mount(self)
		bake()
		return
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
	furnish(site)
	for s in [-1, 1]:
		block(0, 1.94, s * 4.65, 7.6, 4., .18, 4)
		var passage = s == -1
		var annex = s == 1 and has_node("Annex")
		if not passage and not annex:
			block(s * 3.8, 1.94, 0, .18, 4., 9.4, 4)
		guard(Vector3(0, 0, s * 4.65), Vector3(7.6, 4., .18))
		if not passage and not annex:
			guard(Vector3(s * 3.8, 0, 0), Vector3(.18, 4., 9.4))
		for y in [.13, 1.02, 3.32, 3.78]:
			if not annex or y > 3.:
				block(s * 3.66, y, -1.15 if passage else 0., .12, .089, 6.91 if passage else 9.21, 2)
			block(0, y, s * 4.5, 7.46, .089, .13, 2)
		for j in 12:
			if (not passage or j < 9) and (not annex or j > 3):
				block(s * 3.68, .54, (j - 5.5) * .75, .08, .84, .69, 1)
			block((j - 5.5) * .61, .54, s * 4.52, .57, .84, .08, 1)
		for j in 4:
			if (not passage or j > 0) and (not annex or j != 3):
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
	if not side and public_hall:
		# Leave the centre of the desk quiet behind the wages and post prompt.
		# The outer brass wings echo the clock over the station counter.
		for s in [-1, 1]:
			for i in 4:
				var length = .491 - .087 * i
				block(s * (1.202 - length * .5), .739 - i * .064, plaque.z - .04, length, .032, .048, 2)
	else:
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
	if garden:
		garden.plant(self, item, j)
	else:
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
			if public_hall:
				preload("res://showcase/ward_porter.gd").casework(self, item, j)
				return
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


# Use the shared civil time even if this player is watching a personal sky.
# The solo clock below the roof is the same one the street residents use.
func station_minute():
	var demo = conductor.demo
	var stand = demo.get("stand")
	if stand:
		var jam = stand.jam
		if jam.net and jam.seat and (jam.hosting or jam.latest >= 0) and not jam.message:
			return fposmod(jam.minute, 1440.)
		var table = demo.table
		if table.connected and table.mode != table.SOLO and table.packet_count > 0:
			return fposmod(table.state.minute, 1440.)
	return fposmod(demo.preview_clock.minute_of_day() + demo.errands.shifts.elapsed * .5, 1440.)


func _watch():
	return floori(fposmod(duty_minute - 360., 1440.) / 480.)


func _staff_station():
	# A sliding enamel tablet between the counter wings. Keep the stamp,
	# desk bell, envelope and punched job ticket clear.
	var p = marks[3]
	block(p.x, .707, p.z + .488, 1.323, .248, .096, 2)
	block(p.x, .707, p.z + .543, 1.268, .205, .024, 0)
	duty_card = signboard("", Vector3(p.x, .707, p.z + .561), 1.14)
	duty_card.name = "OnDuty"
	duty_minute = station_minute()
	_take_duty(_watch())


func _take_duty(index):
	if actor:
		actor.hide()
	duty = index
	# Build each relief only if the visitor stays to see it. Off-duty
	# puppets keep their rig but neither draw nor run their animation cues.
	var worker = GARDENERS[duty] if garden else PORTERS[duty]
	if not _clerks.has(duty):
		var room_cues = cues
		cues = []
		hands = []
		if duty == 0:
			keeper()
		else:
			_relief()
		actor.name = worker.replace(" ", "")
		_clerks[duty] = [actor, moving, hands, cues]
		cues = room_cues
	var rig = _clerks[duty]
	actor = rig[0]
	moving = rig[1]
	hands = rig[2]
	_clerk_cues = rig[3]
	actor.show()
	duty_card.text = worker.to_upper() + "   •   " + HOURS[duty]
	duty_card.pixel_size = 1.14 / (64. * .72 * duty_card.text.length())


func _change_watch(delta):
	duty_minute = station_minute()
	var next = _watch()
	if handover == 0. and duty != next:
		handover = RELIEF_SECONDS
	if handover > 0.:
		var half = RELIEF_SECONDS * .5
		var before = handover
		handover = maxf(0., handover - delta)
		if before > half and handover <= half and next != duty:
			_take_duty(next)
		var u = handover / RELIEF_SECONDS
		duty_card.scale.y = maxf(.02, smoothstep(.02, .24, absf(u - .5)))


func _clerk_pose():
	for i in range(_clerk_cues.size() - 1, -1, -1):
		_clerk_cues[i].call()
	# A bow, a duck through the counter and a spring up at the same mark.
	# The new clerk immediately inherits the pointing hand and any applause.
	var u = handover / RELIEF_SECONDS
	var height = smoothstep(.0, .385, absf(u - .5))
	var pop = .12 * sin(PI * clampf((.25 - u) * 4., 0., 1.))
	actor.scale = Vector3(1. + .14 * (1. - height), .04 + .96 * height + pop, 1.)
	actor.position.y = lerpf(.94, actor.position.y, height) + pop * .4
	actor.rotation.x = .34 * sin(TAU * (1. - u)) if handover > 0. else 0.
	if duty == 1:
		actor.rotation.z += .095 * sin(age * 2.4)
	elif duty == 2:
		actor.rotation.y = .21 * sin(age * 1.31)
		moving.rotation.z += .14 * sin(age * 1.78)


func _relief():
	actor = Node3D.new()
	add_child(actor)
	actor.position = marks[3]
	moving = Node3D.new()
	actor.add_child(moving)
	var depth = .295
	if garden and duty == 1:
		# Watering can with a black loop handle and tilting brass rose.
		box(actor, 0, .045, 0, .612, .62, .473, "Pearl")
		depth = .251
		for y in [-.256, .352]:
			box(actor, 0, y, 0, .665, .048, .501)
		moving.position = Vector3(-.271, -.034, 0)
		bar(moving, Vector3.ZERO, Vector3(-.309, .505, 0), .115)
		ball(moving, -.309, .505, 0, .241, .116, .19, "Gold").rotation.z = .55
		for y in [.02, .292]:
			bar(actor, Vector3(.30, y, 0), Vector3(.495, y, 0), .061)
		bar(actor, Vector3(.495, .02, 0), Vector3(.495, .292, 0), .061)
	elif garden:
		# The night gardener opens like the flowers in the third bed.
		moving.position = Vector3(0, .129, -.087)
		for i in 8:
			var angle = i * TAU / 8.
			var petal = Vector3.UP.rotated(Vector3.BACK, angle) * .349
			ball(moving, petal.x, petal.y, 0, .257, .36, .175).rotation.z = angle
		ball(actor, 0, .129, 0, .646, .654, .491, "Black")
		ball(actor, 0, .129, .068, .581, .576, .427)
		for s in [-1, 1]:
			ball(actor, .167 * s, -.222, 0, .429, .152, .24, "Black").rotation.z = s * .38
	elif duty == 1:
		# The porter's round hatbox wears a lid wider than its shoulders.
		ball(actor, 0, .04, 0, .864, .685, .59)
		ball(actor, 0, -.213, 0, .835, .108, .517, "Black")
		moving.position.y = .333
		ball(moving, 0, 0, 0, .98, .123, .669, "Black")
		ball(moving, 0, .091, 0, .608, .168, .416, "Gold")
		ball(moving, 0, .186, 0, .113, .084, .095, "Black")
	else:
		# Bulging night mail with tied ears, drawstring and a sealed letter.
		ball(actor, 0, .042, 0, .681, .798, .594)
		moving.position.y = .416
		for s in [-1, 1]:
			ball(moving, s * .108, .12, 0, .156, .33, .208).rotation.z = -.705 * s
		ball(moving, 0, 0, 0, .4, .093, .397, "Black")
		box(actor, 0, -.178, .256, .252, .154, .025)
		box(actor, 0, -.178, .276, .225, .127, .021, "Pearl")
		for s in [-1, 1]:
			box(actor, s * .054, -.158, .291, .138, .013, .012).rotation.z = .57 * s
		ball(actor, 0, -.188, .303, .056, .056, .015, "Gold")
	face(actor, 0, .139, depth, 2.13)
	cast(actor, "Lip", Vector3(0, -.014, depth), .294)
	for s in [-1, 1]:
		hands.append(arm(actor, Vector3(s * .29, .017, .08), s, .78))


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
			if garden:
				garden.sprout(self, moving)
			else:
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
			if public_hall:
				preload("res://showcase/ward_porter.gd").uniform(self, actor, moving)
			else:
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
	if ticket:ticket.stamp(j)
	if kind == 10:
		bell_queue.clear()
		ring(j)
	else:
		clicked = j
		action = .53


func perform(delta, step, focus, shipment = null):
	if duty_card:
		_change_watch(delta)
	tick(delta)
	if freight:
		freight.update(shipment, delta)
	if garden:
		garden.advance(self, delta)
	if company:company.advance(delta)
	if ticket:ticket.advance(delta)
	action = maxf(0., action - delta)
	if not bell_queue.is_empty():
		beat_in -= delta
		if beat_in <= 0.:
			ring(bell_queue.pop_front())
			beat_in = .32 if bell_queue.size() % 2 else .19
	if kind == 10 and action > .28:
		step = clicked
	flourish = maxf(0., flourish - delta)
	if envelope and envelope.visible:
		envelope.position = Vector3(marks[3].x+.87, 1.27 + .035 * sin(age * 3.), -2.77)
		envelope.rotation.z = .08 * sin(age * 2.5)
	var joy = sin(flourish * PI / 2.3)
	actor.position.y = 1.42 + .026 * pulse + joy * .24 * absf(sin(age * 9.))
	actor.rotation.z = .065 * lift + joy * .21 * sin(age * 9.)
	moving.rotation.z = .15 * sin(age * 3.) + .23 * joy
	for i in hands.size():
		var point = step < 3 and (i == 0) == (marks[step].x < 0)
		hands[i].position.y = .1 + (.25 if point else 0.) + .062 * sin(age * 3. + i) + joy * .32
	if duty_card:
		_clerk_pose()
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

# The side door opens into an inhabited room within the same physics
# space. Use the workroom's material batches, lighting and collision.
var troupe = {}
var company
var lodging = -1
var keepsake
var keepsake_at = Vector3(-7.69, 1.16, 3.22)
const ROOMS = ["The night nurse’s room", "The letterer’s studio", "The supper club", "The railway loft", "The winter garden", "The puppet booth"]
const FINDS = [
	["Turn the bedside clock", "Six o’clock. The little hand tucks itself back in.", "The alarm is asleep. Best leave it."],
	["Turn the sketch", "On the reverse, a portrait of the shopkeeper as a child.", "The child has drawn a moustache on the artist."],
	["Lift the pie cover", "One last slice. The fork has left a little note of thanks.", "The crumbs have arranged themselves into a smile."],
	["Throw the points"],
	["Work the pump"],
	["Call the nightingale"]
]


func furnish(site):
	lodging = site.lot % 3 if site.lot >= 0 else 3 + kind % 3
	# Opening spans z 2.38 to 4.12. The counter aisle stays clear.
	for span in [[-1.16, 7.08], [4.41, .58]]:
		block(-3.8, 1.94, span[0], .18, 4., span[1], 4)
		guard(Vector3(-3.8, 0, span[0]), Vector3(.18, 4., span[1]))
	for z in [2.36, 4.14]:
		block(-3.8, 1.32, z, .32, 2.64, .15, 1)
		block(-3.8, 1.34, z, .35, 2.65, .04, 2)
	block(-3.8, 3.26, 3.25, .22, 1.39, 1.8, 4)
	block(-3.8, 2.69, 3.25, .29, .32, 1.91, 0)
	signboard(ROOMS[lodging], Vector3(-3.64, 2.69, 3.25), 1.65, PI*.5)
	block(-6.25, -.13, 1.45, 5.04, .24, 6.38, 1)
	guard(Vector3(-6.25, -.25, 1.45), Vector3(5.04, .25, 6.38))
	block(-6.25, 3.93, 1.45, 5., .22, 6.4, 6)
	for z in [-1.69, 4.61]:
		block(-6.25, 1.94, z, 5., 4., .16, 4)
		guard(Vector3(-6.25, 0, z), Vector3(5., 4., .16))
		for y in [.2, .86, 3.52]:
			block(-6.25, y, z + (.1 if z < 0 else -.1), 5., .07, .09, 2)
	block(-8.69, 1.94, 1.45, .18, 4., 6.4, 4)
	guard(Vector3(-8.69, 0, 1.45), Vector3(.18, 4., 6.4))
	for j in 22:
		block(-6.25, -.009, -1.46 + .275*j, 4.84, .019, .269, 1 if j%5 else 6)
	for j in 4:
		block(-6.1, .005 + j*.003, 1.62, 3.22-j*.16, .01, 3.7-j*.16, [0,2,3,4][j])
	# Overlooking the elevated line.
	block(-6.32, 2.16, -1.55, 2.6, 2.51, .1, 0)
	for i in 5:
		for j in 3:
			block(-7.29+i*.485, 1.43+j*.74, -1.48, .435, .68, .04, 5 if (site.seed+i+j)%4 else 6)
	for i in 2:
		for j in 6:
			block(-7.85+2.49*i+.107*j,2.18,-1.34+.047*(j%2),.122,2.8,.12,4 if j%2 else 6)
	if lodging >= 3:
		light(Vector3(-6.25,2.84,1.97),["ffc18d","a1ffd0","ffd8be"][lodging-3],.82)
		company = preload("res://showcase/ward_company.gd").new()
		company.build(self,site,troupe)
		return
	# Sideboard, shade, and a keepsake within reach.
	block(-7.97, .52, 3.2, 1.02, 1.04, 2.14, 1)
	guard(Vector3(-7.97, 0, 3.2),Vector3(1.02,1.04,2.14))
	for j in 3:
		block(-7.43, .21+.29*j, 3.2, .055,.256,2.,6)
		for z in [2.69,3.71]:
			block(-7.37,.21+.29*j,z,.074,.059,.16,2)
	block(-7.95,1.44,3.97,.05,.82,.05,2)
	block(-7.95,1.85,3.97,.49,.34,.49,5)
	light(Vector3(-7.33,1.84,3.84),"ffba74",1.6)
	light(Vector3(-6.27,2.53,-.75),"cee3ff",1.45)
	keepsake = Node3D.new()
	add_child(keepsake)
	keepsake.position = keepsake_at
	match lodging:
		0:
			for x in [-8.19,-5.98]:
				for z in [-.83,.46]:
					block(x,.46,z,.1,.92,.1,2)
				for j in 9:
					block(x,.74,-.8+j*.15,.052,.46,.049,2)
				block(x,.99,-.18,.09,.08,1.4,2)
			block(-7.08,.48,-.18,2.19,.34,1.35,3)
			block(-7.85,.73,-.18,.53,.16,.92,3)
			block(-6.77,.64,-.18,1.52,.15,1.47,6)
			for j in 5:
				block(-7.35+.287*j,.72,-.18,.03,.016,1.47,2)
			guard(Vector3(-7.08,0,-.18),Vector3(2.4,.94,1.53))
			# The night shift sleeps through daylight. A pair of slippers
			# and a folded uniform wait at the foot of the bed.
			for x in [-7.48,-7.21]:
				ball(self,x,.054,.93,.21,.09,.41)
				ball(self,x,.115,.85,.19,.104,.24,"Pearl")
			block(-5.09,2.21,-1.21,.04,.16,.24,2)
			block(-5.09,1.6,-1.11,.67,1.09,.1,3)
			for side in [-1,1]:
				block(-5.09+side*.39,1.82,-1.1,.145,.54,.15,3)
				block(-5.09+side*.14,1.41,-1.045,.18,.19,.025,6)
			for j in 4:
				block(-5.09,1.9-.14*j,-1.04,.048,.044,.02,0)
			ball(keepsake,0,.085,0,.16,.39,.39)
			ball(keepsake,.043,.085,0,.11,.32,.32,"Pearl")
			box(keepsake,.102,.143,0,.012,.118,.019)
			box(keepsake,.102,.042,0,.013,.091,.028)
			for side in [-1,1]:
				ball(keepsake,0,.263,side*.123,.11,.09,.13,"Gold")
		1:
			for i in 7:
				var x = -7.92+i*.51
				block(x,1.95,-.81,.047,2.35,.047,1)
				block(x,1.63+sin(i)*.25,-.75,.47,.66,.057,3)
				for j in 6:
					block(x-.17+.066*j,1.56+sin(i)*.25,-.71,.059,.18+.17*sin(i+j),.027,0 if j%3 else 4)
			guard(Vector3(-6.38,0,-.8),Vector3(3.7,1.95,.23))
			# Ink table with a wet proof, pen tray and jars.
			block(-6.31,.81,-.43,3.38,.11,.85,1)
			guard(Vector3(-6.31,0,-.43),Vector3(3.38,.89,.85))
			for x in [-7.8,-4.82]:
				for z in [-.68,-.16]:
					block(x,.42,z,.083,.84,.083,1)
			for i in 3:
				block(-6.9+.51*i,.88,-.38,.45,.026,.56,3)
				for j in 5:
					block(-6.97+.51*i,.897,-.56+.086*j,.26,.008,.027,0)
				ball(self,-5.48+.21*i,.96,-.38,.18,.19,.18)
				box(self,-5.48+.21*i,1.17,-.38,.017,.33,.023,"Pearl").rotation.z = .15*i
			box(keepsake,0,.177,0,.06,.57,.48)
			for side in [-1,1]:
				box(keepsake,side*.035,.177,0,.018,.51,.42,"Pearl")
				ball(keepsake,side*.055,.21,0,.052,.295,.269,"Black")
				box(keepsake,side*.067,.035,0,.04,.066,.294,"Black")
				for j in [-1,1]:
					ball(keepsake,side*.081,.22,.045*j,.018,.068,.05,"Pearl")
					if side < 0:
						ball(keepsake,-.084,.163,.031*j,.016,.029,.071,"Pearl").rotation.x = j*.28
		2:
			block(-6.3,.81,-.21,3.15,.12,1.49,1)
			guard(Vector3(-6.3,0,-.21),Vector3(3.21,.94,1.52))
			for x in [-7.54,-6.34,-5.14]:
				for z in [-.75,.28]:
					block(x,.4,z,.086,.8,.086,2)
					ball(self,x,.884,z,.44,.046,.44,"Pearl")
					ball(self,x+.23,.96,z,.14,.19,.14,"Gold")
				for z in [-1.21,.92]:
					block(x,.47,z,.55,.09,.48,4)
					var back = z + (.22 if z>0 else -.22)
					for dx in [-.21,.21]:
						block(x+dx,.52,back,.047,1.04,.046,1)
						block(x+dx,.23,2.*z-back,.047,.46,.046,1)
					for y in [.78,.96]:
						block(x,y,back,.47,.106,.048,2)
					guard(Vector3(x,0,z),Vector3(.55,1.03,.48))
			ball(self,-7.69,1.08,3.22,.51,.06,.51,"Pearl")
			for i in 6:
				block(-7.775+i*.03,1.132,3.22,.033,.06,.24-.036*i,1)
			ball(self,-7.73,1.184,3.22,.067,.066,.067,"Black")
			ball(keepsake,0,.025,0,.46,.246,.46,"Gold")
			ball(keepsake,0,.15,0,.073,.067,.073)
