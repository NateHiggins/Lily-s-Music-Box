extends SceneTree
## Render-free focus regression. A real stand and ray with an empty purse:
## every unobstructed purchase attempt must reach the "short" reply.

class Club:
	var desk = {"state": 0}
	var phone = {"reviewing": 0}
	var shelf = false
	var cabinet = false
	var net = false

	func at_cabinet():
		return cabinet


class Buyer:
	extends CharacterBody3D
	var camera = Camera3D.new()
	var bag = {"visible": false}
	var pennies = 0
	var order = -1
	var attempts = 0
	var reply = ""
	var memory = {"papers": []}
	var owned = {}
	var news

	func area():
		return 0

	func tell(words):
		reply = words
		attempts += 1


class Street:
	extends Node3D
	var player = Buyer.new()
	var errands = player
	var stand = {"dedicated": true, "jam": Club.new()}
	var bill = {"menu": false, "marquee": {"showing": false}}
	var negative = {"visible": false}
	var atelier = {"visible": false}
	var preview_clock = {"position_minutes": 1200.}
	var table = {"connected": false}
	var orchestra
	var _closing = false

	func district():
		return "street"


var city = Street.new()
var desk
var failures = []


func _initialize():
	run.call_deferred()


func run():
	root.add_child(city)
	city.add_child(city.player)
	var eye = city.player.camera
	city.player.add_child(eye)
	desk = load("res://showcase/v4/news_desk.gd").new()
	city.add_child(desk)
	desk.mount(city)
	desk.stands._mount(city, "extra", Transform3D.IDENTITY, Vector3.ZERO, 1.8)
	eye.position = Vector3(.225, 0, 1.8)
	await physics_frame
	probe("uncovered", true)
	delivery_checks()
	var jam = city.stand.jam
	for pair in [
		[city.bill, "menu"], [city.bill.marquee, "showing"], [city.negative, "visible"],
		[city.atelier, "visible"], [jam.desk, "state"], [jam.phone, "reviewing"],
		[jam, "shelf"], [jam, "cabinet"]
	]:
		var old = pair[0][pair[1]]
		pair[0][pair[1]] = true if old is bool else 1
		probe(str(pair[1]), false)
		pair[0][pair[1]] = old
	city.stand = {"dedicated": false, "jam": {"net": false}}
	probe("solo", true)
	print("NEWS FOCUS failures ", failures)
	quit(0 if failures.is_empty() else 1)


func delivery_checks():
	# Simulate yesterday on the player's clock while the host is already
	# selling the following evening. Recheck freshness again on purchase.
	var original = city.stand
	var club = load("res://showcase/v4/club.gd").new()
	club.net = StreamPeerTCP.new()
	club.minute = 2640.
	city.stand = {"dedicated": true, "jam": club}
	_expect_stock("", "waiting for first club packet")
	club.seat = 1
	club.latest = 0
	club.age = 4.
	club.press_snapshot = 3.
	_expect_stock("1928-11-11", "host date")
	club.age += .5
	desk.buy("speaker")
	if city.player.reply != "Next delivery pending.":
		failures.append("sale on expired club clock")
	club.press_snapshot = club.age
	_expect_stock("1928-11-11", "resumed within same club minute")
	club.message = "offline"
	_expect_stock("", "lost connection")
	city.stand = original
	city.table = {"connected": true, "mode": 1, "SOLO": 0, "packet_count": 0,
		"age": 9., "last_frame": 8., "state": {"minute": 2640.}}
	_expect_stock("", "waiting for private table")
	city.table.packet_count = 1
	_expect_stock("1928-11-11", "private table date")
	city.table.age = 9.5
	_expect_stock("", "expired private table clock")
	city.table.connected = false
	_expect_stock("1928-11-10", "solo date restored")


func _expect_stock(day, label):
	desk._refresh()
	if desk._stock.speaker != day or desk._stock.record != day:
		failures.append([label, desk._stock.duplicate()])


func probe(label, enabled):
	desk._process(0.)
	var before = city.player.attempts
	for key in [KEY_E, KEY_G]:
		var event = InputEventKey.new()
		event.physical_keycode = key
		event.pressed = true
		root.push_input(event, true)
	for pad in [JOY_BUTTON_A, JOY_BUTTON_DPAD_DOWN]:
		var event = InputEventJoypadButton.new()
		event.button_index = pad
		event.pressed = true
		root.push_input(event, true)
	var click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	desk.buy("speaker")  # Errands' merchant fallback.
	if (
		desk.focus != ("speaker" if enabled else "")
		or desk.stands._ticket.visible != enabled
		or desk.hint("speaker").is_empty() == enabled
		or city.player.attempts != before + (6 if enabled else 0)
	):
		failures.append([label, desk.focus, city.player.attempts - before])
