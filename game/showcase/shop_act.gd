extends "res://showcase/ink_stage.gd"
## A miniature trade demonstration on each real shop counter.
var trade: int
var effort: String
var pride: float
var body: Node3D
var moving: Node3D
var extra: Node3D
var hands := []
var time := -1.
var hit := 0.
var flourish := 0.
var light: OmniLight3D
var slip: Node3D
var plunger: Node3D
var rays := []


func make(band, i, row):
	conductor = band
	trade = i
	effort = row[6]
	pride = row[7]
	name = "Trade_" + row[0]
	body = act("Clerk", Vector3.ZERO)
	moving = cast(body, "Mechanism", Vector3.ZERO)
	extra = cast(body, "Follower", Vector3.ZERO)
	light = OmniLight3D.new()
	add_child(light)
	light.position = Vector3(.29, .82, .36)
	light.omni_range = 1.65
	light.light_color = Color("ffdb92")
	light.light_specular = .18
	light.omni_attenuation = .69
	contact(self, Vector3.ZERO, .76, .45)
	match i:
		0:
			_pall()
		1:
			_finisher()
		2:
			_grinder()
		3:
			_board()
		4:
			_camera()
		5:
			_scales()
		6:
			_wireless()
		7:
			_clocks()
		8:
			_laundry()
		9:
			_paint()
		10:
			_pumps()
	# The varnished push sits on the customer side of the service ledge.
	bar(self, Vector3(.227, 0, .144), Vector3(.227, .046, .144), .114)
	bar(self, Vector3(.227, .046, .144), Vector3(.227, .054, .144), .096, "Gold")
	plunger = ball(self, .227, .07, .144, .078, .057, .078, "Gold")
	# A ruled carbon copy slides from under the counter exhibit.
	slip = act("Carbon", Vector3(0, .01, .13))
	box(slip, 0, 0, 0, .27, .011, .19, "Pearl")
	for j in 4:
		box(slip, 0, .006, .025 + j * .017, .21 - j * .015, .002, .004)
	var line = title(slip, "No. 215", Vector3(0, .008, -.036), .197)
	line.modulate = Color("281d21")
	line.outline_size = 0
	line.rotation.x = -PI * .5
	for j in 6:
		var fleck = cast(self, "Spark", Vector3.ZERO)
		if i in [5, 8, 10]:
			ball(fleck, 0, 0, 0, .044, .063, .041, "Pearl" if i != 10 else "Gold")
		else:
			box(fleck, 0, .056, 0, .012, .112, .011, "Gold" if i != 4 else "Pearl")
		rays.append(fleck)
	# Spot colour on the mechanical parts, without tinting the shared
	# castings used elsewhere in the arcade and on the street.
	var accent = conductor.parts["StemGold"][0].surface_get_material(0).duplicate()
	accent.set_shader_parameter("paint", Color("ffc329"))
	for part in find_children("*Gold*", "Node3D", true, false):
		for surface in part.get_children():
			if surface is MeshInstance3D:
				surface.material_override = accent


func _actor(parent, x, y, z, size = 1., sad = false):
	var mask = cast(parent, "Expression", Vector3(x, y, z), size)
	face(mask, 0, .026, 0, 1.72)
	ball(mask, 0, -.024, .023, .044, .029, .039, "Black")
	var mouth = cast(mask, "Smile", Vector3(0, -.069, .005))
	if sad:
		mouth.rotation.z = PI
	ball(mouth, 0, 0, 0, .097, .05, .019, "Black")
	ball(mouth, 0, .012, .007, .083, .018, .014)
	for side in [-1, 1]:
		bar(mouth, Vector3(.033 * side, .009, .005), Vector3(.063 * side, .033, .005), .009)
		var brow = box(mask, .048 * side, .097, 0, .057, .012, .014)
		brow.rotation.z = side * (-.42 if sad else .19)
	cues.append(func(): mouth.scale.y = .83 + .17 * sin(b * PI) + .39 * phrase + .61 * hit)


func _mitt(x, y, z, side, size = .32):
	var hand = arm(body, Vector3(x, y, z), side, size)
	hands.append([hand, Vector3(x + side * .162, y - .045, z + .078), side])


func _disc(parent, x, y, z, d, tone = "Pearl"):
	return cast(parent, "Disc" + tone, Vector3(x, y, z), d)


