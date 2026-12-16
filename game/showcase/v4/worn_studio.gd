extends RefCounted
## The radio shop is a rehearsal booth locally. A club can give one
## postcard the first four seconds of WORN's next record.
const Link = preload("res://showcase/v4/worn_link.gd")
const Pit = preload("res://showcase/v4/pit.gd")
const Device = preload("res://showcase/input_device.gd")
const HOUSE = 2765103
var console = preload("res://showcase/v4/worn_console.gd").new()
var town
var jam
var feeling = -1
var selection = -1
var last = -1
var age = 1.
var armed = 0.
var card = 0
var pending_slot = -1
var hint = ""
var voices = {}
var preview = 0
var elapsed = 0.
var rehearsal = false
var sounded = -1
var attacks = 0
var on_air = false
var click
var close = false


func install(shops, demo):
	town = demo
	console.install(shops, demo)
	click = town.street_scene.house.chime(console, 493.88)
	click.position = console.targets[1]
	console.display("WORN", "SONGPOST", -1, -1, false)


func moving():
	return last >= 0 and age < .41


func touch():
	return console.to_global(console.keys[last].position + Vector3.BACK * .03)


func aimed():
	var eye = town.player.camera
	var p = console.to_local(eye.global_position)
	var ray = console.global_basis.inverse() * -eye.global_basis.z
	var centre = console.targets[1]
	if p.z <= centre.z or ray.z > -.31:
		return -1
	var hit = p + ray * ((centre.z - p.z) / ray.z)
	if p.distance_to(hit) > 2.45:
		return -1
	for i in 3:
		var off = hit - console.targets[i]
		if absf(off.x) <= .177 and absf(off.y) <= .15:
			return i
	if absf(hit.x) < .67 and hit.y > .64 and hit.y < 2.39:
		return 3
	return -1


func disarm():
	armed = 0.
	card = 0
	pending_slot = -1


func silence():
	for voice in voices.values():
		voice.stop()
	preview = 0
	rehearsal = false
	sounded = -1
	on_air = false


func leave():
	if jam:
		jam.studio.engaged = false
	jam = null
	silence()
	disarm()
	feeling = -1
	age = 1.
	close = false
	selection = -1
	console.focus_key(-1)
	hint = ""
	console.display("WORN", "SONGPOST", -1, -1, false)


func sound(index):
	if not voices.has(index):
		var player = Pit.make(console, index >> 3, index % 8)
		player.position = Vector3(0., 1.6, .3)
		player.bus = "Music"
		player.max_distance = 7.
		player.unit_size = 1.6
		player.volume_db = [-13., -16., -13., -19.][index >> 3]
		player.max_polyphony = 2
		voices[index] = player
	voices[index].play()
	attacks += 1


func monitor(delta):
	var live = (
		jam
		and jam.studio.active
		and jam.studio.ready
		and jam.source == Link.JINGLE
		and not jam.tuned
		and not jam.message
	)
	if live != on_air:
		silence()
		on_air = live
	var tune = preview
	var step = -1
	if live:
		tune = jam.serial
		step = floori((jam.clock - jam.slot * jam.SLOT) / jam.STEP)
	elif preview:
		elapsed += delta
		step = floori(elapsed * 4.)
	if not tune or step < 0:
		return -1
	if step >= 16:
		preview = 0
		rehearsal = false
		return -1
	if step > sounded:
		var score = Link.score(tune, step >= 8)
		for i in score.size():
			if score[i] & (1 << (step % 8)):
				sound(i)
		sounded = step
	return step % 8


func tune_here():
	if jam:
		return jam.studio.tune
	var desk = town.street_scene.songpost
	return desk.private_sample if desk and desk.private_sample else HOUSE


func navigate(event):
	if not close or not event is InputEventJoypadButton or town.bill.menu or town.bill.tucked():
		return false
	var hit = aimed()
	if hit < 0 or town.cinema.gameplay_binding(event):
		return false
	var button = event.button_index
	if Device.is_pad_back(event):
		selection = -1
		disarm()
		return true
	if button in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		var direction = 1 if button == JOY_BUTTON_DPAD_RIGHT else -1
		var origin = selection if selection >= 0 else hit
		if origin < 3:
			selection = posmod(origin + direction, 3)
		else:
			selection = 0 if direction == 1 else 2
		disarm()
		return true
	return false


func selected_key():
	var hit = aimed()
	if not Device.is_pad() or hit < 0:
		selection = -1
	return hit if selection < 0 else selection


func use():
	var key = selected_key()
	if key < 0:
		return false
	if (
		key >= 3
		or moving()
		or not close
		or town.bill.menu
		or town.bill.tucked()
		or town.stand.dedicated != (jam != null)
	):
		return true
	age = 0.
	last = key
	if jam and (not jam.studio.ready or jam.tuned or jam.message):
		return true
	if key == 2:
		disarm()
		if jam:
			jam.studio.instruct(Link.CANCEL, jam.slot)
		if not on_air:
			silence()
	elif not on_air:
		if key == 1 and jam:
			cue()
		else:
			silence()
			disarm()
			rehearsal = key == 1
			preview = tune_here() if tune_here() else HOUSE
			elapsed = 0.
	return true


