extends "res://showcase/v4/cabinet_link.gd"
## One authority for the actual flip tiles. Only commands travel upstream.
const BYTES = 400
var score = 0
var slams = 0
var heading = RIGHT
var cells = PackedByteArray()
var window = PackedByteArray()


func _init():
	action_code = 39
	machine_name = "Wyrm Stack"


func _ticket_count():
	# Only a steering, stacking or slam input can advance this seat's sequence.
	return 3 if _sequence and score >= 5 and slams else 0


func _clear_board():
	score = 0
	slams = 0
	heading = RIGHT
	cells.clear()


func _clear_window():
	super()
	window.clear()


func stacker():
	return 4 if team == 4 else 2


func slammer():
	return SEATS[team - 1]


func act(direction, pulse):
	if phase != 3 or role == 3 or _queue.size() >= 3:
		return
	var kind = IDLE
	if role == slammer() and pulse:
		kind = PULSE
	elif direction.y and role in [1, stacker()]:
		kind = UP if direction.y < 0 else DOWN
	elif direction.x and role == (2 if team == 4 else 1):
		kind = LEFT if direction.x < 0 else RIGHT
	if kind:
		_queue.append(kind)
	return kind


func _aisle(data):
	if active() or not _looking:
		return true
	window.clear()
	display = ""
	if not data[4]:
		return true
	if data[4] > 7 or data.decode_u32(0) or data[5] or data[9]:
		return false
	window = data.slice(16)
	for cell in window:
		if cell > 5:
			return false
	match data[4]:
		1:
			display = "Partner wanted"
		2, 3:
			display = "Live   ·   %d / 5" % data[6]
		4:
			display = "Team wins!"
		_:
			display = "Game over"
	return true


func _read_round(data):
	var host_id = data.decode_u32(0)
	var step = data.decode_u32(12)
	if (
		data[4] not in range(1, 8) or data[9] > 1
		or data[10] not in [UP, RIGHT, DOWN, LEFT] or data[11] > 15
		or step < tick or step > 501
	):
		return false
	var face = data.slice(16)
	if face.size() != 384 or face.count(5) != 1:
		return false
	for cell in face:
		if cell > 5:
			return false
	generation = host_id
	phase = data[4]
	role = data[5]
	score = data[6]
	slams = data[7]
	seconds = data[8]
	paid = data[9]
	heading = data[10]
	audience = data[11]
	tick = step
	cells = face
	if phase != 3:
		_queue.clear()
	return true
