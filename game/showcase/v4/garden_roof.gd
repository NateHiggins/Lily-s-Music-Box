extends Node3D
## The flower boxes, wrapping table and florist are all on the Overlook.
## Personal arrangements travel with the carpetbag. The club owns its own
## work tickets, purses and vases, including any exchange still in progress.
const Device = preload("res://showcase/input_device.gd")
const Link = preload("res://showcase/v4/garden_link.gd")
const Art = preload("res://showcase/v4/garden_blooms.gd")
const Bench = preload("res://showcase/v4/garden_bench.gd")
const Pit = preload("res://showcase/v4/pit.gd")
const VASE = "Gardens.vase"
const JOB = "Gardens.orders"
var town
var rail
var plants = Art.new()
var bench = Bench.new()
var voices = []
var age = 1.
var contact = Vector3.INF
var pressed = -1
var focus = -1
var cursor = -1
var draft = 0
var order = 0
var link
var shift = -1
var last_reply = 0
var shown_ticket = 0
var shown_offer = false
var status = ""
var life = 0.
var joy = 0.
var inside = false
var waiting = false


func install(world, railway):
	town = world
	rail = railway
	var hall = preload("res://showcase/v4/garden_hall.gd").new()
	add_child(hall)
	hall.build(rail)
	rail.solid(self, Art.KEEPER + Vector3.UP * .81, Vector3(.84, 1.62, .78))
	add_child(bench)
	bench.build()
	add_child(plants)
	plants.conductor = world.orchestra
	plants.build()
	plants.hide()
	bench.hide()


func moving():
	return inside and age < .4


func bell(at, pitch):
	if not voices:
		for note in [0, 2, 4, 6]:
			var speaker = Pit.make(self, 0, note)
			speaker.bus = "Music"
			speaker.volume_db = -16.
			speaker.max_distance = 7.
			voices.append(speaker)
	voices[pitch].position = at
	voices[pitch].play()


func allowed():
	return (
		inside
		and not town.bill.menu
		and not town.bill.tucked()
		and not town.bill.shared_card()
		and not town.street_scene.zoom
		and not town.get_tree().paused
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		and town.district() == "overlook"
	)


func use(event):
	if not allowed() or not event.is_pressed() or event.is_echo():
		return false
	var target = bench.aim(town.player.camera)
	return target >= 0 and operate(event, target)


func operate(event, target):
	if event is InputEventJoypadButton and target >= 3:
		if Device.is_pad_back(event) and cursor >= 0:
			cursor = -1
			return true
		if event.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			if town.cinema.gameplay_binding(event):
				return false
			var begin = cursor if cursor >= 3 else target
			cursor = (
				3 + posmod(begin + (1 if event.button_index == JOY_BUTTON_DPAD_RIGHT else -1), 3)
			)
			return true
		if cursor >= 3:
			target = cursor
	else:
		cursor = -1
	if (
		Device.is_use(event)
		or event.is_action_pressed("interact")
		or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
		or (event is InputEventKey and (event.physical_keycode == KEY_E or event.keycode == KEY_E))
	):
		choose(target)
		return true
	return false


func say(line, seconds = 1.9):
	status = line
	life = seconds


func choose(key):
	if waiting or (key < 3 and not plants.ripe(key)):
		return
	if key < 3 and Link.full(draft):
		say("Take all 3 to the basket")
		return
	if key == 3 and not draft:
		say("Pick a flower first")
		return
	if (key == 4 or key == 5 and link) and not Link.full(draft):
		say("Pick 3 flowers from the boxes")
		return
	# The network may have advanced since the player saw the table.
	var action = 6 if key == 5 and shown_offer else key
	if link and not link.choose(action, shown_ticket):
		return
	age = 0.
	pressed = key
	if key < 3:
		plants.pluck(key)
	life = 0.
	contact = bench.keys[key].global_position
	if not link:
		personal(key)
	elif key < 3:
		bell(bench.keys[key].position, key)


func personal(key):
	if key < 3:
		draft = 3 * draft + key + 1
		bell(bench.keys[key].position, key)
	elif key == 3:
		draft = floori((draft - 1) / 3.)
	elif key == 5:
		say("Order   •   " + describe(order), 3.)
	else:
		var bag = town.errands
		if not bag.memory.writable:
			say("Can’t save   •   Your flowers are still here")
			return
		var count = completed()
		var match_order = draft == order
		var earn = match_order and count < Link.WISHES.size()
		var old = bag.finished.duplicate()
		bag.finished[VASE] = draft
		if match_order:
			bag.finished[JOB] = mini(999999, count + 1)
		if earn:
			bag.pennies += 1
		bag.memory.checkpoint(bag)
		if bag.memory.previous != bag.memory.snapshot(bag):
			bag.finished = old
			if earn:
				bag.pennies -= 1
			say("Could not save   •   Try WRAP again")
			return
		draft = 0
		wrapped(earn)