func _pall():
	box(body, 0, .038, 0, .59, .07, .29)
	for j in 9:
		var x = (j - 4) * .063
		ball(body, x, .116, 0, .103, .206, .33, "Nickel")
	ball(body, 0, .183, 0, .591, .326, .321)
	ball(body, 0, .264, 0, .392, .331, .31)
	_actor(body, 0, .255, .159, 1., true)
	_mitt(-.246, .18, 0, -1)
	_mitt(.246, .18, 0, 1)
	moving.position = Vector3(0, .088, .166)
	box(moving, 0, .056, 0, .255, .125, .02)
	box(moving, 0, .056, .012, .238, .111, .007, "Pearl")
	box(moving, 0, .056, .017, .006, .112, .003, "Gold")
	cues.append(func(): moving.rotation.x = 1.48 * (1. - hit))


func _finisher():
	box(body, 0, .04, 0, .53, .081, .247)
	box(body, 0, .207, 0, .32, .33, .207, "Nickel")
	ball(body, 0, .364, 0, .33, .134, .206)
	_actor(body, 0, .263, .111)
	for x in 7:
		box(body, (x - 3) * .032, .117, .112, .017, .031, .012)
	moving.position = Vector3(-.227, .269, .04)
	for j in 2:
		var hub = moving if j == 0 else extra
		if j:
			hub.position = Vector3(.227, .269, .04)
		_disc(hub, 0, 0, .022, .176, "Black")
		_disc(hub, 0, 0, .048, .137, "Nickel")
		box(hub, 0, 0, .064, .016, .125, .012)
		_disc(hub, 0, 0, .078, .04, "Gold")
		_mitt((j * 2 - 1) * .145, .179, .066, j * 2 - 1)
		var last = hands.back()[0]
		last.scale *= .92
		ball(last, 0, .079, 0, .41, .156, .207, "Gold")
		box(last, -.12, .15, 0, .142, .143, .192, "Gold")
	cues.append(
		func():
			moving.rotation.z = -b * 1.5 - hit * 3.
			extra.rotation.z = -moving.rotation.z
	)


func _grinder():
	box(body, 0, .042, 0, .494, .084, .235)
	box(body, -.066, .15, 0, .26, .182, .21, "Nickel")
	box(body, -.066, .263, 0, .298, .06, .218)
	_actor(body, -.067, .178, .118, .87)
	moving.position = Vector3(.168, .234, .066)
	_disc(moving, 0, 0, 0, .214, "Black")
	_disc(moving, 0, 0, .027, .176, "Nickel")
	_disc(moving, 0, 0, .049, .071, "Gold")
	for j in 6:
		box(moving, 0, 0, .055, .172, .006, .006).rotation.z = j * PI / 6.
	extra.position = Vector3(.13, .099, .145)
	cast(extra, "Hoop", Vector3(-.137, 0, 0), .24)
	box(extra, 0, 0, 0, .214, .023, .024, "Gold")
	for j in 3:
		box(extra, .034 * j, -.019, 0, .016, .046, .021, "Gold")
	_mitt(-.191, .176, .02, -1)
	cues.append(
		func():
			moving.rotation.z = b * 2. + hit * 3.
			extra.position.y = .097 + .033 * hit
	)


func _board():
	box(body, 0, .213, 0, .366, .426, .105)
	box(body, 0, .216, .06, .336, .389, .025, "Pearl")
	_actor(body, 0, .313, .078, .86)
	for x in 7:
		for y in 4:
			_disc(body, (x - 3) * .042, .055 + y * .04, .082, .027, "Gold" if x == y else "Black")
	moving.position = Vector3(0, .436, .092)
	box(moving, 0, -.11, 0, .388, .219, .022, "Nickel")
	title(moving, "EXTRA", Vector3(0, -.106, .013), .303)
	for s in [-1, 1]:
		_mitt(s * .171, .219, 0, s)
		var pipe = hands.back()[0]
		bar(pipe, Vector3.ZERO, Vector3(.21 * s, .09, 0), .046)
		ball(pipe, .222 * s, .124, 0, .15, .164, .139, "Gold")
	cues.append(func(): moving.rotation.x = -1.67 * (1. - hit))


func _camera():
	for j in 3:
		var az = j * TAU / 3.
		bar(body, Vector3(.194 * cos(az), 0, .167 * sin(az)), Vector3(0, .239, 0), .025)
	box(body, 0, .337, 0, .319, .214, .165)
	box(body, 0, .337, .084, .31, .205, .012, "Gold")
	moving.position = Vector3(0, .317, .092)
	var bellows = cast(moving, "Bellows", Vector3.ZERO, Vector3(.199, .172, .157))
	bellows.rotation.x = PI * .5
	_disc(moving, 0, 0, .157, .154, "Nickel")
	_disc(moving, 0, 0, .173, .121, "Black")
	ball(moving, -.021, .022, .184, .023, .017, .008)
	_actor(body, 0, .489, .047, .87)
	_mitt(-.159, .359, 0, -1)
	_mitt(.159, .359, 0, 1)
	ball(hands[0][0], 0, .16, 0, .231, .33, .23, "Black")
	cues.append(func(): moving.scale.z = .98 + .08 * lift - .53 * hit)


