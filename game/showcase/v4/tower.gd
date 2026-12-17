extends Node3D
## The Overlook relay desk. The operator calls four notes, the visitor
## echoes them and explicitly throws AIR. No menu, transport or save swap.
const Pit = preload("res://showcase/v4/pit.gd")
const Station = preload("res://showcase/v4/worn_link.gd")
const Device = preload("res://showcase/input_device.gd")
const CALLS = [[0, 1, 2, 0], [3, 2, 1, 0], [1, 0, 2, 3], [2, 3, 1, 2], [0, 2, 3, 1], [3, 0, 1, 2]]
const ROSTER = ["Ribbon Mic", "Valve", "Headset Radio"]
var panel = preload("res://showcase/v4/tower_panel.gd").new()
var announcer = preload("res://showcase/v4/tower_operator.gd").new()
var town
var rail
var link
var receipt = 0
var shift = -1
var notes = []
var done = 0
var local_no = 0
var air = 0.
var tune = 0
var showing = 0
var booked = []
var clock = 0.
var cursor = -1
var voices = {}
var playback = 0
var began = 0.
var sounded = -1
var attacks = 0
var on_desk = false
var focus = -1
var pad_key = -1
var age = 1.
var contact = Vector3.INF
var down = -1
var status = ""
var life = 0.
var mood = 0
var on_air = false


func install(world, railway):
	town = world
	rail = railway
	name = "BroadcastTower"
	var hall = preload("res://showcase/v4/tower_hall.gd").new()
	add_child(hall)
	hall.build(rail)
	add_child(panel)
	panel.build()
	add_child(announcer)
	announcer.position = Vector3(-3.15, 0., -10.6)
	announcer.rotation.y = .35
	announcer.conductor = town.orchestra
	announcer.build()
	rail.solid(self, announcer.position + Vector3.UP * .71, Vector3(.58, 1.42, .59))
	panel.hide()
	announcer.hide()


func moving():
	return on_desk and age < .40


func allowed():
	return (
		not town.bill.menu
		and not town.bill.tucked()
		and not town.bill.shared_card()
		and not town.street_scene.zoom
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		and not town.get_tree().paused
		and town.district() == "overlook"
	)


func sound(id):
	if not voices.has(id):
		var speaker = Pit.make(self, id >> 3, id % 8)
		speaker.position = Vector3(0, 1.63, -10.)
		speaker.bus = "Music"
		speaker.unit_size = 2.8
		speaker.max_distance = 9.
		speaker.volume_db = [-13., -16., -13., -21.][id >> 3]
		speaker.max_polyphony = 2
		voices[id] = speaker
	voices[id].play()
	attacks += 1


func stop():
	for speaker in voices.values():
		speaker.stop()
	playback = 0
	cursor = -1
	on_air = false
	sounded = -1


func packed_call():
	var value = 0
	for i in notes.size():
		value |= (notes[i] * 2 + 1) << (6 * i)
	return value


# Both desks deal the next card as soon as AIR is booked. Keep the four
# windows on the transmitted notes until the reply has finished.
func _display_call():
	if not tune or clock >= air + 4.:
		return notes
	if tune != showing:
		showing = tune
		booked = []
		for i in 4:
			booked.append((tune >> (6 * i + 1)) & 3)
	return booked


func play(card, start, live):
	stop()
	playback = card
	began = start
	on_air = live


func monitor():
	if tune and clock >= air and clock < air + 4.:
		if not on_air or began != air or playback != tune:
			play(tune, air, true)
	elif on_air:
		stop()
	if not playback:
		return
	var step = floori((clock - began) * 4.)
	if step >= (16 if on_air else 8):
		stop()
		return
	if step <= sounded:
		return
	sounded = step
	cursor = (step >> 1) % 4
	if on_air:
		var bar = Station.score(playback, step >= 8)
		for i in bar.size():
			if bar[i] & (1 << (step % 8)):
				sound(i)
	elif step % 2 == 0:
		sound(((playback >> (step * 3)) & 7) - 1)


func say(text, expression, seconds = 1.6):
	status = text
	life = seconds
	mood = expression


func refresh():
	var next = link.notes
	done = link.progress
	air = link.air
	tune = link.tune
	if next != notes:
		var greeting = notes.is_empty()
		notes = next.duplicate()
		if greeting and not notes.is_empty() and not tune:
			play(packed_call(), clock, false)
	if receipt == link.receipt:
		return
	receipt = link.receipt
	match link.reply:
		2:
			say("Start again", 3)
		3:
			say("Booked   +1¢", 2, 3.)
		4:
			say("Encore booked", 2, 3.)
		5:
			say("Line busy   •   Try AIR again", 0)
		6:
			say("Check the new letters", 0)


func payslip():
	return "WORN." + str(shift)


func local_press(key):
	if key == 4:
		tune = packed_call()
		air = clock + .45
		done = 0
		var bag = town.errands
		var slip = payslip()
		if not bag.finished.has(slip) and bag.memory.writable:
			bag.finished[slip] = 1
			if bag.settle(1):
				say("Station fee   +1¢", 2, 3.)
			else:
				bag.finished.erase(slip)
				say("Couldn’t save. Try again.", 2)
		else:
			say("Encore", 2)
		local_no = (local_no + 1) % CALLS.size()
		notes = CALLS[local_no]
	elif notes[done] == key:
		done += 1
	else:
		done = 0
		say("Start again", 3)


