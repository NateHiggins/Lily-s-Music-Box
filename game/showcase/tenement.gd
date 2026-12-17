extends "res://showcase/ink_stage.gd"
## A separate acoustic set below the street. One continuous stair serves all floors.
const Dream = preload("res://showcase/dream_reel.gd")
const H = 3.4
const FLATS = [[1, -3.], [3, -3.], [1, 3.], [4, 3.], [2, 3.], [5, 3.], [3, 3.]]
const TINT = ["8b6461", "5f785f", "786086", "7f624c", "475970", "805951", "526f6e"]
const STOCK = [
	"35201c",
	"734332",
	"b18a46",
	"61352a",
	"205354",
	"ecd298",
	"291e26",
	"903b36",
	"bb9c70",
	"edd69f",
	"433936",
	"645744"
]
var lots = {}
var cell: Node3D
var rings = []
var shop
var prize_wall
var prize_hint = ""
var reel = Dream.new()
var rehearsal = 0
var open_case = 0
var partner_case = -1
var at_both_phones = false
var partner_key = "F7"
var manual_stop = false
var has_visited = false
var call_lights = []
var active = false
var stops = 0
var travel = -1.
var start_at = Vector3.ZERO
var end_at = Vector3.ZERO
var address = -1
var door = false
var near_lift = false
var message = ""
var hold = 0.
var clock = 0.
var built = false
var landing
var chime_player = AudioStreamPlayer.new()
var cues_layer = CanvasLayer.new()
var props = []
var light_nodes = []
var exterior = preload("res://showcase/ward_detail.gd").new()
var gate
var threshold
var edge
var shell
var player


func install(host, world):
	shop = host
	player = host.player
	conductor = host.get_parent().orchestra
	world.add_child(self)
	name = "OrisonNightFlats"
	global_position = Vector3(0, -84, 0)
	retire_interiors(world)
	threshold = world.get_node("StreetBoundaries")
	edge = threshold.get_node("CityEdgeMist")
	edge.manual_clock = true
	var wall = threshold.get_node("TemporaryExteriorLimit")
	wall.scale = Vector3.ONE * (255. / 205.)
	wall.set_meta("radius_m", 255.)
	gate = threshold.global_position
	exterior.install(threshold, player, conductor)
	exterior.calls.install(self)
	light_entry()
	add_child(chime_player)
	chime_player.stream = preload("res://assets/audio/freesound/processed/objects/book_tap.ogg")
	add_child(cues_layer)
	cues_layer.layer = 124
	cues_layer.add_child(reel)
	reel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reel.returned.connect(_answered)
	print("ORISON ENTRY ", host.bar.to_local(gate))
	hide()


func brick(at, sz, key, solid = false, spin = Vector3.ZERO):
	var xf = Transform3D(Basis.from_euler(spin), at)
	if not lots.has(key):
		lots[key] = []
	lots[key].append(xf.scaled_local(sz))
	if solid:
		var shape = CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = sz
		shape.transform = xf
		shell.add_child(shape)


func block(x, y, z, w, h, d, k, c = false):
	brick(Vector3(x, y, z), Vector3(w, h, d), k, c)


func gild(at, w):
	brick(at, Vector3(w, .067, .06), 0)
	for i in 15:
		if sin(at.y * 14. + at.z + float(i) * 16.) > -.6:
			brick(
				at + Vector3(w * ((i + .5) / 15. - .5), .007, .029), Vector3(w / 15., .045, .024), 2
			)


func script(words, at, width, yaw = 0.):
	var label = title(self, words, at, width)
	label.rotation.y = yaw
	label.modulate = Color("ffd990")
	label.no_depth_test = false
	label.visibility_range_end = 18.
	label.outline_size = 9
	return label


func light(at, colour, power, reach):
	var bulb = OmniLight3D.new()
	bulb.position = at
	bulb.light_color = Color(colour)
	bulb.omni_range = reach
	bulb.light_energy = power
	bulb.light_specular = .4
	add_child(bulb)
	light_nodes.append(bulb)


