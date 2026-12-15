extends Node3D
## A dry-stamp enamelling machine. Aim at a die or a pinned sample.
## All moving contacts are in the same coordinates as the plates and the glove.
const Plate = preload("res://showcase/v4/enamel_plate.gd")
const Joinery = preload("res://showcase/shop_backdrops.gd")
const Device = preload("res://showcase/input_device.gd")
const CATALOGUE = [2, 160, 301, 454]
const DIES = ["INK", "CUT", "RIM", "PRESS", "PIN"]
const POS = Vector3(10.515, 0., 63.01)
const BUTTON = .426
var town
var carriage
var platen
var rail = []
var makers = [0, 0, 0, 0]
var designs = CATALOGUE.duplicate()
var buttons = []
var words = []
var targets = []
var lamps = []
var clicks = []
var proof
var design = 1
var feeling = -1
var last = -1
var age = 1.
var armed = 0.
var notice = ""
var life = 0.
var hint = ""
var near = false
var service
var last_result = -1
var loaded = false
var available = true
var sound
var task_light = OmniLight3D.new()


func label(text, at, width):
	var title = Label3D.new()
	title.font = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
	title.text = text
	title.font_size = 64
	title.pixel_size = (
		width / maxf(1., title.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x)
	)
	title.modulate = Color("ffe9b5")
	title.outline_size = 3
	title.outline_modulate = Color("21172a")
	title.position = at
	add_child(title)
	return title


func install(shops, demo):
	town = demo
	shops.add_child(self)
	position = POS
	rotation.y = PI * .5
	# The press replaces this shop's free-standing rack. Its colliders and
	# trim belong to the same native assembly. Keep the fitted drawers behind.
	var cell = demo.world.passage_region.cell_nodes["shop_hardware_paint"]
	for n in cell.find_children("*glass_rack__*", "", true, false):
		if not str(n.name).contains("storm_shop_hardware_paint_glass_rack__"):
			continue
		if n is GeometryInstance3D:
			n.hide()
		elif n is CollisionObject3D:
			n.collision_layer = 0
			n.collision_mask = 0
		elif n is CollisionShape3D:
			n.set_deferred("disabled", true)
	var kit = Joinery.new()
	add_child(kit)
	var iron = kit._tone(Color("241b30"), "gloss")
	var lacquer = kit._tone(Color("145754"), "gloss")
	var brass = kit._tone(Color("efb253"), "metal")
	var pearl = kit._tone(Color("fff1c8"), "gloss")
	var pilot = kit._tone(Color("fc9f49"), "glow")
	for section in [
		[.5, .14, 2.25, .96, .28, lacquer],
		[.13, .15, 2.30, .16, .34, iron],
		[.235, .15, 2.26, .028, .33, brass],
		[.93, .185, 2.34, .075, .39, brass],
		[1.62, .057, 2.28, 1.41, .14, iron],
		[1.08, .18, 2.31, .25, .36, lacquer],
		[1.24, .16, 2.34, .068, .33, brass],
		[2.14, .12, 2.34, .052, .25, brass],
		[2.26, .125, 2.28, .18, .22, lacquer],
		[2.38, .13, 2.16, .067, .245, brass],
		[2.44, .13, 1.76, .055, .205, iron],
	]:
		kit._box(
			kit,
			Vector3(0, section[0], section[1]),
			Vector3(section[2], section[3], section[4]),
			section[5]
		)
	for side in [-1, 1]:
		for x in [.56, 1.113]:
			kit._drum(kit, Vector3(side * x, 1.7, .174), .026, .85, brass)
			for y in [1.32, 2.063]:
				kit._drum(kit, Vector3(side * x, y, .174), .043, .067, pearl)
		for i in 4:
			var leaf = kit._box(
				kit,
				Vector3((.779 + i * .073) * side, 2.26, .245),
				Vector3(.032, .134 - i * .018, .03),
				pilot
			)
			leaf.rotation.z = -.28 * side
	for x in [-.84, -.28, .28, .84]:
		kit._box(kit, Vector3(x, .563, .277), Vector3(.51, .56, .036), iron)
		for j in 6:
			kit._box(kit, Vector3(x, .39 + j * .069, .3), Vector3(.407, .029, .012), lacquer)
		for j in [-1, 1]:
			kit._bead(kit, Vector3(x + j * .204, .796, .297), .015, brass)
	label("ORISON   •   ENAMEL WORKS", Vector3(0, 2.263, .247), 1.36)
	carriage = Plate.new()
	add_child(carriage)
	carriage.position = Vector3(0, 1.738, .20)
	carriage.scale = Vector3.ONE * .975
	carriage.fit(design)
	proof = label("MOONFLOWER", Vector3(0, 1.353, .21), .52)
	proof.pixel_size = .00088
	platen = kit._box(self, Vector3(0, 2.066, .224), Vector3(1.045, .068, .135), brass)
	for i in 5:
		var x = (i - 2) * .431
		var pin = Vector3(x, 1.135, BUTTON)
		targets.append(pin)
		var bezel = kit._ring(kit, pin - Vector3.BACK * .063, .093, .013, brass)
		bezel.rotation.x = PI * .5
		var tint = [
			Color("0abab5"), Color("dc414f"), Color("fdc53a"), Color("ff8150"), Color("77d4fe")
		][i]
		var key = kit._drum(
			self, pin - Vector3.BACK * .034, .083, .079, kit._tone(tint, "gloss"), .066
		)
		key.rotation.x = PI * .5
		key.material_override.emission_enabled = true
		key.material_override.emission = tint
		buttons.append(key)
		var bulb = kit._bead(self, Vector3(x, 1.252, .34), .018, kit._tone(tint))
		bulb.material_override.emission_enabled = true
		bulb.material_override.emission = tint
		lamps.append(bulb)
		words.append(label(DIES[i], Vector3(x, .999, .406), .147 if i != 3 else .207))
		clicks.append(demo.street_scene.house.chime(self, 329.6 * [1., 1.25, 1.5, 2., 1.875][i]))
	for i in 4:
		var at = Vector3(-.834 if i < 2 else .834, 1.894 if i % 2 == 0 else 1.49, .174)
		targets.append(at)
		var sample = Plate.new()
		add_child(sample)
		sample.position = at
		sample.scale = Vector3.ONE * .453
		sample.fit(designs[i])
		rail.append(sample)
		words.append(label("HOUSE", at + Vector3(0, -.166, .006), .21))
		words.back().pixel_size = .00099
	# A projecting hood shields the operator and lights the metal dies.
	kit._box(kit, Vector3(0, 2.421, .354), Vector3(1.52, .047, .305), brass)
	kit._box(kit, Vector3(0, 2.387, .421), Vector3(1.39, .032, .111), pilot)
	kit._box(kit, Vector3(0, .59, .323), Vector3(.762, .231, .034), brass)
	kit._box(kit, Vector3(0, .59, .343), Vector3(.733, .20, .021), iron)
	label("ONE CENT", Vector3(0, .594, .363), .511)
	kit._bake()
	add_child(task_light)
	task_light.position = Vector3(0, 2.32, .76)
	task_light.light_color = Color("ffdfad")
	task_light.light_specular = .035
	task_light.light_energy = .64
	task_light.omni_range = 3.14
	task_light.hide()
	kit.add_child(kit.guards)
	var solid = CollisionShape3D.new()
	kit.guards.add_child(solid)
	solid.shape = BoxShape3D.new()
	solid.shape.size = Vector3(2.33, 2.35, .41)
	solid.position = Vector3(0, 1.176, .188)
	sound = AudioStreamPlayer3D.new()
	add_child(sound)
	sound.position = Vector3.UP * 1.15
	sound.stream = preload("res://assets/audio/freesound/processed/mechanical/elevator_bell.ogg")
	sound.volume_db = -16.
	sound.max_distance = 7.
	update_proof()


