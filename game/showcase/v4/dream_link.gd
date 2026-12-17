extends RefCounted
## The public roster stays empty during a call. The club owns the shared
## illustration. A tenant's answer is always handled by the local reel.
const BYTES = 24
const OP = 41
# A sequence-zero control is distinct from a strike, a join or a poll.
# Older clubs return OFF, which continues to an ordinary invitation.
const RECEIPT = 112
const NO_DEVICE = -3
const KEYBOARD = -2
var line = preload("res://showcase/v4/duplex.gd").new()
var role = 0
var paused = false
var waiting = false
const DOORS = ["2A", "4A", "2C", "5B", "3B", "6C"]
var directory = false
var openings = 0
var listed = false
var room = -1
var helper = false
var pad_used = false
var paid = 0
var message = ""
var _until = 0
var _calling = -1
var _generation = 0
var _sequence = 0
var _pressed = false
var _device = NO_DEVICE
var _rest = false
var _discard = false
var _withdraw = false
var _pos = Vector3.ZERO
var _probe = false
var _delivery = 0
var _retry_at = 0
var _receipt_case = -1
var _ack_ready = false
var _sent_ack = false
var _sent_probe = false


func active():
	return _calling >= 0


func release():
	_device = NO_DEVICE
	_pressed = false


func leave(note = ""):
	if waiting:
		_discard = true
	if active():
		_withdraw = true
	_calling = -1
	listed = false
	_probe = false
	_generation = 0
	_sequence = 0
	paid = 0
	paused = false
	line.clear()
	release()
	message = note
	_until = Time.get_ticks_msec() + 2800


func reset():
	leave()
	directory = false
	openings = 0
	room = -1
	waiting = false
	_discard = false
	_withdraw = false
	_delivery = 0
	_retry_at = 0
	_receipt_case = -1
	_ack_ready = false
	_sent_ack = false
	_sent_probe = false


func locate(city, place, resting):
	room = -1
	_ack_ready = false
	_rest = resting or city.bill.menu
	# Only confirm delivery after a durable personal save. The case and
	# server generation are all that ever go back to this telephone.
	if _delivery and place == "orison" and not _rest and not city.calls_dirty:
		var house = city.street_scene.house
		if (
			house.address == _receipt_case and house.travel < 0.
			and Time.get_ticks_msec() >= _retry_at and not active()
			and (city.pending_reply == _receipt_case or city.personal > _receipt_case)
		):
			_ack_ready = true
			_pos = city.player.global_position
	if _rest:
		release()
	if place == "orison" and not city.bill.tucked():
		var h = city.street_scene.house
		if (
			h.travel < 0. and h.address >= 0 and h.address < 6
			and h.address <= h.open_case and h.address != city.pending_reply
		):
			room = h.address
			helper = h.open_case > room
			_pos = city.player.global_position
	if room < 0:
		message = ""
	if active() and _calling != room:
		leave()


func action(event, bill, club):
	var key = event is InputEventKey
	var pad = event is InputEventJoypadButton
	if not (key or pad) or event.is_echo():
		return false
	var code = (event.keycode if event.keycode else event.physical_keycode) if key else 0
	# Street navigation consumes B before club input. B still puts a personal reply aside.
	var hang_up = code == KEY_N or (pad and event.button_index == JOY_BUTTON_Y)
	if active() and not bill.menu and hang_up and event.is_pressed():
		leave("Call ended")
		return true
	if (key and code != KEY_F7) or (pad and event.button_index != JOY_BUTTON_RIGHT_SHOULDER):
		return false
	var device = KEYBOARD if key else event.device
	if not event.is_pressed():
		var held = _device == device
		if held:
			_device = NO_DEVICE
		return held
	if (
		room < 0 or _rest or bill.menu or bill.tucked() or not club.seat
		or (pad and bill.demo.cinema.gameplay_binding(event))
	):
		return false
	pad_used = pad
	if not active():
		if club.direction or club.phone.target or club.processing_order or club.command:
			leave("Finish your other game first")
		else:
			_calling = room
			_probe = not helper
			message = ""
	elif line.ready == 1 and directory and not helper and not paused:
		listed = true
	elif line.ready == 3 and not paused and _device == NO_DEVICE:
		_device = device
		_pressed = true
	return true


func needs_update():
	return active() or _withdraw or _ack_ready