func build():
	built = true
	shell = StaticBody3D.new()
	add_child(shell)
	for n in 6:
		var y = n * H
		# Lacquered paneled halls with worn runner, cornice and narrow brass fillets.
		block(0, y - .09, 0, 12, .18, 3.4, 0, true)
		block(0, y + .005, 0, 11.9, .011, 1.56, 7)
		for side in [-1, 1]:
			block(0, y + .013, side * .68, 11.9, .006, .032, 2)
			block(side * 6, y + 1.6, 0, .16, 3.2, 3.48, 3, true)
			for j in 12:
				brick(
					Vector3(j - 5.5, y + .014, side * .56),
					Vector3(.093, .006, .093),
					8,
					false,
					Vector3(0, PI / 4, 0)
				)
		for s in [-3, 3]:
			var unit = FLATS.find([n, float(s)])
			if unit < 0:
				block(s, y + 1.6, -1.75, 6, 3.2, .18, 4, true)
				for t in [-2, -1, 0, 1, 2]:
					block(s + t, y + .58, -1.63, .88, 1.16, .09, 1)
					block(s + t, y + .61, -1.57, .71, .88, .05, 0)
				gild(Vector3(s, y + 1.2, -1.55), 5.92)
				if n == 0:
					block(s, 1.93, -1.6, 4.91, 1.15, .11, 0)
					script(
						"THE  ORISON" if s < 0 else "←   STAIR      LIFT   →",
						Vector3(s + .68 if s < 0 else s, 2.13, -1.526),
						3.16
					)
					if s > 0:
						script("NIGHT DESK     4B", Vector3(s, 1.7, -1.52), 2.55)
					else:
						landing = script(
							"NEXT   •   2A   MINA VALE", Vector3(s + .74, 1.7, -1.52), 3.12
						)
			else:
				flat(unit, s, y)
			block(s, y + 3.035, -1.55, 6, .23, .22, 1)
			gild(Vector3(s, y + 2.93, -1.45), 6.)
			block(s, y + 2.98, 0, .38, .37, .38, 9)
			block(s, y + 2.76, 0, .53, .07, .53, 2)
			light(Vector3(s, y + 2.42, 0), "ffcf9d", 3.2, 6.4)
		block(0, y + 1.61, 1.79, 4.8, 3.22, .18, 4, true)
		dress_hall(n, y)
		block(-.3, y + 1.26, 1.656, 1.98, 2.52, .16, 0)
		for dx in [-.78, .18]:
			block(dx, y + 1.3, 1.55, .86, 2.32, .055, 1)
			block(dx, y + 1.78, 1.508, .68, 1.08, .041, 10)
			for i in 5:
				block(dx - .3 + i * .15, y + 1.78, 1.478, .02, 1.07, .026, 2)
		script(
			"STREET" if n == 0 else "ORISON    •    " + str(n + 1),
			Vector3(-.31, y + 2.75, 1.62),
			1.96,
			PI
		)
		build_lift(n, y)
		stair(n, y)
		porter(n, y)
	block(0, H * 6 - .1, 0, 12, .18, 3.4, 1, true)
	# Lobby switchboard.
	for k in 21:
		block(-5.18 + k % 7 * .25, 1.35 + floori(k / 7.) * .24, -1.52, .21, .196, .12, 11)
		block(-5.18 + k % 7 * .25, 1.39 + floori(k / 7.) * .24, -1.45, .14, .022, .02, 2)
	cell = Node3D.new()
	add_child(cell)
	cell.position = Vector3(3., H * 3 + 1.4, -6.05)
	for i in 7:
		var ring = MeshInstance3D.new()
		ring.mesh = TorusMesh.new()
		ring.mesh.inner_radius = .69 + i * .105
		ring.mesh.outer_radius = .707 + i * .105
		var m = StandardMaterial3D.new()
		m.emission_enabled = true
		m.emission = Color.from_hsv(fposmod(.43 + i * .13, 1.), .68, 1.)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = m.emission.darkened(.46)
		m.emission_energy_multiplier = .44
		ring.material_override = m
		cell.add_child(ring)
		rings.append(ring)
		for t in 3 + i:
			var spore = ball(ring, 0, 0, 0, .045, .055, .045, "Pearl")
			spore.position = Vector3.RIGHT.rotated(Vector3.UP, t * TAU / (3 + i)) * (.35 + i * .052)
	var core = MeshInstance3D.new()
	core.mesh = SphereMesh.new()
	core.scale = Vector3.ONE * .55
	var moon = StandardMaterial3D.new()
	moon.albedo_color = Color("729798")
	moon.emission_enabled = true
	moon.emission = Color("305c60")
	moon.roughness = .72
	core.material_override = moon
	cell.add_child(core)
	face(cell, 0, .023, .273, 1.7)
	cast(cell, "Lip", Vector3(0, -.076, .266), .17)
	light(cell.position + Vector3(.46, .76, -.65), "50f3d4", .63, 2.1)
	bake()
	refresh()


func bake():
	for key in lots:
		var draw = MultiMeshInstance3D.new()
		var stock = (
			"brass"
			if key == 2
			else ("wood_dark" if key in [0, 1, 3] else ("porcelain" if key == 9 else "concrete"))
		)
		var m = MatLib.get_mat(stock).duplicate()
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.normal_scale = .28
		if key != 9:
			m.emission_enabled = true
			m.emission = Color(STOCK[key] if key < 12 else TINT[key - 12])
			m.emission_energy_multiplier = .085
		m.albedo_color = Color(STOCK[key] if key < 12 else TINT[key - 12])
		m.roughness = .36 if key == 2 else .78
		m.metallic = .62 if key == 2 else .04
		if key == 9:
			m.emission_enabled = true
			m.emission = Color("ffcb82")
			m.emission_energy_multiplier = 1.7
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = BoxMesh.new()
		mm.mesh.material = m
		mm.instance_count = lots[key].size()
		for k in mm.instance_count:
			mm.set_instance_transform(k, lots[key][k])
		draw.multimesh = mm
		add_child(draw)
	lots.clear()


func stair(n, y):
	# Single dogleg, ten treads per run. The continuous walking envelope follows the nosings.
	for x in [-5.98, -2.49]:
		block(x, y + 1.63, 4.11, .16, 3.46, 4.95, 3, true)
	block(-4.22, y + 1.62, 6.59, 3.48, 3.5, .16, 4, true)
	block(-4.22, y + 1.62, 5.84, 3.4, .16, 1.41, 1, true)
	light(Vector3(-4.2, y + 3.35, 5.71), "efb16f", 3.1, 5.6)
	light(Vector3(-4.97, y + 2.55, 2.94), "ffce96", 1.9, 4.)
	block(-5.69, y + 2.41, 3.19, .26, .53, .26, 9)
	script("◆   " + str(n + 1) + "   ◆", Vector3(-4.22, y + 2.49, 6.45), 1.4, PI)
	if n == 0:
		block(-3.39, -.09, 3.42, 1.84, .18, 3.55, 0, true)
	if n == 5:
		block(-5.1, y + 1.41, 1.8, 1.69, 2.82, .14, 4, true)
		return
	for s in [-1, 1]:
		var x = -4.22 + s * .816
		var mid = y + (.85 if s < 0 else 2.55)
		var angle = s * atan(1.7 / 3.45)
		brick(Vector3(x, mid - .06, 3.425), Vector3(1.62, .12, 3.85), 1, true, Vector3(angle, 0, 0))
		for j in 10:
			var z = 1.8725 + .345 * j
			var h = mid - s * (j - 4.5) * .17
			block(x, h - .065, z, 1.61, .15, .35, 1)
			block(x, h + .013, z + s * .155, 1.58, .021, .031, 2)
			block(-4.22 + s * .066, h + .43, z, .035, .86, .035, 0)
		brick(
			Vector3(-4.22 + s * .068, mid + .9, 3.425),
			Vector3(.085, .085, 3.84),
			2,
			false,
			Vector3(angle, 0, 0)
		)
	block(-4.22, y + 1.6, 3.36, .085, 3.4, 3.28, 0, true)
	if n == 0:
		block(-4.22, .75, 5.16, 3.43, 1.5, .17, 1, true)