func moving():
	return last >= 0 and age < .41


func touch():
	return to_global(targets[last])


func aimed():
	var eye = town.player.camera
	var p = to_local(eye.global_position)
	var ray = global_basis.inverse() * -eye.global_basis.z
	if p.z < .43 or p.z > 2.99 or ray.z > -.45:
		return -1
	var at = p + ray * ((BUTTON - p.z) / ray.z)
	if absf(at.y - 1.123) < .161 and absf(at.x) < 1.068:
		return clampi(roundi(at.x / .431) + 2, 0, 4)
	at = p + ray * ((.19 - p.z) / ray.z)
	for i in range(5, 9):
		var d = at - targets[i]
		if absf(d.x) < .243 and absf(d.y) < .18:
			return i
	if absf(at.x) < 1.24 and at.y > .6 and at.y < 2.55:
		return 9
	return -1


func update_proof():
	carriage.fit(design)
	var n = design - 1
	proof.text = (
		"%s   •   %s   •   %s"
		% [Plate.HUES[n & 7], Plate.MOTIFS[(n >> 3) & 7], Plate.BORDERS[n >> 6]]
	)


func say(line):
	notice = line
	life = 2.55


func owned():
	return service.plate if service else town.private_plate()


func reset_rail():
	var seats = service.samples.keys() if service and available else []
	for i in 4:
		var seat = seats[i] if i < seats.size() else 0
		var code = service.samples[seat] if seat else CATALOGUE[i]
		if makers[i] != seat or designs[i] != code:
			designs[i] = code
			makers[i] = seat
			rail[i].fit(code)
			words[5 + i].text = "SEAT %d" % seat if seat else "HOUSE"


