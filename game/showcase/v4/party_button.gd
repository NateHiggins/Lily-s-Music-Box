extends RefCounted
## One campaign button, owned by the playbill only when a shared action
## is available. The bag, exhibits, private replies and city keep their inputs.
const Device = preload("res://showcase/input_device.gd")
const BUTTON = JOY_BUTTON_RIGHT_SHOULDER
const KEYBOARD = -2
const NONE = -3
var source = NONE
var test = InputEventJoypadButton.new()


func reset(table):
	source = NONE
	table.action = false
	table.held = false
	table.replay = false


func release(event, table):
	if event.is_pressed():
		return
	if event is InputEventKey and (event.keycode == KEY_F7 or event.physical_keycode == KEY_F7):
		if source == KEYBOARD:
			table.held = false
			source = NONE
	elif (
		event is InputEventJoypadButton and event.button_index == BUTTON and event.device == source
	):
		table.held = false
		source = NONE


func strike(table, device, replay = false):
	if not table.connected or table.resting or table.away or table.waiting_for_update():
		return
	source = device
	table.replay = replay
	table.action = true
	table.held = not replay


func _init():
	test.button_index = BUTTON
	test.pressed = true


func available(city):
	return not city.cinema.gameplay_binding(test)


func label(text, city):
	if not Device.is_pad() or not available(city):
		return text
	# Replay remains a deliberate keyboard chord. Never invite a reset on a tap.
	if "Shift + F7" in text:
		return text
	if "F8" in text and walks(city.bill) and clear_view(city):
		return text.replace("F8", "RB")
	return text.replace("F7", "RB")


func walks(bill):
	return (
		bill.table.state.cases > 0
		and bill.zone in ["street", "arcade"]
		and not (bill.zone == "arcade" and bill.table.state.chapter == 3)
	)


func clear_view(city):
	if city.negative.visible:
		return false
	var bar = city.bar_scene
	if is_instance_valid(bar):
		if not bar.post or bar.post._open_exhibit() or bar.post.on_stage:
			return false
		var hall = bar.post.encore
		if hall:
			if hall.counter.mode >= 0 or hall.shops.kneel or hall.shops.reading >= 0:
				return false
			# Photo Supplies has its own RB screening.
			return not city.negative.in_shop()
		return bar.post.active and not (bar.post.pool and bar.post.pool.held)
	var road = city.street_scene
	return (
		is_instance_valid(road)
		and road.phase == road.Phase.WALK
		and not road.zoom
		and road.house.travel < 0.
		and road.grocery.mode == road.grocery.Mode.ROAM
	)


func press(event, bill):
	var city = bill.demo
	var table = bill.table
	if (
		event.button_index != BUTTON
		or not table.connected
		or city.stand.jam.net
		or city.cinema.gameplay_binding(event)
		or not clear_view(city)
	):
		return false
	var s = table.state
	var walk = walks(bill)
	if not walk:
		match s.chapter:
			3:
				if bill.zone != "arcade" or not table.paired("arcade"):
					return false
			6, 7:
				if bill.zone != "bar" or not table.paired("bar", 3. if s.chapter == 6 else 6.):
					return false
			_:
				if not bill.actionable():
					return false
	Device.observe(event)
	if walk:
		city.memorial.use(city)
	else:
		strike(table, event.device)
	bill.consult = 5.
	return true
