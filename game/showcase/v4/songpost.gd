extends RefCounted
## The roll is eight beats, three bits each. Both cabinets and 4B sound
## the same physical bells. No player-authored text or streamed audio.
const Cabinet = preload("res://showcase/v4/songpost_cabinet.gd")
const Link = preload("res://showcase/v4/songpost_link.gd")
const Pit = preload("res://showcase/v4/pit.gd")
const InputDevice = preload("res://showcase/input_device.gd")
# The coloured banks at the market duplicate their four keys. A controller
# stops just once per bank, then passes the four handles below the keyboard.
const YARD_KEYS = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
const MARKET_KEYS = [0, 4, 8, 9, 10, 11]
const STEP = .24
const NOTES = ["Rest", "Low G", "Low B", "D", "E", "G", "B", "High D"]
const START = 11299161
const PRESET = 2765103
var baths
var gardens
var tower
var stage = preload("res://showcase/v4/recital.gd").new()
var walk = preload("res://showcase/v4/market_walk.gd").new()
var market = preload("res://showcase/v4/night_market.gd").new()
var town
var ward
var booths = []
var private_sample = 0
var private_album = 0
var file_path = ""
var draft = START
var active = 0
var link
var last_result = 0
var hint = ""
var selected = 0
var preview_id = 0
var preview_tune = 0
var key = -1
var pad_key = -1
var age = 1.
var pressed = -1
var contact = Vector3.INF
var armed = 0.
var order = []
var notice = ""
var life = 0.
var playing = 0
var time = 0.
var beat = -1
var voices = []
var sounds = 0
var roll_attacks = 0
var card
var needles = []
var paper_tune = -1
var paper_beat = -1
var glow = []


func install(demo, w):
	town = demo
	ward = w
	file_path = town.enamel_path.get_basename() + "_songpost.cfg"
	var cfg = ConfigFile.new()
	if FileAccess.file_exists(file_path) and cfg.load(file_path) == OK:
		private_sample = int(cfg.get_value("cards", "filed", 0))
		private_album = int(cfg.get_value("cards", "album", 0))
		if not Link.valid(private_sample):
			private_sample = 0
		if not Link.valid(private_album):
			private_album = 0
	for i in 2:
		var centre = [Link.YARD, Link.HALL][i]
		var ground = w.blocks.ground(centre)
		if not ground:
			push_warning("Songpost has no floor")
			return
		var booth = Cabinet.new()
		w.add_child(booth)
		booth.position = ground.position
		booth.rotation.y = -PI * .5 if i == 0 else 0.
		w.service.guard(w, booth.transform, Vector3(1.86, 2.85, 1.16))
		booth.install(i == 1)
		booths.append(booth)
		idle(i)
		var lamp = OmniLight3D.new()
		booth.add_child(lamp)
		lamp.position = Vector3(.0, 2.31, 1.23)
		lamp.light_color = Color("ffd68c" if i == 0 else "ffd7b2")
		lamp.light_energy = 1.29
		lamp.omni_range = 3.7
		lamp.visible = false
		glow.append(lamp)
	market.install(w)
	stage.shell.install(w)
	preload("res://showcase/v4/market_blades.gd").new().install(w)
	walk.install(w.calls)


func idle(i):
	booths[i].display(START if not i else PRESET, -1, -1, false)
	booths[i].set_action("FILE" if not i else "BUY")
	booths[i].set_caption("CUT A TUNE" if not i else "PLAY A POSTCARD")


func store(sample, keep):
	var cfg = ConfigFile.new()
	cfg.set_value("cards", "filed", sample)
	cfg.set_value("cards", "album", keep)
	if cfg.save(file_path) != OK:
		say("Could not save this postcard")
		return false
	private_sample = sample
	private_album = keep
	return true


func fitted():
	return link.last if link else private_album


func personal_room():
	if town.district() != "orison":
		return false
	var h = town.street_scene.house
	var p = h.to_local(town.player.global_position)
	if link:
		var jam = town.stand.jam
		if not jam.seat or jam.message or not jam.home or jam.kind == jam.VISIT:
			return false
	return absf(p.y - h.H * 3.) < 1.3 and p.x > .15 and p.x < 5.9 and p.z < -1.9 and p.z > -7.55


