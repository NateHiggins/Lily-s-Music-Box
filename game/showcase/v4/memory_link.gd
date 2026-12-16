extends "res://showcase/v4/cabinet_link.gd"
## One pick per turn. Only the club holds the deck. A missed pair has no
## face codes after the peek ends, even for the player who flipped it.
const BYTES = 36
const POINT = 4
const FLIP = 5
var deck = preload("res://showcase/v4/memory_deck.gd").new()
var state = {}
var cursor = 0
var _move = 0
var _sent_flip = false


func _init():
	action_code = 47
	machine_name = "Sand-Glass Memory"


func _clear_board():
	state = {}
	_move = 0
	cursor = 0
	_sent_flip = false
	_sequence = 0


func _clear_window():
	super()
	if not active():
		_clear_board()


func my_turn():
	return (phase == 3 and tick and not state.is_empty() and state.second < 0
		and role == SEATS[state.seat] and not _sent_flip and _move != FLIP)


func point(index):
	if my_turn() and index in range(16) and cursor != index and _sequence < 4094:
		cursor = index
		_move = POINT


func flip():
	if not my_turn() or state.faces[cursor] or _sequence >= 4095:
		return false
	_move = FLIP
	return true


func request(packet, command):
	super(packet, command)
	if (not _move or not waiting or command[0] != action_code or command[1] != POLL
			or not tick or phase != 3):
		return
	_sequence += 1
	command[1] = _move
	command.encode_u32(6, (tick << 16) | (_sequence << 4) | cursor)
	_sent_flip = _move == FLIP
	_move = 0


func _aisle(data):
	if active() or not _looking:
		return true
	_clear_window()
	if not data[4]:
		return true
	if data.decode_u32(0) or data[5] or data.decode_u16(16) or not _read_table(data):
		return false
	cursor = state.cursor
	display = "Partner wanted" if state.phase == 1 else "%d / 8 pairs" % state.matched
	return true


func _read_round(data):
	if not _read_table(data):
		return false
	generation = data.decode_u32(0)
	phase = state.phase
	role = data[5]
	seconds = state.seconds
	audience = data[8]
	if tick != state.token or state.second >= 0:
		_move = 0
		_sequence = 0
		_sent_flip = false
	tick = state.token
	# A pending pick uses the local cursor until our move reaches the club.
	if not _move:
		cursor = state.cursor
		_sent_flip = false
	return true


func _read_table(d):
	var token = d.decode_u16(16)
	if (d[4] not in [1, 2, 3, 4, 5, 7] or d[7] != team or d[9] >= team or d[10] > 40
			or d[11] > 8 or d[11] > d[10] or d[12] > 16 or d[13] > 16 or d[14] >= 16
			or d[15] >= 6 or token > 80 or (d[4] == 3 and d[5] and not token)
			or (d[4] == 4 and d[11] != 8) or (d[13] and (not d[12] or d[12] == d[13]))):
		return false
	var mask = d.decode_u16(18)
	var first = d[12] - 1
	var second = d[13] - 1
	var faces = d.slice(20)
	var seen = 0
	var matches = 0
	var counts = PackedByteArray()
	counts.resize(9)
	for n in 16:
		var value = faces[n]
		var paired = mask & (1 << n)
		if value > 8 or bool(value) != bool(paired or n == first or n == second):
			return false
		if value:
			counts[value] += 1
			if counts[value] > 2:
				return false
		if paired:
			seen ^= 1 << value
			matches += 1
	if seen or matches != d[11] * 2:
		return false
	state = {
		"phase": d[4], "team": team, "filled": filled, "seat": d[9], "seconds": d[6],
		"tries": d[10], "matched": d[11], "first": first, "second": second,
		"cursor": d[14], "print_id": d[15], "mask": mask, "faces": faces, "token": token
	}
	return true


func _ticket_count():
	if phase != 4 or state.is_empty() or state.matched != 8:
		return 0
	return 1 + int(state.tries <= 24) + int(state.tries <= 16)