func _scales():
	ball(body, 0, .04, 0, .379, .079, .214, "Gold")
	bar(body, Vector3.ZERO, Vector3.UP * .439, .045, "Gold")
	moving.position = Vector3.UP * .4
	box(moving, 0, 0, 0, .598, .024, .033, "Gold")
	for s in [-1, 1]:
		var scale = cast(moving, "Pan", Vector3(.251 * s, 0, 0))
		for j in [-1, 1]:
			bar(scale, Vector3.ZERO, Vector3(.071 * j, -.17, 0), .007)
		ball(scale, 0, -.18, 0, .185, .053, .182, "Gold")
		ball(scale, 0, -.112, 0, .108, .124, .103, "Gold")
		cues.append(func(): scale.rotation.z = -moving.rotation.z)
		_mitt(s * .049, .274, 0, s, .23)
	_disc(body, 0, .299, .042, .237, "Black")
	_disc(body, 0, .299, .065, .212)
	_actor(body, 0, .302, .09, .89)
	cues.append(func(): moving.rotation.z = .105 * lift + .31 * flourish)


func _wireless():
	box(body, 0, .076, 0, .432, .152, .245)
	box(body, 0, .079, .126, .38, .111, .023, "Nickel")
	for s in [-1, 1]:
		_disc(body, s * .151, .079, .15, .054, "Gold")
	for j in 20:
		var trace = box(body, (j - 9.5) * .011, .076, .147, .009, .017, .007, "Gold")
		cues.append(func(): trace.position.y = .078 + (.017 + .015 * hit) * sin(j * .62 + b * PI))
	bar(body, Vector3(0, .12, -.06), Vector3(0, .36, -.105), .067)
	moving.position = Vector3(0, .351, -.105)
	for j in 9:
		_disc(moving, 0, 0, j * .022, .093 + .328 * pow(j / 8., 2.), "Gold" if j == 8 else "Black")
	_disc(moving, 0, 0, .203, .376, "Nickel")
	_actor(moving, 0, 0, .238, 1.28)
	_mitt(-.126, .288, .01, -1)
	_mitt(.126, .288, .01, 1)
	notes(body, Vector3(.159, .465, 0), .39)
	cues.append(func(): moving.rotation.y = .22 * lift + .38 * flourish)


func _clocks():
	box(body, 0, .03, 0, .541, .06, .204)
	box(body, 0, .311, -.063, .53, .532, .035)
	for j in 9:
		var clock = cast(body, "Pledge", Vector3((j % 3 - 1) * .17, .144 + floorf(j / 3.) * .167, 0))
		_disc(clock, 0, 0, 0, .165, "Gold")
		_disc(clock, 0, 0, .025, .146)
		_actor(clock, 0, -.007, .04, .528, j % 2 == 0)
		var hand = cast(clock, "Minute", Vector3(0,0,.065))
		var hour = cast(clock, "Hour", Vector3(0,0,.057))
		box(hand,0,.031,0,.006,.062,.005)
		box(hour,0,.019,0,.009,.038,.005)
		cues.append(
			func():
				var ring = time - .34 - j * .114
				clock.rotation.z = .31 * sin(39. * ring) * exp(-7. * ring) if ring > 0. else 0.
				var rest = 1. - smoothstep(-.15,0.,ring) + smoothstep(.44,.86,ring)
				hand.rotation.z = -PI * .5 * rest
				hour.rotation.z = -PI * .375 * rest
		)
	_mitt(-.24, .28, 0, -1)
	_mitt(.24, .28, 0, 1)


func _laundry():
	box(body, 0, .034, 0, .549, .067, .21)
	for s in [-1, 1]:
		box(body, .221 * s, .179, 0, .047, .285, .126, "Nickel")
		_mitt(.229 * s, .215, 0, s)
	for j in 2:
		var roller = moving if j == 0 else extra
		roller.position = Vector3(0, .143 + .114 * j, .063)
		bar(roller, Vector3(-.2, 0, 0), Vector3(.2, 0, 0), .112, "Pearl")
		box(roller, 0, 0, .056, .39, .009, .006, "Nickel")
		cues.append(func(): roller.rotation.x = (b + .68 * hit) * (j * 2 - 1))
	_actor(body, 0, .355, .08, 1.)
	var iron = cast(body, "Iron", Vector3(-.24, .079, .182))
	ball(iron, 0, .088, 0, .155, .222, .082, "Nickel")
	box(iron, 0, 0, 0, .178, .032, .094, "Gold")
	_actor(iron, 0, .082, .049, .621, true)
	cues.append(func(): iron.rotation.z = -.138 * lift - .33 * hit)