func mount(h):
	card = Node3D.new()
	card.name = "SongpostPlayer"
	h.add_child(card)
	card.position = Vector3(.213, 11.22, -4.97)
	card.rotation.y = PI * .5
	# A brass music strip below the enamel plaque. Eight sliding pegs
	# trace the tune's contour and light on their own beat.
	block(card, Vector3.ZERO, Vector3(.99, .262, .06), "994f22")
	block(card, Vector3(0., 0., .036), Vector3(.96, .235, .018), "103436")
	for i in 8:
		var x = -.17 + .084 * i
		block(card, Vector3(x, 0, .049), Vector3(.012, .17, .015), "17131a")
		needles.append(block(card, Vector3(x, 0, .063), Vector3(.055, .027, .034), "ffcb70"))
	var label = Label3D.new()
	card.add_child(label)
	label.font = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
	label.text = "SONG\nPOST"
	label.font_size = 56
	label.position = Vector3(-.348, .0, .057)
	label.pixel_size = .00143
	label.outline_size = 2
	label.modulate = Color("ffd59d")


func block(parent, at, extent, paint):
	var node = MeshInstance3D.new()
	node.mesh = BoxMesh.new()
	node.mesh.size = extent
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(paint)
	m.metallic = .32
	m.roughness = .47
	m.emission = Color(paint)
	m.emission_energy_multiplier = 2.
	node.material_override = m
	node.position = at
	parent.add_child(node)
	return node


func paper():
	if not is_instance_valid(card):
		mount(town.street_scene.house)
	card.show()
	var tune = fitted()
	if paper_tune == tune and paper_beat == beat:
		return
	paper_tune = tune
	paper_beat = beat
	for i in 8:
		var n = (tune >> (3 * i)) & 7
		needles[i].position.y = (n - 3.5) * .02
		needles[i].scale.y = 1.6 if beat == i else (1. if n else .35)
		needles[i].material_override.emission_enabled = i == beat


func button(i):
	if i == 12:
		return card.to_global(Vector3(0., 0., .083))
	var pos = Vector3((i - 3.5) * .192, 1.12, .58)
	if i >= 8:
		pos = Vector3((i - 9.5) * .386, .84, .58)
	return booths[active - 1].to_global(pos)


func aimed():
	if not active:
		return -1
	var eye = town.player.camera
	var item = card if active == 3 else booths[active - 1]
	var ray = item.global_basis.inverse() * -eye.global_basis.z
	var p = item.to_local(eye.global_position)
	var front = .08 if active == 3 else .58
	if p.z < front or p.z > 3.25 or ray.z > -.38:
		return -1
	var hit = p + ray * ((front - p.z) / ray.z)
	if active == 3:
		return 12 if absf(hit.x) < .52 and absf(hit.y) < .165 else -1
	if absf(hit.x) > .93 or hit.y < .57 or hit.y > 2.91:
		return -1
	if absf(hit.x) <= .779:
		if absf(hit.y - 1.12) <= .134:
			return clampi(roundi(hit.x / .192 + 3.5), 0, 7)
		if absf(hit.y - .84) <= .135:
			return clampi(roundi(hit.x / .386 + 1.5), 0, 3) + 8
	return 13


func say(words):
	notice = words
	life = 2.35


func moving():
	return active and age < .40


func reset():
	if active in [1, 2]:
		idle(active - 1)
	active = 0
	hint = ""
	key = -1
	pad_key = -1
	pressed = -1
	age = 1.
	life = 0.
	selected = 0
	armed = 0.
	order.clear()
	preview_id = 0
	preview_tune = 0
	stop()


func stop():
	playing = 0
	beat = -1
	for player in voices:
		player.stop()