func build_lift(n, y):
	block(4.16, y + 1.62, 1.78, 3.54, 3.26, .16, 0, true)
	block(4.16, y + 1.4, 1.631, 2.6, 2.8, .14, 11)
	for i in 11:
		for side in [-1, 1]:
			brick(
				Vector3(3.1 + i * .216, y + 1.35, 1.524),
				Vector3(.036, 2.57, .047),
				2,
				false,
				Vector3(0, 0, side * .137)
			)
	for i in 6:
		block(5.64, y + .93 + i * .154, 1.62, .12, .095, .08, 9 if i == n else 2)
	script("OTIS    •    " + str(n + 1), Vector3(4.16, y + 2.92, 1.49), 1.82, PI)


func porter(n, y):
	var actor = act("Lantern", Vector3(1.82, y + 1.4, 1.39), .96, PI)
	face(actor, 0, .31, .225, 1.72)
	cast(actor, "Lip", Vector3(0, .16, .224), .26)
	var hand = arm(actor, Vector3(.14, .28, 0), 1, .62)
	var hat = cast(actor, "Hat", Vector3(0, .56, 0), .59)
	cues.append(
		func():
			var greet = 1. - smoothstep(1.6, 4.1, eye.distance_to(actor.position))
			actor.rotation.z = .08 * sin(age * 3. + n) + greet * .14
			hand.position.y = .18 + greet * (.31 + .14 * sin(age * 6.))
			hat.position.y = .56 + .22 * greet + .037 * pulse
	)


func flat(i, x, y):
	for s in [-1, 1]:
		block(x + s * 1.91, y + 1.6, -1.75, 2.18, 3.2, .18, 1, true)
		block(x + s * .837, y + 1.21, -1.59, .103, 2.42, .24, 2)
		block(x + s * 2.96, y + 1.61, -4.75, .1, 3.22, 6., 12 + i, true)
	block(x, y + 2.81, -1.73, 1.7, .83, .18, 0, true)
	script(
		"4B   •   NIGHT DESK" if i == 6 else Dream.UNIT[i] + "   •   " + Dream.PEOPLE[i].to_upper(),
		Vector3(x, y + 2.75, -1.618),
		2.19
	)
	var signal_lamp = script(
		"◆   HOME" if i == 6 else "◆   CALL", Vector3(x + .014, y + 2.49, -1.607), .86
	)
	signal_lamp.modulate = Color("76ffe4")
	call_lights.append([i, signal_lamp])
	block(x, y - .09, -4.7, 6., .18, 6.1, 1, true)
	block(x, y + 3.24, -4.7, 6., .18, 6.1, 8, true)
	block(x, y + 1.61, -7.66, 6., 3.22, .16, 12 + i, true)
	for j in 20:
		block(x - 2.85 + j * .3, y + 1.62, -7.56, .029, 3.16, .018, 8)
	for h in [.18, 1.05, 2.91]:
		gild(Vector3(x, y + h, -7.5), 5.85)
	block(x, y + 1.87, -7.47, 2.28, 1.81, .11, 0)
	for dx in [-.52, .52]:
		for dy in [-.39, .39]:
			block(x + dx, y + 1.87 + dy, -7.39, .97, .71, .04, 10)
	block(x, y + .013, -4.65, 2.9, .022, 3.82, 12 + i)
	# Reuse the building's cloth and brass kit. Let every room keep a different light.
	var opening = [.07, .29, .91, .43, .58, .82, .72][i]
	block(x, y + 2.87, -7.22, 2.83, .044, .059, 2)
	for side in [-1, 1]:
		for pleat in 9:
			var width = (1.33 - opening) / 9.
			var dx = 1.33 - width * (pleat + .5)
			block(
				x + side * dx,
				y + 1.87,
				-7.17 + .043 * (pleat % 2),
				width + .006,
				1.93 + .019 * (pleat % 3),
				.06,
				12 + i
			)
			block(x + side * dx, y + .999, -7.133 + .043 * (pleat % 2), width + .005, .035, .062, 5)
	# Bound rug with broken stripes, patched on the traffic side.
	for side in [-1, 1]:
		block(x + side * 1.369, y + .027, -4.65, .046, .005, 3.77, 5)
		for j in range(3 + i):
			block(x + side * 1.234, y + .028, -3. - j * .147, .17, .006, .046, 2)
		block(x, y + .027, -4.65 + 1.81 * side, 2.73, .006, .041, 5)
	# Bed, folded quilt, iron legs, washstand, bedside lamp and shaded pendant.
	block(x - 2.02, y + .34, -5.9, 1.35, .64, 2.3, 0, true)
	block(x - 2.02, y + .69, -5.9, 1.36, .16, 2.32, 5)
	block(x - 2.02, y + .8, -5.6, 1.37, .09, 1.7, 12 + i)
	block(x - 2.02, y + .84, -6.77, 1.1, .18, .44, 8)
	for a in [-1, 1]:
		block(x - 2.02 + .64 * a, y + .65, -7, .058, 1.31, .058, 2)
	block(x + 2.1, y + .49, -4.2, 1.25, .98, .6, 3, true)
	for j in 4:
		block(x + 2.1, y + .145 + j * .22, -3.88, 1.15, .19, .06, 1)
		block(x + 2.1, y + .145 + j * .22, -3.832, .16, .031, .05, 2)
	block(x + 2.1, y + 1.3, -4.2, .055, .69, .055, 2)
	block(x + 2.1, y + 1.67, -4.2, .4, .28, .4, 9)
	light(Vector3(x + 1.9, y + 1.55, -3.91), "ffb072", 1.82, 4.)
	light(Vector3(x, y + 2.59, -5.73), "ffdaa2", 2.27, 5.)
	block(x, y + .77, -6.29, 2.18, .12, .89, 1, true)
	for side in [-1, 1]:
		block(x + side * .94, y + .36, -6.29, .14, .74, .77, 0, true)
	studio(i, x, y)
	if i == 6:
		return
	var phone = Node3D.new()
	add_child(phone)
	phone.position = Vector3(x, y + .86, -6.08)
	telephone(phone, i)
	face(phone, 0, .31, .23, 1.61)
	var mouth = cast(phone, "Lip", Vector3(0, .15, .24), .24)
	for s in [-1, 1]:
		arm(phone, Vector3(s * .15, .22, 0), s, .61)
		ball(phone, s * .29, .33, 0, .16, .32, .26, "Black")
	cues.append(
		func():
			var ringing = float(i == route_case())
			phone.rotation.z = (.08 + .14 * ringing) * sin(age * 3. + i)
			phone.position.y = y + .86 + .07 * absf(sin(age * 5.)) * ringing
			mouth.scale.y = .14 + .21 * absf(sin(age * 9.))
	)
	props.append([i, phone])
	# Each studio's work survives the missing gilt.
	for j in 7:
		var dx = x + 1.85 + (j % 3) * .27
		var h = y + 1.05 + floori(j / 3.) * .13
		match i:
			0:
				block(x - .96 + j * .071, y + .91, -6.14, .051, .17, .24, 5)
			1:
				brick(
					Vector3(x + .71, y + .84 + .022 * j, -6.2),
					Vector3(.48, .019, .33),
					5,
					false,
					Vector3(0, j * .12, 0)
				)
			2:
				block(x - .86 + j * .074, y + 1.02, -6.42, .04, .13 + .05 * (j % 4), .07, 2)
			3:
				block(x + .4 + j * .07, y + 1.04, -6.21, .038, .38, .41, 10)
			4:
				brick(
					Vector3(dx, h, -4.05),
					Vector3(.055, .047, .26),
					11,
					false,
					Vector3(0, .38 * j, 0)
				)
			5:
				brick(
					Vector3(x - 1.85 + .61 * j, y + 2.58 - .13 * sin(j * .53), -7.24),
					Vector3(.49, .63, .04),
					5,
					false,
					Vector3(0, 0, .12 * sin(j))
				)