func refresh():
	var active = town.stand.jam if town.stand.dedicated else null
	if active != service:
		service = active
		loaded = false
		design = 1
		update_proof()
		armed = 0.
		life = 0.
		last_result = service.result_no if service else -1
	available = not service or (service.plate_ready and service.seat > 0 and not service.message)
	if available and not loaded:
		loaded = true
		design = maxi(1, owned())
		update_proof()
	if service and last_result != service.result_no:
		last_result = service.result_no
		say(service.press_status)
		if service.press_status.begins_with("Delivered"):
			sound.play()
	words[4].text = ("UNPIN" if service.pinned else "PIN") if service else "ROLL"
	reset_rail()


func prompted():
	var use_key = Device.pick("E / click", "A")
	if not available:
		return "Connecting to the club press" if not service.message else "Club press offline"
	if service and service.striking:
		return "Waiting for the press"
	if life > 0.:
		return notice
	if feeling >= 5 and feeling < 9:
		var seat = makers[feeling - 5]
		return use_key + ("   Try seat %d’s sample" % seat if seat else "   Try a house sample")
	return die_label(use_key)


func die_label(use_key):
	match feeling:
		0:
			return use_key + "   Change ink   •   " + Plate.HUES[(design - 1) & 7]
		1:
			return use_key + "   Change emblem   •   " + Plate.MOTIFS[((design - 1) >> 3) & 7]
		2:
			return use_key + "   Change border   •   " + Plate.BORDERS[(design - 1) >> 6]
		3:
			return order_label(use_key)
		4:
			return sample_label(use_key)
	return "Enamel Works   •   Aim at a button or a sample"


func order_label(use_key):
	var cash = service.coins if service else town.errands.pennies
	if design == owned():
		return "This plate hangs in 4B"
	if armed > 0.:
		return use_key + "   Confirm 1¢   •   Fit this plate in 4B"
	return use_key + "   Stamp for 4B   •   1¢   /   %d¢ in purse" % cash


func sample_label(use_key):
	if not service:
		return use_key + "   Surprise me"
	if service.pinned:
		return use_key + "   Take my plate off the sample rail"
	return (
		use_key + "   Share my fitted plate in this shop"
		if owned()
		else "Stamp a plate for 4B first"
	)


func use():
	var k = aimed()
	if k < 0:
		return false
	if (
		k == 9
		or moving()
		or not near
		or town.bill.menu
		or town.bill.tucked()
		or town.stand.dedicated != (service != null)
	):
		return true
	refresh()
	if not available or (service and service.striking):
		return true
	life = 0.
	age = 0.
	last = k
	if k != 3:
		armed = 0.
	if k < 3:
		var shift = k * 3
		var n = design - 1
		design = 1 + ((n & ~(7 << shift)) | (((n >> shift) + 1) & 7) << shift)
		update_proof()
	elif k == 3:
		if design == owned():
			say("This plate hangs in 4B")
		elif (service.coins if service else town.errands.pennies) < 1:
			say("Earn a penny to stamp a plate")
		elif armed <= 0.:
			armed = 4.
		else:
			armed = 0.
			if service:
				if not service.commission(service.ENAMEL, design):
					say("The press is busy   •   Try again")
			elif town.fit_private_plate(design):
				sound.play()
				say("Delivered to 4B   •   1¢ paid")
			else:
				say("Plate not saved   •   Penny returned")
	elif k == 4:
		if service:
			if not service.pinned and design != owned():
				say("Stamp this design before pinning it")
			elif not service.commission(service.PIN, 0 if service.pinned else owned()):
				say("The press is busy   •   Try again")
		else:
			design = 1 + posmod(design + randi_range(0, 510), 512)
			update_proof()
	else:
		design = designs[k - 5]
		update_proof()
	return true


func walk(delta, inside):
	if inside != near:
		task_light.visible = inside
	if not inside:
		if near:
			service = null
			near = false
			loaded = false
			design = 1
			update_proof()
			armed = 0.
			life = 0.
			age = 1.
			reset_rail()
			feeling = -1
			animate()
		return false
	near = true
	refresh()
	var key = aimed()
	if key != feeling:
		life = 0.
		armed = 0.
	feeling = key
	life = maxf(0., life - delta)
	armed = maxf(0., armed - delta)
	if age < .21 and age + delta >= .21:
		clicks[mini(4, last)].play()
	age += delta
	animate()
	if feeling < 0 and not moving():
		return false
	hint = prompted() if feeling >= 0 else ""
	return true


func animate():
	var press = smoothstep(.08, .22, age) * (1. - smoothstep(.23, .39, age))
	for i in 5:
		var selection = feeling == i or (i == 3 and armed > 0.)
		buttons[i].position.z = BUTTON - .034 - (.052 * press if i == last else 0.)
		buttons[i].material_override.emission_energy_multiplier = .77 if selection else .18
		lamps[i].material_override.emission_energy_multiplier = 2.25 if selection else .09
	platen.position.y = 2.066 - (.396 * press if last == 3 else 0.)
	carriage.position.y = 1.738 - (.032 * press if last == 3 else 0.)
	for i in 4:
		rail[i].position.z = .174 + (.06 if feeling == i + 5 else 0.)