func chime(note):
	if not note:
		return
	if not voices:
		for i in 7:
			var source = Pit.make(ward, 0, i)
			source.bus = "Music"
			source.volume_db = -13.
			source.max_polyphony = 2
			voices.append(source)
	var player = voices[note - 1]
	player.global_position = card.global_position if active == 3 else button(3)
	player.play()
	sounds += 1


func play(code):
	stop()
	if code:
		roll_attacks = 0
		playing = code
		time = 0.
		tick(0.)


func tick(delta):
	if not playing:
		return
	# Preserve every punch across a long streaming frame.
	time += minf(delta, STEP)
	var step = floori(time / STEP)
	if step >= 8:
		playing = 0
		beat = -1
	elif step != beat:
		beat = step
		var note = (playing >> (beat * 3)) & 7
		if note:
			roll_attacks += 1
			chime(note)


func available():
	return (
		not link
		or (
			link.ready
			and link.booth == active
			and town.stand.jam.seat
			and not town.stand.jam.message
		)
	)


func my_id():
	return link.own_id if link else private_sample


func my_tune():
	return link.own_tune if link else private_sample


func sample_id():
	if not link:
		return (private_sample if private_sample else START) if not selected else PRESET
	return link.offers[selected * 2]


func sample():
	if not link:
		return sample_id()
	return link.offers[selected * 2 + 1]


func code_on_roll():
	if active == 1:
		return my_tune() if my_id() else draft
	return sample() if sample() else (START if not selected else PRESET)


func command():
	if active == 1:
		return [Link.RECALL, my_id()] if my_id() else [Link.FILE, draft]
	return [Link.BUY, sample_id()]


func listen():
	preview_id = sample_id() if active == 2 else 0
	preview_tune = code_on_roll()
	play(preview_tune)
	if active == 2 and not preview_id:
		say("House demonstration   ·   No card for sale")


func transact():
	if active == 1 and not my_id() and not Link.valid(draft):
		say("Punch at least two notes first")
		return
	if active == 2:
		if not sample_id():
			say("No postcard here   ·   Cut one in the yard")
			return
		if preview_id != sample_id() or preview_tune != sample():
			say("Press Play to hear this card first")
			return
		if sample() == fitted():
			say("Already playing in your 4B")
			return
		if link and town.stand.jam.coins < 1:
			say("You need one club penny")
			return
	if armed <= 0. or order != command():
		order = command()
		armed = 4.
		return
	armed = 0.
	if link:
		if not link.submit(town.stand.jam, order[0], order[1]):
			say("Finish your current offer first")
	elif active == 1:
		var recalling = private_sample != 0
		if store(0 if recalling else draft, private_album):
			say("Recalled" if recalling else "Filed   ·   Pick it up at the market")
	elif store(private_sample, sample()):
		say("Delivered to your personal 4B")


# Looking at the case is enough to find a key. The player can still walk away.
func select_key(next, hit):
	pad_key = next
	key = next if next >= 0 else hit
	armed = 0.
	life = 0.


func pad_move(hit, direction):
	var keys = YARD_KEYS if active == 1 else MARKET_KEYS
	var current = pad_key if pad_key >= 0 else hit
	if active == 2 and current < 8:
		current = 0 if current < 4 else 4
	var index = keys.find(current)
	if index < 0:
		index = -1 if direction > 0 else 0
	select_key(keys[posmod(index + direction, keys.size())], hit)


