extends "res://showcase/v4/cabinet_link.gd"
## One physical ball. Local switches send edges, never a score or a trajectory.
const BYTES = 48
const BUTTONS = 16
const STAMPS = [
	"", "EARLY BIRD   +500", "CHAIN", "FILED   +1000", "BUDGET SURPLUS   +3000",
	"PTO APPROVED   +1 BALL   +3000", "POSITION ELIMINATED", "RETURN TO SENDER"
]
var deck = preload("res://showcase/v4/paper_deck.gd").new()
var state = {}
var _contacts = 0
var _nudged = false


func _init():
	action_code = 40
	machine_name = "Paper Jam"


func _ticket_count():
	if not _sequence or state.points < 1000 or state.flips != 3 or not state.returns:
		return 0
	# A win requires both flippers and a launch. A fourth seat only nudges.
	return 3 if role != 5 or _nudged else 0


func _clear_board():
	state = {}
	_contacts = 0
	_nudged = false


func _clear_window():
	super()
	if not active():
		state = {}


func flip(held):
	if phase == 3 and role in [1, 2]:
		_press(1, held)


func launcher():
	return 2 if team == 2 else 4


func nudge(right):
	if phase == 3 and role == 5 and not state.waiting and not state.nudge and not _queue:
		_queue.append(21 if right else 20)


func pull(held):
	if phase == 3 and role == launcher():
		_press(2, held)


func _press(mask, held):
	var next = (_contacts | mask) if held else (_contacts & ~mask)
	if next == _contacts:
		return
	_contacts = next
	# Preserve a short down/up within one frame. On a slower connection
	# always keep the latest release so neither stapler can latch forever.
	if _queue.size() >= 3:
		_queue.pop_back()
	_queue.append(BUTTONS | _contacts)


func _aisle(data):
	if active() or not _looking:
		return true
	_clear_window()
	if not data[4]:
		return true
	if data.decode_u32(0) or data[5] or data[7] or data[8] or not _read_table(data):
		return false
	match data[4]:
		1:
			display = "Partner wanted"
		2, 3:
			display = "Live   ·   %d points" % state.points
		4:
			display = "Shift complete!"
		_:
			display = "Shift ended"
	return true


func _read_round(data):
	var step = data.decode_u32(12)
	if step < tick or data[7] > 1 or (data[7] and (data[4] != 4 or data[5] == 3)):
		return false
	if not _read_table(data):
		return false
	generation = data.decode_u32(0)
	phase = data[4]
	role = data[5]
	seconds = data[6]
	paid = data[7]
	audience = data[8]
	tick = step
	if role == 5 and state.nudge:
		_nudged = true
	if phase != 3:
		_queue.clear()
		_contacts = 0
	return true


func _read_table(data):
	var ball = Vector2(data.decode_float(20), data.decode_float(24))
	var velocity = Vector2(data.decode_float(28), data.decode_float(32))
	var flags = data[9]
	if (
		data[4] not in range(1, 7) or data[6] > 120 or data[8] > 15
		or (flags >> 6) == 3 or (team < 4 and flags > 63)
		or data[10] > 15 or data[11] > 4 or data.decode_u32(12) > 28800
		or not ball.is_finite() or not velocity.is_finite() or velocity.length() > 1101.
		or not Rect2(160, 0, 400, 520).has_point(ball)
		or data[46] >= STAMPS.size() or data[47] > 7
	):
		return false
	state = {
		"won": data[4] == 4,
		"ball": ball, "speed": velocity, "points": data.decode_u32(16), "balls": data[11],
		"held": [bool(flags & 16), bool(flags & 32)], "waiting": bool(flags & 1),
		"pulling": bool(flags & 2), "gate_open": bool(flags & 4), "skill": bool(flags & 8),
		"nudge": flags >> 6, "flips": data[10] & 3, "returns": data[10] >> 2, "charge": data[36] / 255.,
		"lift": [data[37] / 255., data[38] / 255.],
		"flash": [data[39] * .16 / 255., data[40] * .16 / 255., data[41] * .16 / 255.],
		"sling": [data[42] * .18 / 255., data[43] * .18 / 255.],
		"overtime": data[44] * 10. / 255., "bonus": data[45] * 1.35 / 255.,
		"stamp": STAMPS[data[46]], "lights": data[47]
	}
	return true