func completed():
	return int(town.errands.finished.get(JOB, 0))


func wrapped(paid):
	joy = 1.
	bell(Bench.COUNTER, 3)
	say("Flowers on your desk in 4B" + ("   •   +1¢" if paid else ""), 3.)


func club_reply():
	if last_reply == link.receipt:
		return
	last_reply = link.receipt
	match link.reply:
		3, 4:
			wrapped(link.reply == 4)
		5:
			say("Swap open   •   Stay by the table")
		6:
			say("Swap closed")
		7:
			joy = 1.
			bell(Bench.COUNTER, 3)
			say("Middle flower swapped   •   Check before you wrap", 3.)
		8:
			say("Move closer to the flowers or table")
		9:
			say("New order   •   Check your flowers")


func describe(code):
	var words = PackedStringArray()
	for i in Link.stems(code):
		words.append(Bench.TYPES[i])
	return " → ".join(words)


func order_line():
	var fee = ""
	if link:
		if link.cooldown:
			fee = "   •   Next pay in %ds" % link.cooldown
		elif town.stand.jam.coins < 240:
			fee = "   •   Earn 1¢"
	elif completed() < Link.WISHES.size() and town.errands.memory.writable:
		fee = "   •   Earn 1¢"
	return "Order   •   " + describe(order) + fee


func hint():
	if waiting:
		if not link:
			return "F4   Rejoin the club or play solo"
		if town.stand.jam.tuned:
			return "B   Put the radio away to pick flowers"
		return "Wait for the florist   •   Finish any open trade"
	return bench_hint()


func bench_hint():
	if life > 0.:
		return status
	if link and link.seconds:
		return "Swap open   •   %ds   •   STOP to cancel" % link.seconds
	var use_key = Device.pick("E / click", "A")
	if focus >= 3:
		var label = bench.labels[focus].text
		var act = Device.pick("E / click", "D-pad ← →   A") + "   •   " + label + "   •   "
		if focus == 5 and link:
			return act + "Swap middle flowers   •   15s"
		if focus == 4 and Link.full(draft):
			return act + "Send to 4B" + ("   •   Order matched" if draft == order else "")
		return act + ("Put back the last flower" if focus == 3 else order_line())
	return pick_hint(use_key)


func pick_hint(use_key):
	if Link.full(draft):
		if draft != order:
			return describe(draft) + "   •   Basket   →   UNDO or WRAP"
		return describe(draft) + "   •   Basket   →   WRAP"
	if focus >= 0:
		var next = Link.stems(draft).size() + 1
		return "%s   Pick %d/3   %s   •   %s" % [use_key, next, Bench.TYPES[focus], order_line()]
	var count = Link.stems(draft).size()
	return order_line() + "   •   Pick %d more" % (3 - count)


func advance(delta):
	var pos = to_local(town.player.global_position)
	var approaching = rail.riding and pos.distance_squared_to(Vector3(16., 0., -6.)) < 34. * 34.
	var visible_here = approaching or rail.at_far and absf(pos.y) < 3.
	if not visible_here:
		if plants.visible:
			plants.hide()
			bench.hide()
			reset()
		return
	plants.show()
	bench.show()
	var stand = town.stand
	var current = stand.jam.florist if stand.dedicated and stand.jam.seat else null
	var near = (
		not rail.riding and pos.x > 10.45 and pos.x < 22.35 and pos.z < -1.54 and pos.z > -11.95
	)
	if near != inside or current != link:
		reset()
		inside = near
		link = current
		if link:
			last_reply = link.receipt
	var minute = stand.jam.minute if current else town.preview_clock.position_minutes
	shift = posmod(floori((minute - 360.) / 480.), 3)
	waiting = stand.dedicated and (not link or not link.active or not link.order)
	if stand.dedicated:
		draft = link.held if link else 0
		order = link.order if link else 0
		if link and inside:
			club_reply()
	else:
		order = Link.WISHES[completed() % Link.WISHES.size()]
	age += delta
	life = maxf(0., life - delta)
	joy = maxf(0., joy - delta * .6)
	focus = bench.aim(town.player.camera) if allowed() else -1
	if focus < 3:
		cursor = -1
	elif cursor >= 3:
		focus = cursor
	plants.advance(delta, shift, mini(focus, 3), joy)
	for i in 3:
		bench.keys[i].global_position = plants.grips[i].global_position
	shown_ticket = link.nonce if link else 0
	shown_offer = link and link.seconds > 0
	bench.arrange(
		delta, draft, order, focus, pressed, age, stand.dedicated, shown_offer
	)
	if moving():
		contact = bench.keys[pressed].global_position
	if inside and not town.bill.menu:
		rail.hint = hint()
		town.street_scene.hint.text = rail.hint


func reset():
	draft = 0
	link = null
	inside = false
	age = 1.
	life = 0.
	cursor = -1
	joy = 0.