func use(event):
	if is_instance_valid(baths) and baths.use(event):
		return true
	if is_instance_valid(gardens) and gardens.use(event):
		return true
	if is_instance_valid(tower) and tower.use(event):
		return true
	if town.arranger.use(town, event) or town.turntable.use(town, event):
		return true
	if (
		town.bill.menu
		or town.bill.tucked()
		or town.bill.shared_card()
		or town.street_scene.zoom
		or not (active or stage.stage)
		or not event.is_pressed()
		or event.is_echo()
	):
		return false
	var click = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	var e = event is InputEventKey and (event.keycode == KEY_E or event.physical_keycode == KEY_E)
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	var use_key = click or e or InputDevice.is_use(event) or event.is_action_pressed("interact")
	var pad = event as InputEventJoypadButton
	if not use_key and not pad:
		return false
	if use_key and stage.ask(self):
		return true
	var i = aimed()
	if active in [1, 2] and i >= 0:
		if town.street_scene._reading_bill():
			return false
		if pad and InputDevice.is_pad_back(pad):
			if pad_key < 0 and armed <= 0.:
				return false
			select_key(-1, i)
			return true
		if pad and not use_key and pad.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			if town.cinema.gameplay_binding(pad):
				return false
			if available() and not (link and link.pending):
				pad_move(i, 1 if pad.button_index == JOY_BUTTON_DPAD_RIGHT else -1)
			return true
		if pad and use_key and pad_key >= 0:
			i = pad_key
		elif pad and use_key and i == 13:
			if available() and not (link and link.pending):
				select_key(8 if active == 1 and my_id() else 0, i)
			return true
		elif not pad and pad_key >= 0:
			select_key(-1, i)
	if not use_key:
		return false
	if i < 0 or i > 12:
		return false
	if key != i or (i != 12 and not available()) or (link and link.pending):
		return true
	age = 0.
	pressed = i
	contact = button(i)
	life = 0.
	if i != 10:
		armed = 0.
	if i == 12 or i == 11:
		if fitted():
			play(fitted())
			say("Your last postcard")
		else:
			say("Pick up a postcard at the market")
	elif i == 8:
		listen()
	elif i == 10:
		transact()
	elif active == 1:
		if my_id():
			say("Recall the filed tune to edit")
		elif i == 9:
			draft = 0
			for j in 8:
				draft |= randi_range(0 if j % 2 else 1, 7) << (j * 3)
			play(draft)
		else:
			stop()
			var n = ((draft >> (3 * i)) + 1) & 7
			draft = (draft & ~(7 << (3 * i))) | (n << (3 * i))
			chime(n)
	elif i == 9:
		if link and link.pages > 1:
			selected = 0
			link.page = (link.page + 1) % link.pages
			link.ready = false
			link.offers.fill(0)
			preview_id = 0
			stop()
		else:
			selected = 1 - selected
			listen()
	else:
		selected = 0 if i < 4 else 1
		listen()
	return true


func line():
	if life > 0.:
		return notice
	var tap = InputDevice.pick("E / click", "A") + "   "
	if active == 3:
		return tap + "Play your Songpost card"
	if not available():
		return (
			"Songpost   ·   Waiting for the club"
			if not town.stand.jam.message
			else "Songpost   ·   Club offline"
		)
	if link and link.pending:
		return "Sending to the night clerk"
	if armed > 0.:
		if active == 2:
			if not link:
				return tap + "Confirm for 4B   ·   Free"
			return tap + ("Replace last tune   ·   Pay 1¢" if fitted() else "Confirm   ·   Pay 1¢")
		if my_id():
			return tap + "Confirm withdrawal"
		return tap + ("Confirm sale listing   ·   1¢" if link else "Confirm filing for the market")
	match key:
		8:
			return tap + "Listen to the roll"
		9:
			return tap + ("Roll a tune" if active == 1 else "Next sheet or sample")
		10:
			if active == 2:
				if not sample_id():
					return "No card here   ·   Try the yard"
				return (
					tap
					+ (
						"Buy for 1¢   ·   %d¢ in purse" % town.stand.jam.coins
						if link
						else "Take home for free"
					)
				)
			if my_id():
				return tap + "Withdraw from sale"
			return (
				tap
				+ (
					"List for 1¢   ·   Stays on sale while away"
					if link
					else "File for collection at the market"
				)
			)
		11:
			return tap + "Play last postcard"
	if key >= 0 and key < 8:
		if active == 2:
			return tap + ("Hear card A" if key < 4 else "Hear card B")
		if my_id():
			return "Filed   ·   Recall before editing"
		return tap + "Beat %d   ·   %s" % [key + 1, NOTES[(draft >> (3 * key)) & 7]]
	return (
		"Songpost   ·   Choose a card to hear"
		if active == 2
		else "Songpost   ·   Aim at the eight ivory keys"
	)