func hit(key):
	if notes.is_empty():
		return
	if on_air or (tune and clock < air):
		say("Stand by", 0, .65)
		return
	if key == 5:
		play(packed_call(), clock, false)
	elif (key == 4) != (done == 4):
		say("Press AIR" if done == 4 else "Play all 4 letters first", 0)
		return
	else:
		if link and not link.strike(key):
			return
		stop()
		life = 0.
		if key < 4:
			sound(16 + key * 2)
		if not link:
			local_press(key)
	age = 0.
	down = key
	contact = panel.keys[key].global_position


func use(event):
	if not on_desk or not event.is_pressed() or event.is_echo() or not allowed():
		return false
	var aimed = panel.aim(town.player.camera)
	return aimed >= 0 and operate(event, aimed)


func operate(event, aimed):
	var pad = event as InputEventJoypadButton
	if pad:
		if Device.is_pad_back(event) and pad_key >= 0:
			pad_key = -1
			return true
		if pad.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			if town.cinema.gameplay_binding(pad):
				return false
			var start = aimed if pad_key < 0 else pad_key
			pad_key = posmod(start + (1 if pad.button_index == JOY_BUTTON_DPAD_RIGHT else -1), 6)
			return true
	else:
		pad_key = -1
	if (
		Device.is_use(event)
		or event.is_action_pressed("interact")
		or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
		or (event is InputEventKey and (event.physical_keycode == KEY_E or event.keycode == KEY_E))
	):
		hit(aimed if pad_key < 0 else pad_key)
		return true
	return false


func leave():
	stop()
	air = 0.
	tune = 0
	on_desk = false
	age = 1.
	focus = -1
	pad_key = -1
	notes = []
	done = 0
	life = 0.
	link = null


func headline():
	if on_air:
		return "•   O N   A I R   •"
	if life > 0.:
		return status.to_upper()
	if tune and clock < air:
		return "STAND BY   %ds" % ceili(air - clock)
	if notes.is_empty():
		return "WORN   •   215"
	return "PRESS AIR" if done == 4 else "COPY THE LETTERS"


func prompt():
	if not on_desk:
		return "WORN   •   " + ROSTER[shift] + "   •   Step up to the keys"
	if town.stand.dedicated and not link:
		return "WORN   •   F4   Rejoin or play solo"
	if link and town.stand.jam.tuned:
		return "WORN   •   B   Put the radio away"
	if notes.is_empty():
		return "WORN   •   Waiting for a free line"
	return desk_prompt()


func desk_prompt():
	if on_air or (tune and clock < air):
		var line = "Playing for the club" if link else "Playing here"
		if not on_air:
			line = "You’re on next"
		var fee = "   •   " + status if life > 0. and mood == 2 else ""
		return "WORN   •   " + line + fee
	var bag = town.errands
	var wage = "Earn 1¢"
	if link:
		if town.stand.jam.coins >= 240:
			wage = "Encore   •   Purse full"
		elif link.cooldown > 0:
			wage = "Encore   •   Next fee in %ds" % link.cooldown
	elif bag.finished.has(payslip()) or not bag.memory.writable:
		wage = "Encore"
	if done == 4:
		var action = "Play for the club" if link else "Play both parts"
		return Device.pick("E / click", "A") + "   AIR   •   " + action + "   •   " + wage
	var sequence = PackedStringArray()
	for i in notes.size():
		var letter = panel.LETTERS[notes[i]]
		sequence.append("[" + letter + "]" if i == done else letter)
	return (
		Device.pick("E / click", "D-pad ← →   A")
		+ "   Copy " + " → ".join(sequence) + "   •   "
		+ wage
	)


func advance(delta):
	var pos = to_local(town.player.global_position)
	var active = rail.at_far and not rail.riding and town.district() == "overlook"
	# The operator keeps working in the window as the train pulls out.
	if not active and not (rail.riding and pos.length_squared() < 34. * 34.):
		if panel.visible:
			panel.hide()
			announcer.hide()
			leave()
		return
	panel.show()
	announcer.show()
	var band = town.stand
	var club = band.dedicated and band.jam.seat != 0
	var minute = band.jam.minute if club else town.preview_clock.position_minutes
	var duty = posmod(floori((minute - 360.) / 480.), 3)
	var station = band.jam.relay if club else null
	clock = band.jam.clock if club else clock + delta
	var near = (
		active and absf(pos.x) <= 2.49 and pos.z < -7.22 and pos.z > -10.16 and absf(pos.y) < .42
	)
	if (
		on_desk
		and (
			not near
			or station != link
			or (not club and shift != duty)
			or (not band.dedicated and notes.is_empty())
		)
	):
		leave()
	shift = duty
	if near and not on_desk:
		on_desk = true
		link = station
		if link:
			receipt = link.receipt
		elif not band.dedicated:
			local_no = shift * 2
			notes = CALLS[local_no]
			play(packed_call(), clock, false)
	if link:
		refresh()
	age += delta
	life = maxf(0., life - delta)
	if moving():
		contact = panel.keys[down].global_position
	monitor()
	focus = panel.aim(town.player.camera) if on_desk and allowed() else -1
	if focus < 0:
		pad_key = -1
	elif pad_key >= 0:
		focus = pad_key
	announcer.perform(delta, shift, clock * 2., 1 if playback else mood if life > 0. else 0)
	var card = _display_call()
	var progress = 0 if is_same(card, booked) else done
	panel.display(card, progress, focus, down, age, cursor, headline(), clock)
	if active and absf(pos.x) < 4.7 and pos.z < -5.85 and not town.bill.menu:
		rail.hint = prompt()
		town.street_scene.hint.text = rail.hint