var cabin: Node3D
var shade: ColorRect
var fade = 0.
var next_practice = 95.
var ride_duration = 1.
var memories = [
	"Seed",
	"A quiet membrane",
	"Paper fins",
	"Listening cilia",
	"A second heart",
	"Scar in gold",
	"The many-eyed moon"
]


func prepare_car():
	cabin = Node3D.new()
	add_child(cabin)
	for side in [-1, 1]:
		box(cabin, 1.14 * side, 1.5, 0, .09, 3., 2.25, "Black")
		box(cabin, side * 1.05, 1., 0, .082, .082, 2.19, "Pearl")
		box(cabin, 0, 1.5 + 1.5 * side, 0, 2.3, .14, 2.26, "Black")
	box(cabin, 0, 1.46, 1.1, 2.3, 3., .13, "Black")
	for i in 12:
		box(cabin, -1.04 + .19 * i, 1.5, -1.09, .024, 3., .04, "Pearl")
	for y in [.18, .9, 2.6]:
		box(cabin, 0, y, -1.09, 2.23, .039, .065, "Pearl")
	cabin.hide()
	shade = ColorRect.new()
	cues_layer.add_child(shade)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color.TRANSPARENT


# A joint call can light a previously answered phone. The waking cell,
# rehearsal choices and personal reply still belong to open_case.
func route_case():
	return partner_case if partner_case >= 0 else open_case


func guide_partner(index, paired = false):
	at_both_phones = paired
	var target = index if index >= 0 and index < 6 and index <= open_case else -1
	# The table repeats this request each frame. Finish the current ride first.
	if target == partner_case or travel >= 0.:
		return
	partner_case = target
	if not manual_stop:
		stops = FLATS[route_case()][0]
	refresh()


func refresh():
	if not built:
		return
	var target = route_case()
	landing.text = (
		"NEXT   •   " + Dream.UNIT[target] + "   " + Dream.PEOPLE[target]
		if target < 6
		else "SIX LINES   •   AT REST"
	)
	for pair in call_lights:
		pair[1].visible = pair[0] == target
	for k in 7:
		rings[k].visible = k <= open_case
	for item in props:
		item[1].scale = Vector3.ONE * (1.09 if item[0] == target else .82)


func place(point, yaw):
	player.global_position = point
	player.global_rotation = Vector3(0, yaw, 0)
	player.camera.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


# Reuse the street's print run, including month changes made outside the bar.
# The two stair duplicates have offsets 0 and 1, just like the street pair.
const HOME_FRAME_SCALE := .74
var home_prints: Array[Sprite3D] = []


func _hang_playbills():
	if not is_instance_valid(shop.poster):
		return
	var display = shop.poster.get_parent()
	if not display or not display.get("sheets"):
		return
	var offsets = [0, 1, -1, -2, -3, -4, -5, -6]
	for sheet in display.sheets:
		var index = offsets.find(sheet.get_meta("offset", 99))
		if index < 0 or not sheet.texture or index >= home_prints.size():
			continue
		var print_face = home_prints[index]
		print_face.texture = sheet.texture
		print_face.pixel_size = HOME_FRAME_SCALE * minf(.416 / sheet.texture.get_width(), .615 / sheet.texture.get_height())
		print_face.set_meta("performance", sheet.get_meta("performance", ""))
		offsets[index] = null


func enter(home = false):
	if not built:
		build()
		prepare_car()
	_hang_playbills()
	active = true
	has_visited = true
	show()
	fade = 1.
	shop.zoom = false
	shop.zoom_pad = -1
	player.camera.set_cull_mask_value(19, false)
	place(to_global(Vector3(3, 3 * H + .04, -3.) if home else Vector3(-.28, .04, 1.04)), 0.)
	shop.escort.through_door(true)
	manual_stop = false
	stops = FLATS[route_case()][0]
	edge._mist = 0.
	edge._apply_presentation()
	chime_player.play()


