extends RefCounted
## The sleeve is the selector. Only a completed move sends a club action.
## Sound follows the house clock, including for a listener arriving mid-bar.
const Cabinet = preload("res://showcase/v4/gramophone.gd")
const Device = preload("res://showcase/input_device.gd")
var deck
var hover = -1
var held = -1
var progress = 0.
var automatic = false
var arm_age = 1.
var contact = Vector3.INF
var handle = Vector3.INF
var hint = ""
var voices = []
var played = 0
var beat = -1
var run = -1
var moving_time = 0.
var owner = -1
var preferred = -1
var previous = -1
var until_time = 0.
var message = ""


func cancel():
	held = -1
	progress = 0.
	arm_age = 1.
	automatic = false
	preferred = -1
	hover = -1


func reaching():
	return arm_age < .4 and contact.is_finite()


func focus(town):
	return (
		is_instance_valid(deck)
		and deck.is_visible_in_tree()
		and town.stand.dedicated
		and town.stand.jam.home
		and not town.stand.jam.message
		and not town.stand.jam.shelf
		and not town.stand.jam.editing
		and not town.bill.menu
		and not town.bill.tucked()
		and not town.street_scene.zoom
		and town.street_scene.house.travel < 0.
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		and Device.player_view(town.player.camera)
	)


func note(jam, words):
	message = words
	until_time = jam.age + 1.75


func release(jam):
	var side = held
	held = -1
	arm_age = .34
	if progress < .96:
		note(jam, "Returned to the rack" if side != 7 else "Still on the record")
	elif not jam.pressings.choose(jam, side):
		note(jam, "Wait for the turntable, then try again")
	else:
		note(jam, "Lifting the needle" if side == 7 else "Changing sides")
	automatic = false
	progress = 0.


func use(town, event):
	if not focus(town):
		return false
	if held >= 0 and event is InputEventMouseMotion:
		if not automatic:
			var motion = event.relative.x if held == 7 else -event.relative.y
			progress = clampf(progress + motion / 102., 0., 1.)
		return true
	if not event.is_pressed() or event.is_echo():
		return false
	if held >= 0 and (Device.is_escape(event) or Device.is_pad_back(event)):
		cancel()
		return true
	return select_control(town, event, current_target(town))


func select_control(town, event, aim):
	if aim < 0 and held < 0 and deck.aim(town.player.camera, 8.) >= 0:
		# Keep a distant sleeve press out of the apartment's practice shortcut.
		return (
			Device.is_use(event)
			or event.is_action_pressed("interact")
			or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
			or (
				event is InputEventKey
				and (event.keycode == KEY_E or event.physical_keycode == KEY_E)
			)
		)
	if aim >= 0 and preferred >= 0 and held < 0 and Device.is_use(event):
		if town.player.camera.global_position.distance_to(deck.target(preferred)) > Cabinet.REACH:
			note(town.stand.jam, "Step closer to the record player")
			return true
	return stroke(town.stand.jam, event, aim)


func stroke(jam, event, hit):
	var album = jam.pressings
	if hit < 0:
		var was_held = held >= 0
		cancel()
		return was_held
	if (
		event is InputEventJoypadButton
		and event.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
	):
		if held < 0:
			var current = preferred if preferred >= 0 else hit
			preferred = posmod(
				current + (1 if event.button_index == JOY_BUTTON_DPAD_RIGHT else -1), 8
			)
		return true
	var mouse = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	var key = event is InputEventKey and (event.keycode == KEY_E or event.physical_keycode == KEY_E)
	if not (mouse or key or Device.is_use(event) or event.is_action_pressed("interact")):
		return false
	if held >= 0:
		if not automatic:
			release(jam)
		return true
	var index = preferred if Device.is_use(event) and preferred >= 0 else hit
	if jam.kind == jam.VISIT and jam.direction == 2:
		note(jam, "Visiting   ·   Your host changes the record")
	elif not album.can_choose(jam):
		note(jam, "Waiting for the cabinet")
	elif index == 7 and album.active < 0:
		note(jam, "Choose a sleeve below the turntable")
	elif index == album.active:
		note(jam, "Already spinning   ·   Lift the tonearm to stop")
	elif index < 7 and (album.mask & (1 << index)) == 0:
		note(jam, "Cut a record together at " + jam.STATIONS[index] + "   ·   F9")
	else:
		until_time = 0.
		held = index
		progress = 0.
		arm_age = 0.
		moving_time = 0.
		automatic = not mouse
		contact = deck.target(index)
		handle = contact
	return true


