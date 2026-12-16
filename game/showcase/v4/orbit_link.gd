extends "res://showcase/v4/cabinet_link.gd"
## A late release belongs to one ring and cannot fire its successor.
const BYTES = 64
const AIM = 4
const HOLD = 5
const RELEASE = 6
const CANCEL = 7
var deck = preload("res://showcase/orbit_glass.gd").new()
var state = {}
var _moves = []
var _released = false


func _init():
	action_code = 46
	machine_name = "Brass Orbit"


func _ticket_count():
	var index = SEATS.find(role)
	if not _released or index < 0 or not state.scores[index]:
		return 0
	var ranks = state.ranks.slice(0, team)
	for seat in team:
		if seat not in ranks:
			return 0
	return maxi(1, 3 - ranks.find(index))


func _clear_board():
	state = {}
	_moves.clear()
	_released = false
	_sequence = 0


func _clear_window():
	super()
	if not active():
		_clear_board()


func my_turn():
	return (phase == 3 and tick and not state.is_empty() and not state.airborne
		and role == SEATS[state.seat])


func aim(mm):
	if not my_turn() or _sequence >= 1020:
		return
	if _moves and _moves.back()[0] == AIM:
		_moves.pop_back()
	_moves.append([AIM, mm])


func hold(mm):
	if my_turn() and _sequence < 1021:
		_moves.append([HOLD, mm])


func release(mm):
	if my_turn():
		_moves.append([RELEASE, mm])


func clear_input():
	_moves.clear()
	if my_turn():
		_moves.append([CANCEL, 0])


func request(packet, command):
	super(packet, command)
	if (not waiting or command[0] != action_code or command[1] != POLL or not my_turn()
			or _moves.is_empty() or _sequence >= 1023):
		return
	var move = _moves.pop_front()
	_sequence += 1
	command[1] = move[0]
	if move[0] == RELEASE:
		_released = true
	command.encode_u32(6, (tick << 20) | (_sequence << 10) | (clampi(move[1], -300, 300) + 300))


func _aisle(data):
	if active() or not _looking:
		return true
	_clear_window()
	if not data[4]:
		return true
	if data.decode_u32(0) or data[5] or data.decode_u32(60) or not _read_card(data):
		return false
	display = "Partner wanted" if state.phase == 1 else "High score   ·   %d" % state.scores.max()
	return true


func _read_round(data):
	if not _read_card(data):
		return false
	generation = data.decode_u32(0)
	phase = state.phase
	role = state.role
	seconds = state.seconds
	audience = data[7]
	if tick != state.token or state.airborne:
		_moves.clear()
		_sequence = 0
	tick = state.token
	return true


func _read_card(d):
	if (d[4] not in [1, 2, 3, 4, 7] or d[8] != team or d[9] >= team or d[10] not in [1, 2, 3]
			or d[11] > 1 or d[12] > 1 or d[13] > 15 or d[14] > 8 or d[15] > 8
			or d.decode_u32(60) > 4095 or (d[4] == 3 and d[5] and not d.decode_u32(60))):
		return false
	for offset in [16, 20, 24, 28]:
		if not is_finite(d.decode_float(offset)):
			return false
	if (absf(d.decode_float(20)) > .301 or absf(d.decode_float(24) - .5) > .5
			or d.decode_float(28) < 0. or d.decode_float(28) > 3.):
		return false
	state = {
		"phase": d[4], "role": d[5], "seconds": d[6], "players": d[8], "seat": d[9],
		"round_no": d[10], "toss": d[11], "hand": d[12], "tie": bool(d[13] & 1),
		"held": bool(d[13] & 2), "airborne": bool(d[13] & 4), "touched": bool(d[13] & 8),
		"result": d[14] - 1, "star": d[15] - 1, "clock": d.decode_float(16),
		"aim": d.decode_float(20), "charge": d.decode_float(24), "elapsed": d.decode_float(28),
		"scores": [], "accuracy": [], "runs": [], "ranks": [], "token": d.decode_u32(60)
	}
	for i in 4:
		if d[56+i] >= team and d[56+i] != 255:
			return false
		state.scores.append(d.decode_u16(32 + 2*i))
		state.accuracy.append(d.decode_u16(40 + 2*i))
		state.runs.append(d.decode_u16(48 + 2*i))
		state.ranks.append(d[56+i])
	return true
