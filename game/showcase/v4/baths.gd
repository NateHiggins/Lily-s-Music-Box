extends Node3D
## The valve gallery above the factory. Use deck metres for the ramp and hall
## metres for the pool. Only the instrumentation wakes near the Overlook.
const Link = preload("res://showcase/v4/bath_link.gd")
const Pit = preload("res://showcase/v4/pit.gd")
const Device = preload("res://showcase/input_device.gd")
const PAID = "Baths.shifts"
const WATER = Vector3(-16.4, .8, -7.9)
const SPAN = Vector3(-10, 4.4, 0)
const FLURRY = [0, 2, 4, 5, 4, 2, 0, 2, 4, 5, 6, 7, 6, 4, 2, 4]
var hall = preload("res://showcase/v4/bath_hall.gd").new()
var panel = preload("res://showcase/v4/bath_panel.gd").new()
var crew = preload("res://showcase/v4/bath_bathers.gd").new()
var water = preload("res://showcase/v4/bath_water.gd").new()
var personal = Link.new()
var idle = Link.new()
var board = personal
var town
var rail
var clock = 0.
var age = 1.
var contact = Vector3.INF
var pressed = -1
var focus = -1
var cursor = -1
var near = false
var shift = 0
var serial = 0
var solved = 0
var sprays = [0., 0.]
var sounds = []
var party = 0.
var beat = -1
var tip_left = 0.
var status = ""


func install(world, railway):
	name = "MunicipalBaths"
	town = world
	rail = railway
	# Keep the swaying petticoats on the uncovered part of this factory
	# roof. Check in deck space because the skyline is built in city space.
	var skyline = town.orchestra.horizon
	if is_instance_valid(skyline):
		var line = skyline.get_node_or_null("Chorus")
		if line:
			var anchor = rail.deck.to_local(line.global_position)
			if anchor.x > -32.5 and anchor.x < -20.3 and anchor.z < -11.9 and anchor.z > -17.2:
				anchor.z = -17.2
				line.global_position = rail.deck.to_global(anchor)
	var ramp = preload("res://showcase/v4/bath_walk.gd").new()
	add_child(ramp)
	ramp.build(rail)
	add_child(hall)
	hall.position = SPAN
	hall.build(rail)
	for prop in [water, crew, panel]:
		hall.add_child(prop)
		prop.position = WATER
		prop.hide()
	panel.position = Vector3(WATER.x, 0., -5.975)
	rail.solid(hall, Vector3(WATER.x, .69, -5.99), Vector3(2.83, 1.38, .38))
	crew.conductor = world.orchestra
	crew.build()
	water.build()
	panel.build()


func moving():
	return near and age < .4


func open():
	return (
		near
		and not town.bill.menu
		and not town.bill.tucked()
		and not town.bill.shared_card()
		and not town.street_scene.zoom
		and not town.get_tree().paused
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		and town.district() == "overlook"
	)


func use(event):
	if not open() or not event.is_pressed() or event.is_echo():
		return false
	if Device.is_pad_back(event) and cursor >= 0:
		cursor = -1
		return true
	var button = panel.aim(town.player.camera)
	return button >= 0 and operate(event, button)


func operate(event, button):
	if event is InputEventJoypadButton:
		if event.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			if town.cinema.gameplay_binding(event):
				return false
			var line = [0, 2, 1]
			var begin = line.find(cursor if cursor >= 0 else button)
			cursor = line[posmod(
				begin + (1 if event.button_index == JOY_BUTTON_DPAD_RIGHT else -1), 3
			)]
			return true
		if cursor >= 0:
			button = cursor
	else:
		cursor = -1
	if (
		Device.is_use(event)
		or event.is_action_pressed("interact")
		or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
		or (event is InputEventKey and (event.physical_keycode == KEY_E or event.keycode == KEY_E))
	):
		press_valve(button)
		return true
	return false


func say(text):
	status = text
	tip_left = 2.2


func press_valve(button):
	var cancel = button == 2 and panel.shown_role
	if board == idle or (moving() and not cancel):
		return
	if not cancel and (board.solved == 3 or hall.to_local(town.player.global_position).y > .41):
		return
	if button < 2 and board.role and board.role != button + 2:
		say("Ring STOP to work alone" if board.role == 1 else "Your neighbour has that wheel")
		return
	if town.stand.dedicated:
		if not board.choose(3 if cancel else button, panel.shown_ticket):
			return
	elif button == 2:
		say("Try one turn of the " + panel.NAMES[board.tip()] + " wheel")
	else:
		board.spin(button)
		if board.solved == 3:
			finish()
	if button != 2 or town.stand.dedicated:
		tip_left = 0.
	pressed = button
	age = 0.
	panel.engage(pressed)
	contact = panel.keys[pressed].global_position


func start_shift():
	personal.reset()
	personal.total = int(town.errands.finished.get(PAID, 0))
	personal.order = personal.total % Link.ORDERS.size()


func finish():
	personal.finale = clock + 4.
	var bag = town.errands
	if not bag.memory.writable:
		return
	var previous = bag.finished.duplicate()
	var pay = personal.total < Link.ORDERS.size()
	bag.finished[PAID] = (personal.total + 1) % 1000002
	bag.pennies += int(pay)
	bag.memory.checkpoint(bag)
	if bag.memory.previous != bag.memory.snapshot(bag):
		bag.finished = previous
		bag.pennies -= int(pay)
		return
	personal.paid = pay