func exit_house():
	active = false
	hide()
	fade = 1.
	place(gate + Vector3(0, .12, 1.97), PI)
	shop.escort.through_door(false)
	shop._update_stair_cover(shop.bar.to_local(player.global_position))


func dream(practice):
	if reel.visible or open_case >= 6 or shop.get_parent().errands.bag.visible:
		return
	next_practice = clock + 140.
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	shop.zoom = false
	reel.begin(open_case, practice)
	shop.hint.text = ""
	shop.hint.hide()


func _answered(won):
	shop.hint.show()
	player.set_physics_process(true)
	if not won:
		return
	open_case += 1
	manual_stop = false
	stops = FLATS[route_case()][0]
	rehearsal = mini(5, open_case)
	shop.get_parent().errands.pennies += 3
	hold = 4.
	message = (
		"+3¢   •   Carpetbag  %d¢    /    Waking cell    •    %s"
		% [shop.get_parent().errands.pennies, memories[open_case]]
	)
	refresh()


func ride():
	start_at = to_local(player.global_position)
	end_at = Vector3(4.16, H * stops + .035, .46)
	if absf(start_at.y - end_at.y) < 1.:
		return
	travel = 0.
	shop.escort.withdraw()
	ride_duration = .94 + absf(end_at.y - start_at.y) * .112
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	cabin.show()
	cabin.position = Vector3(4.16, start_at.y, 3.)
	chime_player.play()


func advance_trip(delta):
	travel += delta
	var u = clampf(travel / ride_duration, 0., 1.)
	var h = lerpf(start_at.y, end_at.y, smoothstep(.16, .84, u))
	cabin.position.y = h
	var cover = 1. - smoothstep(.04, .18, minf(u, 1. - u))
	shade.color = Color(0, 0, 0, cover)
	place(to_global(Vector3(4.16, h, 3.)), 0.)
	shop.hint.text = "OTIS     •     " + str(roundi(h / H) + 1) + "    →    " + str(stops + 1)
	if u >= 1.:
		travel = -1.
		cabin.hide()
		player.set_physics_process(true)
		var destination = FLATS[route_case()]
		var yaw = (
			atan2(end_at.x - destination[1], end_at.z + 1.75) if stops == destination[0] else .92
		)
		place(to_global(end_at), yaw)
		shop.escort.through_door(true)
		fade = 1.
		near_lift = false
		manual_stop = false
		if partner_case >= 0 and stops != destination[0]:
			stops = destination[0]
		else:
			stops = 0 if stops > 0 else 3
		chime_player.play()


func update(delta):
	prize_hint = ""
	clock += delta
	hold -= delta
	if built:
		fade = maxf(0., fade - delta * 2.8)
		shade.color = Color(0, 0, 0, fade)
	if reel.visible:
		reel.advance(delta)
		return true
	if not active:
		if exterior.calls.room:
			exterior.calls.update(delta)
			return true
		exterior.railway.advance(delta)
		exterior.advance()
		if exterior.railway.riding:
			shop.hint.text=exterior.railway.hint
			return true
		exterior.calls.update(delta)
		var local = player.global_position - gate
		var radius = Vector2(local.x, local.z).length()
		edge._clock_s += delta
		# The foreground veil used to turn the final block opaque, including
		# the door at arm's length. Keep a legible apron until the last step.
		edge._mist = .27 * smoothstep(195., 245., radius) + .73 * smoothstep(248., 250., radius)
		if exterior.calls.nearby:
			edge._mist = minf(.16, edge._mist)
		edge._apply_presentation()
		if radius >= preload("res://showcase/quarter.gd").FAINT:
			enter(true)
			return true
		if (
			exterior.railway.hint.is_empty() and clock >= next_practice
			and not exterior.calls.nearby
			and radius > 39.
			and radius < 185.
			and open_case < 6
			and player.is_on_floor()
			and not shop.zoom
			and absf(local.z) > 10.
		):
			next_practice = clock + 140.
			dream(true)
			return true
		door = absf(local.x) < 1.82 and local.z >= -.85 and local.z < 2.65 and absf(local.y) < 1.5
		return false
	if travel >= 0.:
		advance_trip(delta)
		return true
	tick(delta)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.apply_look_rate(
			Input.get_vector("look_left", "look_right", "look_up", "look_down"),
			delta * preload("res://showcase/preferences.gd").gain()
		)
	var here = to_local(player.global_position)
	var n = clampi(roundi(here.y / H), 0, 5)
	for l in light_nodes:
		l.visible = absf(here.y - l.position.y) < 5.3
	for k in open_case + 1:
		rings[k].rotation = Vector3(
			1.13 + .23 * sin(clock * .55 + k), .24 * cos(clock * .6 + k), k * .76 + clock * .12
		)
	cell.position.y = H * 3 + 1.46 + .1 * sin(clock * 2.)
	cell.scale = Vector3.ONE * (.8 + .055 * open_case + .04 * pulse)
	near_lift = here.x > 2.68 and here.z > -.44 and here.z < 1.81 and player.global_basis.z.z < -.18
	door = n == 0 and absf(here.x + .3) < 1.18 and here.z > .1 and player.global_basis.z.z < -.15
	address = -1
	for i in FLATS.size():
		if FLATS[i][0] == n and absf(here.x - FLATS[i][1]) < 2.65 and here.z < -2.1:
			address = i
	var use = "A" if shop.pad_hints else "E / click"
	var target = route_case()
	var task = (
		("Together   •   " if partner_case >= 0 else "Next   •   ")
		+ Dream.UNIT[target] + "   " + Dream.PEOPLE[target]
		if target < 6
		else (
			"All 6 calls done"
			if address == 6
			else "All 6 calls done   •   Go back to 4B"
		)
	)
	var dest = FLATS[target]
	var spot = Vector3(dest[1], here.y, -1.8) if n == dest[0] else Vector3(4.16, here.y, 1.6)
	var relative = player.global_basis.inverse() * (spot - here)
	var direction = (
		"ahead"
		if -relative.z > absf(relative.x) * 1.8
		else (
			"behind you"
			if relative.z > absf(relative.x) * 1.8
			else ("on the left" if relative.x < 0. else "on the right")
		)
	)
	var route = ("Door " if n == dest[0] else "Lift ") + direction
	if n == dest[0] and absf(here.x - dest[1]) > 3.1:
		route = "Far door " + direction
	if partner_case >= 0 and here.x < -2.49 and here.z > 1.6:
		var rise = H * dest[0] - here.y
		if absf(rise) > .21:
			route = ("Up" if rise > 0. else "Down") + " to floor " + str(dest[0] + 1)
	var line = "Floor %d   •   %s   •   %s" % [n + 1, task, route]
	if near_lift:
		line = (
			"Lift    "
			+ ("D-pad" if shop.pad_hints else "← → / wheel")
			+ "   Pick floor "
			+ str(stops + 1)
			+ "     "
			+ (use + "   Ride   •   " if stops != n else "You are here   •   ")
			+ task
		)
	elif door:
		line = use + "   Go outside   •   " + task
	elif address == 6 and is_instance_valid(prize_wall) and prize_wall.focus(player) != "":
		var act = "Ring" if prize_wall.visiting else "My prizes"
		line = use + "   " + act + "   •   " + prize_wall.title_for(player)
		prize_hint = line
	elif address == 6 and is_instance_valid(prize_wall) and prize_wall.pin_focus(player) >= 0:
		var pin = prize_wall.pin_focus(player)
		line = use + "   See pin   •   " + prize_wall.kiosk.PINS[pin][0]
		prize_hint = line
	elif address == 6 and is_instance_valid(prize_wall) and prize_wall.facing_case(player):
		line = "Look at a prize" if prize_wall.visiting else use + "   My prizes"
		prize_hint = line
	elif address == 6:
		line = (
			"4B    •    "
			+ memories[open_case]
			+ "    /    "
			+ task
			+ "\n"
			+ use
			+ "   Practice with "
			+ Dream.PEOPLE[rehearsal]
			+ "   •   No pay"
			+ (("   •   " + ("D-pad" if shop.pad_hints else "← → / wheel") + "   Pick") if open_case > 0 else "")
		)
	elif address >= 0:
		line = Dream.PEOPLE[address] + "   /   "
		if address == partner_case:
			line += partner_key + "   Answer together" if at_both_phones else "Waiting for your partner"
			if address == open_case:
				line += "   •   " + use + "   Answer alone"
		elif address == open_case:
			line += use + "   Answer the call"
		elif address < open_case:
			var next_stop = "Lift to floor %d   •   %s" % [dest[0] + 1, task]
			if partner_case >= 0 and n == dest[0]:
				next_stop = route + "   •   " + task
			line = next_stop if hold > 0. else Dream.AFTER[address] + "    /    " + next_stop
		else:
			line += "No call here   •   " + task
	shop.hint.text = (
		line + ("\n" + message if hold > 0 and address != 6 and not line.contains("\n") else "")
	)
	return true