func cue():
	if not tune_here() or jam.studio.state != Link.State.OPEN:
		return
	if armed > 0. and card == tune_here() and pending_slot == jam.slot:
		jam.studio.instruct(Link.CUE, jam.slot)
		disarm()
	else:
		card = tune_here()
		pending_slot = jam.slot
		armed = 4.


func club_status():
	if jam.message or not jam.seat:
		return ["OFFLINE", "WORN"]
	if jam.tuned:
		return ["RECEIVER", "B TO RETURN"]
	if not jam.studio.ready:
		return ["WORN", "TUNING"]
	if on_air:
		return ["ON AIR", "YOUR CARD" if jam.studio.state == Link.State.LIVE else "WORN"]
	if jam.studio.state == Link.State.QUEUED:
		var left = ceili((jam.slot + 1) * jam.SLOT - jam.clock)
		return ["STAND BY", "IN %02d SEC" % maxi(0, left)]
	return []


func status():
	if jam:
		var line = club_status()
		if line:
			return line
		if armed > 0.:
			return ["CONFIRM", "CUE AGAIN"]
	if preview:
		return ["REHEARSAL" if rehearsal else "LISTEN", "SONGPOST"]
	if not jam:
		return ["WORN", "LOCAL ONLY"]
	var detail = {
		Link.State.BUSY: "SPOT TAKEN", Link.State.REST: "INTERVAL", Link.State.OPEN: "CARD READY"
	}
	return ["WORN", detail.get(jam.studio.state, "HOUSE TUNE")]


func club_prompt(key):
	if jam.message or not jam.seat:
		return "WORN   ·   Club offline"
	if jam.tuned:
		return "B   Put the receiver away to use the studio"
	if not jam.studio.ready:
		return "WORN   ·   Tuning the studio"
	if on_air:
		return "On air   ·   %d listening" % jam.audience
	if jam.studio.state == Link.State.QUEUED:
		return (
			key + "   Withdraw your spot on WORN"
			if feeling == 2
			else "Stay by the console   ·   Cancel to withdraw"
		)
	return ""


func cue_prompt(key):
	if not jam:
		return key + "   Rehearse locally   ·   Join a club to go on air"
	if not tune_here():
		return "File your tune at the Loading Yard first"
	if jam.studio.state == Link.State.BUSY:
		return "Next spot taken   ·   Try after the station break"
	if jam.studio.state == Link.State.REST:
		return "One record between turns   ·   Listen to the next act"
	if armed > 0.:
		return key + "   Confirm   ·   Play your card for WORN listeners"
	return key + "   Cue your card for the next WORN station break"


func prompt():
	var key = Device.pick("E / click", "A")
	var line = club_prompt(key) if jam else ""
	if line:
		return line
	if feeling == 0:
		var user_card = jam.studio.tune if jam else town.street_scene.songpost.private_sample
		return key + ("   Preview your card" if user_card else "   Hear the house tune")
	if feeling == 2:
		return key + "   Stop the preview"
	if feeling == 1:
		return cue_prompt(key)
	return Device.pick(
		"Radio Service   ·   Aim at the brass keys", "D-pad left or right   ·   Choose a key"
	)


func walk(delta, inside):
	var active = town.stand.jam if town.stand.dedicated else null
	if (
		not inside
		or town.bill.menu
		or town.bill.tucked()
		or console.to_local(town.player.global_position).length() > 2.62
	):
		if close:
			leave()
		return false
	if active != jam:
		leave()
		jam = active
	var key = selected_key()
	if not close and key < 0:
		return false
	close = true
	if jam:
		var waiting = jam.studio.state in [Link.State.QUEUED, Link.State.LIVE]
		jam.studio.engaged = key >= 0 or waiting or preview != 0
	if (
		key != feeling
		or (
			jam
			and (
				card != tune_here()
				or pending_slot != jam.slot
				or jam.studio.state != Link.State.OPEN
			)
		)
	):
		disarm()
	feeling = key
	console.focus_key(key if key < 3 else -1)
	armed = maxf(0., armed - delta)
	if age < .2 and age + delta >= .2:
		click.pitch_scale = [.8, 1., .67][last]
		click.play()
	age += delta
	var beat = monitor(delta)
	var labels = status()
	console.display(
		labels[0],
		labels[1],
		beat,
		last if age >= .13 and age < .34 else -1,
		on_air or rehearsal or armed > 0. or (jam and jam.studio.state == Link.State.QUEUED)
	)
	if key < 0 and not moving():
		return false
	hint = prompt()
	return true
