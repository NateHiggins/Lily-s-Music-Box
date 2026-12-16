extends "res://showcase/v4/cabinet_link.gd"
## One moving belt and alternating pedals. The club sends the entire rack so
## a late arrival can look through the glass without replaying a single jump.
const BYTES = 64
const JUMP = 16
var deck = preload("res://showcase/v4/midway_deck.gd").new()
var state = {}


func _init():
	action_code = 43
	machine_name = "Lily’s Midway"


func _ticket_count():
	# Jump is the only numbered command. Each seat has to clear its share.
	return 3 if _sequence and state.cleared == 12 else 0


func _clear_board():
	state = {}


func _clear_window():
	super()
	if not active():
		state = {}


func jump():
	# Repeated taps within one network frame cannot queue up a later turn.
	if phase == 3 and role in SEATS and role == state.get("turn", 0) and not _queue:
		_queue.append(JUMP)


func _aisle(data):
	if active() or not _looking:
		return true
	_clear_window()
	if not data[4]:
		return true
	if data.decode_u32(0) or data[5] or data[7] or data[8] or not _read_belt(data):
		return false
	match state.phase:
		1:
			display = "Partner wanted"
		2, 3:
			display = "Jumps   ·   %d / 12" % state.cleared
		4:
			display = "12 jumps!"
		_:
			display = "Game over"
	return true


func _read_round(data):
	if (
		data.decode_u32(12) < tick or data[7] > 1
		or (data[7] and (data[4] != 4 or data[5] == 3))
		or not _read_belt(data)
	):
		return false
	generation = data.decode_u32(0)
	phase = state.phase
	role = state.role
	seconds = state.seconds
	paid = state.paid
	audience = data[8]
	tick = state.tick
	if phase != 3 or role != state.turn:
		_queue.clear()
	return true


func _read_belt(data):
	var distance = data.decode_float(16)
	var speed = data.decode_float(20)
	var height = data.decode_float(24)
	var flight = data.decode_float(28)
	if (
		data[4] not in range(1, 7) or data[6] > (90 if data[4] == 1 else 30) or data[8] > 15
		or data[9] > 3 or data[10] > 15 or data[11] > 12 or data.decode_u32(12) > 3600
		or not Vector4(distance, speed, height, flight).is_finite()
		or distance < 0. or distance > 12600. or speed < 244. or speed > 420.
		or height < 0. or height > 141.01 or flight < 0. or flight > .841
	):
		return false
	var rack = []
	var turn = 0
	for index in 4:
		var at = 32 + 8 * index
		var kind = data[at + 4]
		if kind == 255:
			continue
		var x = data.decode_float(at)
		var flags = data[at + 5]
		var owner = data[at + 7]
		if (
			not is_finite(x) or x < -84. or x > 801. or kind > 2
			or flags > 7 or owner not in SEATS.slice(0, team)
			or (not rack.is_empty() and x <= rack.back().x)
		):
			return false
		if not turn and not (flags & 5):
			turn = owner
		rack.append({
			"x": x, "kind": kind, "role": owner, "hit": bool(flags & 1),
			"taken": bool(flags & 2), "passed": bool(flags & 4),
			"compression": data[at + 6] / 255.
		})
	if rack.is_empty():
		return false
	state = {
		"phase": data[4], "role": data[5], "seconds": data[6], "paid": data[7],
		"tickets": data[9], "notes": data[10], "cleared": data[11], "tick": data.decode_u32(12),
		"distance": distance, "speed": speed, "height": height, "airtime": flight,
		"obstacles": rack, "turn": turn
	}
	return true