func refresh(delta):
	if link:
		if last_result != link.result_no:
			last_result = link.result_no
			say(link.result)
			armed = 0.
		if active == 1 and available() and link.own_id:
			draft = link.own_tune
	if armed > 0. and (not available() or order != command()):
		armed = 0.
		say("The list changed   ·   Check the roll")
	if active == 2 and link and preview_id and preview_id != sample_id():
		preview_id = 0
		stop()
	age += delta
	armed = maxf(0., armed - delta)
	life = maxf(0., life - delta)
	tick(delta)
	var next = aimed()
	if pad_key >= 0:
		if next < 0 or not InputDevice.is_pad() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			select_key(-1, next)
		else:
			next = pad_key
	if key != next:
		armed = 0.
		life = 0.
	key = next
	hint = line() if key != -1 else ""
	if active == 3:
		return
	if key >= 0 and InputDevice.is_pad() and available() and not (link and link.pending):
		if key == 13:
			hint = "D-pad ← →   Choose a key   ·   A   Select"
		elif armed > 0.:
			hint += "   ·   B   Cancel"
		elif life <= 0.:
			hint += "   ·   D-pad ← →   Choose" + ("   ·   B   Back" if pad_key >= 0 else "")
	var booth = booths[active - 1]
	var message = "EIGHT BEATS"
	var action = "FILE"
	if active == 2:
		action = "BUY" if link else "TAKE"
		message = "CARD A" if not selected else "CARD B"
		if link:
			message += (
				("   1¢" if sample_id() else "   FREE DEMO")
				+ "   %d / %d" % [link.page + 1, link.pages]
			)
	elif my_id():
		message = "FILED   •   1¢" if link else "AT THE MARKET"
		action = "RECALL"
	if armed > 0.:
		message = "ONCE MORE TO CONFIRM"
	var roll = playing if playing else code_on_roll()
	booth.set_caption(message)
	booth.set_action(action)
	booth.display(roll, beat, pressed if age < .26 and age > .09 else -1, armed > 0., pad_key)


func advance(delta):
	if not is_instance_valid(tower) and is_instance_valid(ward.railway.deck):
		tower = preload("res://showcase/v4/tower.gd").new()
		ward.railway.deck.add_child(tower)
		tower.install(town, ward.railway)
		gardens = preload("res://showcase/v4/garden_roof.gd").new()
		ward.railway.deck.add_child(gardens)
		gardens.install(town, ward.railway)
		baths = preload("res://showcase/v4/baths.gd").new()
		ward.railway.deck.add_child(baths)
		baths.install(town, ward.railway)
	if is_instance_valid(baths):
		baths.advance(delta)
	if is_instance_valid(gardens):
		gardens.advance(delta)
	if is_instance_valid(tower):
		tower.advance(delta)
	if booths.size() != 2:
		return
	var street = town.district() == "street"
	var p = ward.to_local(town.player.global_position)
	var now = town.stand.jam.post if town.stand.dedicated else null
	if link != now:
		reset()
		link = now
		last_result = now.result_no if now else 0
		draft = START
	var station = Link.location(p) if street else 0
	var indoors = not street and personal_room() and fitted() > 0
	if indoors:
		station = 3
	var free = not town.bill.menu and not town.bill.tucked() and not town.street_scene.zoom
	if not free:
		station = 0
	stage.advance(self, p, free and street, delta)
	if station != active:
		reset()
		active = station
	if is_instance_valid(card) and not indoors:
		card.hide()
	if indoors:
		paper()
	if street:
		market.advance(ward, p, delta)
	for i in 2:
		glow[i].visible = street and p.distance_squared_to(booths[i].position) < 14. * 14.
	if active:
		refresh(delta)
	else:
		hint = stage.hint
	walk.advance(self, p, delta)


func guide(pinned):
	if hint or not pinned or town.district() != "street" or booths.size() != 2:
		return hint
	if stage.shell.installed and fitted() and not active:
		return "Songpost   ·   Music Shell" + town.distance_label(ward.to_global(stage.ANCHOR))
	return walk.offer()