func prompt():
	if not near:
		return "Municipal Baths   •   Turn the brass wheels at the front of the pool"
	var club = town.stand.dedicated
	if club and (board == idle or not board.active):
		return (
			"Put the receiver away with B to take a pool shift"
			if town.stand.jam.tuned
			else "Step closer to the valve board"
		)
	if party > 0.:
		return "All three marks   •   Water ballet" + ("   •   +1¢" if board.paid else "")
	if tip_left > 0.:
		return status
	if club and not board.nonce:
		return "Waiting for the pool keeper"
	return dial_prompt(club)


func dial_prompt(club):
	if board.role == 1:
		return "Waiting for another keeper   •   %ds   •   STOP to withdraw" % board.seconds
	var task = "Dial %d   →   %d    •    %d/3" % [board.level, board.target(), board.solved]
	var use_key = Device.pick("E / click", "D-pad ← →   A")
	if board.role >= 2:
		return "%s   •   You have %s   •   %s" % [task, panel.NAMES[board.role - 2], use_key]
	if focus == 2:
		if club:
			return use_key + "   •   Ring PAIR for a fresh shift with another keeper   •   20s"
		return use_key + "   •   Ask for a hint"
	var wage = ""
	if club:
		if board.cooldown:
			wage = "   •   Next fee in %ds" % board.cooldown
		elif town.stand.jam.coins < 240:
			wage = "   •   1¢"
	elif board.total < Link.ORDERS.size() and town.errands.memory.writable:
		wage = "   •   1¢"
	return task + "   •   Cold −2   Hot +3   •   " + use_key + wage


func start_audio():
	for i in 8:
		var voice = Pit.make(hall, 0 if i % 2 == 0 else 2, i)
		voice.position = WATER + Vector3((i % 2) * 2 - 1, .37, 0.)
		voice.max_distance = 10.
		voice.bus = "Music"
		voice.volume_db = -13.
		sounds.append(voice)
	for i in 2:
		var jet = AudioStreamPlayer3D.new()
		hall.add_child(jet)
		jet.position = WATER + Vector3(-1.65 if i == 0 else 1.65, 0, .86)
		jet.volume_db = -11.
		jet.max_distance = 8.
		jet.stream = water_sound(i)
		sounds.append(jet)


func water_sound(side):
	var audio = AudioStreamWAV.new()
	audio.mix_rate = 22050
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	var samples = PackedByteArray()
	samples.resize(2 * 14553)
	var rng = RandomNumberGenerator.new()
	rng.seed = 1929 + side
	var wash = 0.
	for i in 14553:
		var t = i / 22050.
		wash = lerpf(wash, rng.randf_range(-1., 1.), .46 if side else .18)
		var drop = fmod(t, .089 if side else .121)
		var phase = TAU * drop * (251. + side * 117. + drop * 1960.)
		var y = (
			(.45 * wash + .4 * sin(phase) * exp(-drop * 60.)) * minf(1., t * 55.) * exp(-5.6 * t)
		)
		samples.encode_s16(i * 2, int(29000. * y * clampf((.66 - t) * 32., 0., 1.)))
	audio.data = samples
	return audio


func animate(delta, now):
	if board.serial != serial and board.last:
		var side = board.last - 1
		sprays[side] = 1.
		sounds[8 + side].play()
		if board.role >= 2 and board.role != side + 2:
			panel.engage(side)
	if board.solved > solved and board.solved < 3:
		sounds[board.solved * 2].play()
	serial = board.serial
	solved = board.solved
	party = clampf((board.finale - now) / 4., 0., 1.) if board.solved == 3 else 0.
	if party > 0.:
		var next = mini(15, floori((1. - party) * 16.))
		if next != beat:
			sounds[FLURRY[next]].play()
			beat = next
	else:
		beat = -1
	for i in 2:
		sprays[i] = maxf(0., sprays[i] - delta / .68)
	water.advance(delta, board.level, sprays[0], sprays[1], party)
	crew.advance(delta, shift, sprays[0], sprays[1], party)
	panel.display_board(delta, board, town.stand.dedicated, focus, pressed, age)
	if moving():
		contact = panel.keys[pressed].global_position


func advance(delta):
	var pos = hall.to_local(town.player.global_position)
	var here = rail.at_far and not rail.riding and town.district() == "overlook"
	var around = here and pos.x < 4.5
	if not around:
		if crew.visible:
			crew.hide()
			water.hide()
			panel.hide()
			near = false
		return
	if not crew.visible:
		crew.show()
		water.show()
		panel.show()
		if not sounds:
			start_audio()
		start_shift()
	var stand = town.stand
	var jam = stand.jam
	var next = personal
	if stand.dedicated:
		next = jam.baths if jam.seat else idle
	clock += delta
	var minute = jam.minute if stand.dedicated and jam.seat else town.preview_clock.position_minutes
	shift = posmod(floori((minute - 360.) / 480.), 3)
	var close = (
		absf(pos.x + 16.4) < 2.2
		and pos.z > -5.59
		and pos.z < -3.34
		and pos.y > -.41
		and pos.y < .81
	)
	if next != board or close != near:
		board = next
		near = close
		tip_left = 0.
		cursor = -1
		age = 1.
		if board == personal and personal.solved < 3:
			start_shift()
		serial = board.serial
		solved = board.solved
	if board == personal and personal.solved == 3 and personal.finale <= clock:
		start_shift()
	age += delta
	tip_left = maxf(0., tip_left - delta)
	focus = panel.aim(town.player.camera) if open() else -1
	if focus < 0:
		cursor = -1
	elif cursor >= 0:
		focus = cursor
	animate(delta, jam.clock if stand.dedicated else clock)
	if pos.x < -10.4 and not town.bill.menu:
		rail.hint = prompt()
		town.street_scene.hint.text = rail.hint
