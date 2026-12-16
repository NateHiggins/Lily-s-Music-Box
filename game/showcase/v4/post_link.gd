extends "res://showcase/v4/cabinet_link.gd"
## Only the sorter can stamp. The other players point at a numbered box.
## Each address has a separate turn so a late stamp can't file a new letter.
const BYTES = 21
const POINT = 4
const SEND = 5
const BOXES = 25
const LETTERS = 23
const TRAY = 8
var deck = preload("res://showcase/v4/post_deck.gd").new()
var state = {}
var cursor = 0
var _move = 0
var _stamping = false


func _init():
	action_code = 68
	machine_name = "The Postmaster’s Trial"


func _reset_input():
	_move = 0
	_sequence = 0
	_stamping = false
	cursor = 0


func _clear_board():
	state = {}
	_reset_input()


func _clear_window():
	super()
	if not active():
		_clear_board()


func can_point():
	return (phase == 3 and tick and role in SEATS and not state.is_empty()
		and not state.mark and not _stamping and _move != SEND)


func my_turn():
	return can_point() and role == SEATS[state.seat]


func point(index):
	if not can_point() or index not in range(BOXES) or _sequence >= 2046:
		return
	if index == cursor and (my_turn() or state.hints[SEATS.find(role)] == index):
		return
	cursor = index
	_move = POINT


func send_letter():
	if not my_turn() or _sequence >= 2047:
		return false
	_move = SEND
	return true


func request(packet, command):
	super(packet, command)
	if (not _move or not waiting or command[0] != action_code or command[1] != POLL
			or not tick or phase != 3):
		return
	_sequence += 1
	command[1] = _move
	command.encode_u32(6, (tick << 16) | (_sequence << 5) | cursor)
	_stamping = _move == SEND
	_move = 0


func _aisle(data):
	if active() or not _looking:
		return true
	_clear_window()
	if not data[4]:
		return true
	if data.decode_u32(0) or data[5] or data[16] or not _read_table(data):
		return false
	cursor = state.cursor
	display = "Partner wanted" if state.phase == 1 else "%d / 8 sent" % state.sent
	return true


func _read_round(data):
	if not _read_table(data):
		return false
	generation = data.decode_u32(0)
	phase = state.phase
	role = data[5]
	seconds = state.seconds
	audience = data[8]
	if tick != state.token or state.mark:
		_reset_input()
	tick = state.token
	# Each helper sees their own cursor. The brass envelope tracks the sorter.
	if not _move and not _stamping:
		var index = SEATS.find(role)
		if index < 0 or index == state.seat or state.mark:
			cursor = state.cursor
		elif state.hints[index] >= 0:
			cursor = state.hints[index]
	return true


func _read_table(d):
	var live = d[4] == 3
	var marked = d[15] != 0
	if (d[4] not in [1, 2, 3, 4, 5, 7] or d[7] != team or d[9] >= team
			or d[10] > TRAY or d[11] > d[10] or d[12] > LETTERS or d[13] >= BOXES
			or d[14] > BOXES or d[15] > 2 or d[16] > TRAY):
		return false
	if (bool(d[12]) != live or marked != bool(d[14]) or (not live and (marked or d[16]))
			or (live and d[5] and d[16] != d[10] + int(not marked))
			or (live and not marked and d[10] == TRAY)
			or (live and d[9] != (d[10] - int(marked)) % team)):
		return false
	if (marked and (not d[10] or (d[15] == 1) != (d[13] + 1 == d[14])
			or (d[15] == 1 and not d[11]) or (d[15] == 2 and d[10] == d[11]))):
		return false
	if ((d[4] in [1, 2] and d[10]) or (d[4] in [4, 5] and d[10] != TRAY)
			or (d[4] == 4 and d[11] < 4) or (d[4] == 5 and d[11] >= 4)):
		return false
	var hints = []
	for i in 4:
		var hint = d[17 + i]
		if hint > BOXES or (hint and (not live or i >= team or i == d[9])):
			return false
		hints.append(hint - 1)
	state = {
		"phase": d[4], "team": team, "filled": filled, "seat": d[9], "seconds": d[6],
		"sent": d[10], "right": d[11], "letter": d[12] - 1, "cursor": d[13],
		"answer": d[14] - 1, "mark": d[15], "token": d[16], "hints": hints
	}
	return true


func _ticket_count():
	if phase != 4 or state.is_empty() or state.sent != TRAY:
		return 0
	return 1 + int(state.right >= 6) + int(state.right == TRAY)