func _paint():
	bar(body, Vector3.ZERO, Vector3.UP * .336, .332, "Pearl")
	for y in [.012, .334]:
		bar(body, Vector3.UP * y, Vector3.UP * (y + .024), .359, "Nickel")
	bar(body, Vector3.UP * .347, Vector3.UP * .364, .334, "Gold")
	_actor(body, 0, .203, .169, 1.14)
	ball(body, .05, .344, .16, .12, .074, .037, "Gold")
	ball(body, .064, .297, .167, .029, .116, .031, "Gold")
	for s in [-1, 1]:
		_mitt(.157 * s, .198, 0, s)
		ball(body, s * .116, .303, .119, .034, .114, .023, "Gold")
	moving.position = Vector3(0, .353, -.159)
	bar(moving, Vector3(0, 0, .159), Vector3(0, .024, .159), .35, "Nickel")
	cues.append(func(): moving.rotation.x = -.84 - .13 * lift - .68 * hit)


func _pumps():
	box(body, 0, .024, 0, .542, .046, .216, "Nickel")
	for s in [-1, 1]:
		var spout = moving if s == -1 else extra
		spout.position.x = .134 * s
		bar(spout, Vector3.UP * .045, Vector3.UP * .339, .117, "Nickel")
		bar(spout, Vector3.UP * .22, Vector3(0, .22, .139), .034)
		bar(spout, Vector3(0, .22, .139), Vector3(0, .168, .139), .034)
		bar(spout, Vector3.UP * .31, Vector3(.07 * s, .462, 0), .033)
		ball(spout, .072 * s, .462, 0, .103, .057, .057)
		ball(spout, 0, .309, 0, .178, .153, .143)
		_actor(spout, 0, .317, .076, .715)
		_mitt(.182 * s, .229, 0, s)
		var syrup = bar(body, Vector3(.134 * s, .051, .139), Vector3(.134 * s, .173, .139), .013, "Gold")
		cues.append(
			func():
				spout.scale.y = 1. - .076 * lift * s - .126 * hit
				syrup.visible = time > .34 and time < 1.19
		)


func play(delta, t):
	time = t
	plunger.position.y = .07 - .024 * smoothstep(.19, .29, t) * (1. - smoothstep(.34, .5, t))
	var phase = maxf(0., time - .34)
	hit = sin(PI * clampf(phase / .44, 0., 1.))
	flourish = sin(phase * 18.) * exp(-3.6 * phase)
	tick(delta)
	var beat_wave = sin(b * PI + trade * .41)
	var sway = .032 * beat_wave
	var up = .025 * pulse
	match effort:
		"punch":
			up += .089 * hit - .062 * snap
		"dab":
			sway += .106 * hit
			up += .043 * snap
		"flick":
			sway += .19 * flourish + .036 * snap
		"wring":
			body.rotation.y = .142 * beat_wave + .34 * flourish
		"press":
			up -= .099 * hit + .038 * pulse
		"slash":
			sway += .21 * flourish + .045 * lift
	body.rotation.z = sway
	body.scale = Vector3(1. - up * .49, 1. + up + pride * .039, 1. - up * .49)
	for item in hands:
		var s = item[2]
		item[0].position = (
			item[1] + Vector3(.03 * lift, .073 * beat_wave * s + .123 * hit + .07 * pride, .045 * hit)
		)
		item[0].rotation.z = s * (.26 + .45 * beat_wave + .62 * hit)
	light.light_energy = .53 + .07 * pulse + (.99 if trade == 4 else .31) * hit
	slip.visible = time > .34
	slip.position.z = .083 + .213 * smoothstep(.34, .72, time)
	for j in rays.size():
		var a = (j - 2.5) * .52
		var u = clampf((phase - j * .017) / .45, 0., 1.)
		var ray = rays[j]
		ray.visible = u > 0. and u < 1.
		ray.rotation.z = -a
		ray.position = Vector3(0, .34, .12) + Vector3(sin(a), cos(a), .1) * (.212 + .24 * u)
		ray.scale = Vector3.ONE * maxf(.001, sin(PI * u))