func handle(e):
	if not active and not reel.visible and exterior.calls.handle(e):
		return true
	if reel.visible:
		reel.handle(e)
		return true
	if travel >= 0.:
		return true
	if not e.is_pressed() or e.is_echo():
		return false
	var pad = e.button_index if e is InputEventJoypadButton else -1
	var key = e.physical_keycode if e is InputEventKey else -1
	var click = (
		e is InputEventMouseButton
		and e.button_index == MOUSE_BUTTON_LEFT
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	)
	if e is InputEventMouseButton and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			key = KEY_LEFT
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			key = KEY_RIGHT
	var use = click or e.is_action_pressed("interact") or key == KEY_E or pad == JOY_BUTTON_A
	if not active:
		if door and use:
			enter()
			return true
		return false
	if address == 6:
		if is_instance_valid(prize_wall) and prize_wall.pin_focus(player) >= 0:
			if use:
				prize_wall.kiosk.show_pin(prize_wall.pin_focus(player))
			return use
		if is_instance_valid(prize_wall) and prize_wall.focus(player) != "":
			if use:
				prize_wall.open_toy(player)
				return true
			return false
		# A gap between prizes must never launch a bedroom replay.
		if is_instance_valid(prize_wall) and prize_wall.facing_case(player):
			if use and not prize_wall.visiting:
				prize_wall.kiosk.browse(false, true)
			return use
		if key in [KEY_LEFT, KEY_RIGHT] or pad in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			rehearsal = posmod(
				rehearsal + (-1 if key == KEY_LEFT or pad == JOY_BUTTON_DPAD_LEFT else 1),
				mini(open_case + 1, 6)
			)
			chime_player.play()
			return true
		if use:
			player.velocity = Vector3.ZERO
			player.set_physics_process(false)
			shop.hint.hide()
			reel.begin(rehearsal, true)
			return true
	if near_lift:
		if key in [KEY_LEFT, KEY_RIGHT] or pad in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			manual_stop = true
			stops = posmod(stops + (-1 if key == KEY_LEFT or pad == JOY_BUTTON_DPAD_LEFT else 1), 6)
			chime_player.play()
			return true
		if use:
			ride()
			return true
	if use:
		if door:
			exit_house()
		elif address == open_case and open_case < 6:
			dream(false)
		else:
			return false
		return true
	return false


func light_entry():
	var door_light = OmniLight3D.new()
	threshold.add_child(door_light)
	door_light.position = Vector3(0, 2.9, 1.23)
	door_light.light_energy = 3.75
	door_light.light_color = Color("ffbb78")
	door_light.omni_range = 6.
	var plaque = title(threshold, "THE ORISON   •   NIGHT DESK", Vector3(0, 2.76, .44), 3.58)
	plaque.visibility_range_end = 24.
	plaque.modulate = Color("ffcb65")