func request(packet, command):
	# A cancelled offer must send one ordinary heartbeat before redialling.
	if _withdraw:
		_withdraw = false
		return
	if not _ack_ready and (not active() or line.done or (_rest and not _generation)):
		return
	packet.fill(0)
	for i in 3:
		packet.encode_float(4 + 4 * i, _pos[i])
	packet[20] = 253
	command[0] = OP
	waiting = true
	if _ack_ready or _probe:
		_sent_ack = _ack_ready
		_sent_probe = not _sent_ack
		command[1] = RECEIPT | (_receipt_case if _sent_ack else _calling)
		command.encode_u32(2, _delivery if _sent_ack else 0)
		command.encode_u32(6, 0)
		_ack_ready = false
		return
	_sequence += 1
	var bits = _calling | (8 if helper else 0)
	if not _generation:
		bits |= 128
	if _rest:
		bits |= 64
	elif listed and line.ready == 1:
		bits |= 16 | 32
	elif line.ready == 3 and not paused:
		bits |= (16 if _device != NO_DEVICE else 0) | (32 if _pressed else 0)
	command[1] = bits
	command.encode_u32(2, _generation)
	command.encode_u32(6, _sequence)
	_pressed = false


func _receipt(data, episode):
	if not data.decode_u32(0):
		return data.decode_u64(4) == 0 and data.decode_u64(12) == 0 and data.decode_u32(20) == 0
	return (
		data[4] == episode and data[5] == 3 and data[6] == 0 and data[7] == 0
		and data[8] == 0 and data[9] == 4 and data[10] == 0 and data[11] == 1
		and data.decode_u64(12) == 0 and data.decode_u32(20) == 0
	)


func receive(data):
	if data.size() != BYTES:
		return false
	waiting = false
	var was_probe = _sent_probe
	var was_ack = _sent_ack
	_sent_probe = false
	_sent_ack = false
	if was_ack:
		return _acknowledged(data)
	if _discard:
		_discard = false
		return true
	return _resume_call(data) if was_probe else _receive_frame(data)


func _acknowledged(data):
	_discard = false
	if not _receipt(data, _receipt_case):
		return false
	_ack_ready = false
	# A matching echo means the server could not commit the ACK yet.
	# Back off without blocking the private reply or other club controls.
	if data.decode_u32(0) == _delivery:
		_retry_at = Time.get_ticks_msec() + 3000
	else:
		_delivery = 0
		_receipt_case = -1
	return true


func _resume_call(data):
	_probe = false
	if not active() or helper or not _receipt(data, _calling):
		return false
	var serial = data.decode_u32(0)
	if not serial:
		return true  # No prior delivery. Proceed to JOIN on the next poll.
	_generation = serial
	return line.accept([_calling, 3, 0, 0., 0, 0., 0., true, serial, false, false])


func _receive_frame(data):
	var serial = data.decode_u32(0)
	if not serial:
		leave("Call ended   ·   Try again together")
		return true
	if (
		data[4] != _calling or data[5] not in [1, 3] or data[6] > 1 or data[7] > 1
		or data[9] > 15 or data[10] > 3 or data[11] != 0
		or (line.ready == 3 and (serial != _generation or data[5] != 3 or data[7] != role))
	):
		return false
	var flags = data[9]
	if not line.accept([
		data[4], data[5], data[6], data.decode_float(12), data[8], data.decode_float(16),
		data.decode_float(20), bool(flags & 4), serial, bool(flags & 1), bool(flags & 2)
	]):
		return false
	_generation = serial
	role = data[7]
	paused = bool(flags & 8)
	paid = data[10]
	if paused:
		release()
	return true


func finish(city):
	if not active() or not line.done or _rest:
		return
	var house = city.street_scene.house
	if house.open_case == _calling:
		house.dream(false)
		if not house.reel.visible:
			return
		house.reel.end_game(true)
		city.track_calls(house)
		if city.pending_reply == _calling and not helper:
			_delivery = _generation
			_retry_at = 0
			_receipt_case = _calling
	leave("Call complete" + ("   ·   +%d¢ in the club" % paid if paid else ""))


func draw(bill, top):
	if room < 0:
		return false
	if active() and line.ready == 3 and not line.done:
		bill.art.paint(bill, line, role, "Partner paused" if paused else "")
		return true
	var text = bill.pair_text("F7   Help with this call" if helper else "F7   Answer together")
	if active() and _probe:
		text = "Checking for a past call…"
	elif active() and directory and line.ready == 1 and not helper:
		var exit = "Y" if pad_used else "N"
		var ask = "RB" if pad_used else "F7"
		text = ("Help posted for " + DOORS[room] if listed else
			"Waiting   ·   " + ask + "   Ask the club for help at " + DOORS[room])
		text += "   ·   " + exit + "   Hang up"
	elif active():
		text = "Waiting for a partner   ·   %s   Hang up" % ("Y" if pad_used else "N")
	elif message and Time.get_ticks_msec() < _until:
		text = message
	else:
		if openings & (1 << room):
			text = bill.pair_text("F7   Join the call at " + DOORS[room])
		else:
			text += "   ·   Both use the same phone"
	bill.plate(Rect2(top - Vector2(264, 10), Vector2(528, 44)))
	bill.line(top + Vector2.DOWN * 12, text, bill.CREAM, 17, 504)
	return true