func caption(jam):
	var album = jam.pressings
	if held >= 0:
		if automatic:
			return "Lifting the needle" if held == 7 else jam.STATIONS[held]
		var move = "Right to park" if held == 7 else "Up to the platter"
		return "Click to set down" if progress >= .96 else move + "   ·   Click to release"
	if until_time > jam.age:
		return message
	if jam.kind == jam.VISIT and jam.direction == 2:
		return "Visiting   ·   Your host changes the record   ·   P   Local sound"
	if jam.age - album.updated > 1.5:
		return "Waiting for the cabinet"
	return instructions(jam, album)


func instructions(jam, album):
	if hover == 7:
		if album.active < 0:
			return "The sleeves below keep your latest cut from each venue"
		return (
			jam.STATIONS[album.active]
			+ "   ·   "
			+ Device.pick("Click and move right", "A")
			+ "   Lift needle   ·   P   Sound"
		)
	var title = jam.STATIONS[hover]
	if (album.mask & (1 << hover)) == 0:
		return title + "   ·   Empty   ·   Offer two parts with F9 at this venue"
	if hover == album.active:
		return title + "   ·   Now playing   ·   P   Local sound"
	return (
		title
		+ "   ·   "
		+ Device.pick("Click, lift, click    /    E   Play", "D-pad   Choose    A   Play")
	)


func quiet():
	if beat >= 0:
		for speaker in voices:
			if is_instance_valid(speaker):
				speaker.stop()
	beat = -1
	run = -1


func sound(town, mute):
	var jam = town.stand.jam
	var album = jam.pressings
	if mute or album.active < 0:
		quiet()
		return
	if run != album.active:
		quiet()
		run = album.active
	var tick = floori(jam.clock / jam.STEP)
	if tick <= beat:
		return
	beat = tick
	var down = []
	for pitch in album.score.size():
		if album.score[pitch] & (1 << (tick % 8)):
			down.append(pitch)
	if down.is_empty():
		return
	if voices.is_empty():
		for sample in town.stand.instruments:
			var speaker = AudioStreamPlayer3D.new()
			speaker.bus = "Music"
			speaker.stream = sample.stream
			speaker.unit_size = 3.2
			speaker.max_distance = 9.
			speaker.max_polyphony = 2
			deck.add_child(speaker)
			speaker.position = Vector3.UP * 1.46
			voices.append(speaker)
	for pitch in down:
		var speaker = voices[pitch]
		speaker.volume_db = -17. - 10. * log(maxf(1., down.size() / 3.)) / log(10.)
		speaker.play()
		played += 1


# The pickup moves beyond its original hit area on the way to its rest.
# Keep a grip at the starting point until release, turning away or stepping back.
func current_target(town):
	if not focus(town):
		return -1
	var eye = town.player.camera
	if held < 0:
		return deck.aim(eye)
	var gaze = eye.get_camera_transform()
	var reach = handle - gaze.origin
	if reach.length() > Cabinet.REACH + .08 or reach.dot(-gaze.basis.z) <= 0.:
		return -1
	if reach.cross(gaze.basis.z).length() > (.28 if preferred < 0 else 1.85):
		return -1
	return held


func advance(town, delta):
	hint = ""
	var band = town.stand
	var jam = band.jam
	if not (
		band.dedicated
		and jam.net
		and jam.seat
		and not jam.message
		and jam.home
		and town.district() == "orison"
	):
		quiet()
		cancel()
		if is_instance_valid(deck):
			deck.hide()
		return
	var h = town.street_scene.house
	if not is_instance_valid(deck) or deck.get_parent() != h:
		if is_instance_valid(deck):
			deck.queue_free()
		voices.clear()
		deck = Cabinet.new()
		h.add_child(deck)
		deck.install(h)
	deck.show()
	var album = jam.pressings
	if album.owner != owner or previous != jam.seat:
		owner = album.owner
		previous = jam.seat
		until_time = 0.
		cancel()
		quiet()
	var muted = (
		not jam.listening
		or jam.editing
		or jam.voices == 7
		or (jam.shared and jam.muted.has(jam.partner))
	)
	sound(town, muted)
	var hit = current_target(town)
	if hit < 0:
		cancel()
	elif held < 0:
		if not Device.is_pad():
			preferred = -1
		hover = preferred if preferred >= 0 else hit
		arm_age += delta
	if held >= 0:
		moving_time += delta
		arm_age = minf(.27, arm_age + delta)
		if automatic:
			progress = smoothstep(.16, .66, moving_time)
		if moving_time > 12. or not album.can_choose(jam):
			cancel()
		elif automatic and progress >= 1.:
			release(jam)
	deck.animate(jam.clock, album.mask, album.active, hover, album.serial, muted)
	deck.drag(held, progress)
	if held >= 0:
		contact = deck.target(held)
		if held != 7 and progress > 0.:
			contact = deck._side.to_global(Vector3(.106, .012, 0))
	if hit >= 0:
		hint = caption(jam)
	elif focus(town) and deck.aim(town.player.camera, 8.) >= 0:
		hint = "Step closer to the record player"