func dress_hall(n, y):
	# Fanlights, lacquer rosettes, patched skirting, and the old steam lines.
	for side in [-1, 1]:
		for j in 15:
			var x = -5.61 + j * .8
			block(x, y + 3.066, 1.43 * side, .16, .23, .22, 1)
			if (j + n) % 4 != 0:
				block(x, y + 2.944, 1.43 * side, .22, .036, .266, 2)
		for j in 3:
			block(0, y + 3.14, side * (.99 + .119 * j), 11.91, .063, .065, 11)
		for x in [-5.83, 5.83]:
			block(x, y + 1.46, side * 1.29, .18, 2.92, .18, 1)
			for height in [.16, .34, 1.04, 2.68, 2.83]:
				block(x, y + height, side * 1.29, .24, .059, .23, 2)
	for j in 21:
		var t = (j - 10) * PI / 21.
		brick(
			Vector3(-.32 + sin(t) * 1.2, y + 2.47 + .57 * cos(t), 1.485),
			Vector3(.086, .151, .081),
			2 if (j + n) % 5 else 11,
			false,
			Vector3(0, 0, -t)
		)
	for j in 13:
		var x = 5.33 + j * .038
		block(x, y + .52, -1.303, .028, .91, .26, 11)
	for height in [.16, .86]:
		block(5.52, y + height, -1.31, .65, .057, .13, 2)
	for j in 5:
		var z = -.97 + .46 * j
		block(-5.83, y + 1.89, z, .06, 1.24, .063, 2)
	# One different card on every landing.
	var signs = [
		"RENT DUE FRIDAY",
		"HOT WATER   5–7",
		"STAIR LAMP OUT",
		"NIGHT CALLS   4B",
		"HUSH   •   BABY",
		"MIND THE LEAK"
	]
	script(signs[n], Vector3(-5.78, y + 1.86, 0), 1.7, PI * .5)


# Matched pairs of press clippings, in Dream.PEOPLE order. The wall nearest
# the bed is private, the wall above the washstand faces the visitor.
const TENANT_PRINTS = [
	["pen", "oath_rain", "nave", "silence"],
	["ticker", "plaza", "graf_city", "hats_wire"],
	["night_board", "montauk", "lightning", "lanterns"],
	["rowing", "boardwalk", "stadium", "soda"],
	["by_hand", "ice_field", "frost", "lamps_out"],
	["dawn_marsh", "mountains", "windows", "fire_escape"],
]


func _tenant_gallery(i, x, y, side):
	var center = y + 2.15
	for j in 2:
		var id = TENANT_PRINTS[i][j + (2 if side > 0 else 0)]
		var picture = load("res://assets/ui/newspaper/pictures/f_" + id + ".webp") as Texture2D
		var z = -5.00 + j * 1.54
		var trim = [2, 1, 2, 7, 3, 0][i]
		block(x + side * 2.877, center, z, .063, .94, 1.28, 0)
		block(x + side * 2.835, center, z, .028, .88, 1.22, trim)
		block(x + side * 2.817, center, z, .016, .817, 1.155, 5)
		block(x + side * 2.805, center, z, .010, .699, 1.013, 6)
		var plate := Sprite3D.new()
		plate.name = "Print_" + id
		plate.texture = picture
		plate.pixel_size = minf(.985 / picture.get_width(), .675 / picture.get_height())
		plate.position = Vector3(x + side * 2.795, center, z)
		plate.rotation.y = -side * PI * .5
		plate.double_sided = false
		plate.transparent = false
		plate.shaded = true
		plate.visibility_range_end = 9.
		add_child(plate)


func studio(i, x, y):
	# Textile selvedge, patched floorboards, two-tone wall rail and steam pipes.
	for side in [-1, 1]:
		block(x + side * 1.36, y + .03, -4.65, .025, .009, 3.72, 2)
		for h in [.15, 1.13, 2.89]:
			block(x + side * 2.88, y + h, -4.69, .1, .107, 5.79, 1)
			block(x + side * 2.815, y + h + .04, -4.69, .025, .023, 5.79, 2)
		for j in 9:
			block(x + side * 2.889, y + .615, -2.16 - .59 * j, .078, .843, .516, 3)
			block(x + side * 2.839, y + .615, -2.16 - .59 * j, .02, .687, .38, 0)
		for j in 14:
			block(x + side * 1.32, y + .031, -3. + j * -.255, .085, .01, .099, 8)
		if i != 6:
			_tenant_gallery(i, x, y, side)
		else:
			# Leave the span above the miniature skyline clear of its gilded top rail.
			var frame_scale := HOME_FRAME_SCALE
			var frame_y = y + 2.49
			for j in 4:
				var z = -5.16 + j * .74
				block(x + side * 2.877, frame_y, z, .063, .814 * frame_scale, .59 * frame_scale, 0)
				block(x + side * 2.835, frame_y, z, .028, .724 * frame_scale, .5 * frame_scale, 2)
				block(x + side * 2.817, frame_y, z, .016, .65 * frame_scale, .444 * frame_scale, 8 if (j + i) % 2 else 11)
				var print_face := Sprite3D.new()
				print_face.position = Vector3(x + side * 2.803, frame_y, z)
				print_face.rotation.y = -side * PI * .5
				print_face.double_sided = false
				print_face.transparent = false
				print_face.shaded = true
				print_face.visibility_range_end = 8.
				add_child(print_face)
				home_prints.append(print_face)
		for j in 7:
			var xc = x + side * (1.23 + j * .079)
			block(
				xc,
				y + 1.844,
				-7.2 + .038 * cos(j * 2.),
				.097,
				2.24 - .075 * sin(j),
				.085,
				7 if j % 2 else 3
			)
		for j in 5:
			block(x + side * .49, y + 1.22 + j * .25, -7.283, .936, .03, .047, 2)
		block(x + side * .96, y + .62, -6.09, .12, .12, .12, 2)
	for j in 8:
		block(x - 2.02, y + .85, -6.31 + j * .202, 1.38, .016, .042, 8)
	for j in 9:
		var w = .34 + .083 * (j % 3)
		brick(
			Vector3(x - 2.05 + .11 * sin(j), y + .027 + j * .066, -4.011),
			Vector3(w, .06, .265),
			[3, 7, 0, 4][(i + j) % 4],
			false,
			Vector3(0, sin(j) * .3, 0)
		)
	# Brass speaking tube, reference shelf, resident's record.
	block(x + 1.99, y + 1.4, -7.244, 1.31, 2.69, .42, 0, true)
	for j in 4:
		block(x + 1.99, y + .36 + .56 * j, -7., 1.34, .056, .566, 1)
		for k in 8:
			var high = .2 + .246 * abs(sin(11. * i + .8 * j + k * 1.83))
			block(
				x + 1.48 + k * .141,
				y + .39 + .56 * j + high * .5,
				-7.,
				.126,
				high,
				.251,
				[1, 3, 4, 6, 7, 11][(i + j + k) % 6]
			)
			block(x + 1.48 + k * .141, y + .454 + .56 * j, -6.86, .123, .018, .02, 2)
	block(x, y + .68, -5.823, 1.54, .175, .032, 0)
	script(
		[
			"TRANSCRIPTS",
			"UNFILED",
			"PRIVATE LINE",
			"SUNDAY   •   78",
			"NO SPARES",
			"NEGATIVES",
			"WAKING CELL"
		][i],
		Vector3(x, y + .69, -5.799),
		1.21
	)
	if i == 6:
		for k in 6:
			var j = k % 3
			var px = x + (j - 1) * .55
			block(px, y + 1.19 + floori(k / 3.) * .44, -7.13, .48, .38, .04, 1)
			script(Dream.UNIT[k], Vector3(px, y + 1.19 + floori(k / 3.) * .44, -7.098), .32)
		return
	for j in 5:
		var hue = [5, 8, 2, 7, 4, 11][i]
		brick(
			Vector3(x - 1.41 + j * .716, y + 2.71 - .1 * cos(j * 2.), -6.955),
			Vector3(.13, .13, .041),
			hue,
			false,
			Vector3(0, 0, .785)
		)


func telephone(root, i):
	# The line borrows a tenant's most familiar object as its mouthpiece.
	box(root, 0, .065, 0, .56, .103, .36, "Black")
	box(root, 0, .27, 0, .48, .38, .36, "Pearl")
	for s in [-1, 1]:
		ball(root, s * .293, .437, 0, .15, .17, .216, "Black")
	bar(root, Vector3(-.29, .49, 0), Vector3(.29, .49, 0), .068)
	match i:
		0:
			var paper = box(root, 0, .642, 0, .46, .28, .025, "Pearl")
			for k in 4:
				box(paper, 0, .3 - .18 * k, .54, .81, .053, .1, "Black")
			for k in 6:
				ball(root, -.193 + .078 * k, .081, .196, .056, .042, .063, "Pearl")
			cues.append(
				func():
					paper.rotation.z = .13 * sin(age * 4.)
					paper.position.y = .64 + .038 * pulse
			)
		1:
			for j in 4:
				var page = box(root, 0, .515 + .038 * j, 0, .54, .035, .362, "Pearl")
				cues.append(func(): page.rotation.y = .31 * sin(age * 2. + j * .47))
			ball(root, 0, .728, 0, .175, .2, .167, "Black")
		2:
			for s in [-1, 1]:
				var spool = cast(root, "Hoop", Vector3(s * .151, .623, 0), .314)
				box(spool, 0, 0, 0, .07, .8, .09, "Pearl")
				cues.append(func(): spool.rotation.z = age * s * 2.)
		3:
			var horn = cast(root, "Hoop", Vector3(.15, .82, 0), .55)
			bar(root, Vector3(-.21, .45, 0), Vector3(.15, .82, 0), .063)
			ball(horn, 0, 0, 0, .74, .74, .19, "Black")
			cues.append(func(): horn.scale = Vector3.ONE * (.54 + .068 * sin(age * 6.)))
		4:
			var handle = cast(root, "Hoop", Vector3(.219, .64, 0), .202)
			ball(root, 0, .605, 0, .422, .28, .29, "Pearl")
			box(root, 0, .716, 0, .43, .026, .29, "Black")
			cues.append(func(): handle.position.x = .237 + .054 * sin(age * 3.))
		5:
			for s in [-1, 1]:
				var print_frame = box(root, .14 * s, .673, 0, .24, .31, .045, "Pearl")
				box(print_frame, 0, .06, .52, .78, .72, .05, "Black")
				ball(print_frame, 0, .06, .58, .43, .52, .05, "Pearl")
				cues.append(func(): print_frame.rotation.z = s * (.12 + .18 * sin(age * 3.)))


# The native blockout still owns the silhouette, window reveals, roof and
# ground. Remove only inaccessible interior props once those owners are fitted.
func retire_interiors(world):
	var native = world.adapter.root
	var obsolete = []
	for record in world.layout.fixtures:
		var key = str(record.id)
		if (
			key.begins_with("B1_COAL_HEAP_")
			or (record.level in ["B1", "F02"] and key.ends_with("_MASS"))
		):
			obsolete.append(key)
	for record in world.layout.stairs:
		if record.to != "ROOF":
			obsolete.append(str(record.id))
	for record in world.layout.doors:
		if (
			record.level in ["F02", "F03", "F04", "F05", "F06", "B1"]
			or str(record.id).begins_with("F01_A_")
			or str(record.id).begins_with("F01_D_")
		):
			for piece in ["/Hinge/Leaf", "/FrameLeft", "/FrameRight", "/FrameHead"]:
				obsolete.append(str(record.id) + piece)
	var removed = 0
	for path in obsolete:
		var part = native.get_node_or_null(path)
		if part:
			part.queue_free()
			removed += 1
	if is_instance_valid(world.elevator):
		world.elevator.process_mode = Node.PROCESS_MODE_DISABLED
	print("ORISON retired ", removed, " interior fittings")
