extends "res://showcase/v4/cabinet_link.gd"
## One lift. Floor ownership alternates between seats. A request belongs to
## a specific rider and leg, so an old button press can't hail the next one.
const BYTES = 38
const SEND = 4
const FLOORS = 8
var deck = preload("res://showcase/v4/lift_deck.gd").new()
var state = {}
var cursor = 1
var _calls = []
var _sent = 0


func _init():
	action_code = 69
	machine_name = "Run the Car"


func _clear_board():
	state = {}
	cursor = 1
	_calls.clear()
	_sent = 0


func _clear_window():
	super()
	if not active():
		_clear_board()


func mine(landing):
	return landing >= 0 and landing < FLOORS and landing % team == SEATS.find(role)


func _call_at(landing):
	if not mine(landing) or phase != 3 or landing in state.stops:
		return 0
	for rider in state.riders:
		if landing == (rider.to if rider.aboard else rider.from):
			return (rider.id << 3) | landing
	return 0


func can_send(landing):
	if not active() or not _can_play or phase != 3 or _sequence + _calls.size() >= 8191:
		return false
	var call_id = _call_at(landing)
	return call_id != 0 and call_id != _sent and call_id not in _calls


func send_floor(landing):
	if not can_send(landing):
		return false
	cursor = landing
	_calls.append(_call_at(landing))
	return true


func request(packet, command):
	super(packet, command)
	if (not waiting or command[0] != action_code or command[1] != POLL or phase != 3):
		return
	while _calls:
		var call_id = _calls.pop_front()
		if call_id != _call_at(call_id & 7):
			continue
		_sequence += 1
		command[1] = SEND
		command.encode_u32(6, (_sequence << 19) | call_id)
		_sent = call_id
		return


func _aisle(data):
	if active() or not _looking:
		return true
	_clear_window()
	if not data[4]:
		return true
	if data.decode_u32(0) or data[5] or not _read_car(data):
		return false
	display = "Partner wanted" if state.phase == 1 else "%d rides" % state.delivered
	cursor = roundi(state.at)
	return true


func _read_round(data):
	if not _read_car(data):
		return false
	generation = data.decode_u32(0)
	phase = state.phase
	role = data[5]
	seconds = state.seconds
	audience = data[8]
	_sent = 0
	if phase != 3:
		_calls.clear()
	if not mine(cursor):
		cursor = roundi(state.at) if role == 3 else SEATS.find(role)
	if phase == 3 and role != 3 and not can_send(cursor):
		# Point at the soonest pickup first, then a drop. Keep a manual
		# selection as long as that button still needs the player's help.
		var best = 99
		for rider in state.riders:
			var landing = rider.to if rider.aboard else rider.from
			var rank = 20 if rider.aboard else rider.patience
			if rank < best and can_send(landing):
				best = rank
				cursor = landing
	return true


func _read_car(d):
	if (d[4] not in [1, 2, 3, 4, 5, 7] or d[7] != team or d[9] > 224 or d[10] > 1
			or d[16] >= (1 << team) or d[17] or d[18] or d[37]
			or (d[4] in [1, 2] and (d[14] or d[15] or d[16]))
			or (d[4] == 4 and not d[14]) or (d[4] == 5 and d[14])):
		return false
	var controlled = d[4] == 3 and d[5] in SEATS
	var riders = []
	var floors = []
	var ids = []
	var lit = []
	for i in 3:
		var p = 19 + i * 6
		var start = d[p]
		var goal = d[p + 1]
		var aboard = d[p + 2] == 1
		var id = d.decode_u16(p + 4)
		if (start >= FLOORS or goal >= FLOORS or start % team == goal % team
				or start in floors or goal in floors or d[p + 2] > 1 or d[p + 3] > 18
				or bool(id) != controlled or (controlled and id in ids)):
			return false
		floors.append_array([start, goal])
		ids.append(id)
		lit.append(goal if aboard else start)
		riders.append({"from": start, "to": goal, "aboard": aboard,
			"patience": d[p + 3], "id": id})
	var stops = []
	for i in 3:
		var landing = d[11 + i] - 1
		if landing < 0:
			continue
		if i != stops.size() or landing not in lit or landing in stops:
			return false
		stops.append(landing)
	state = {
		"phase": d[4], "team": team, "filled": filled, "seconds": d[6],
		"at": d[9] / 32., "doors": bool(d[10]), "stops": stops, "delivered": d[14],
		"gave_up": d[15], "helped": d[16], "riders": riders
	}
	return true


func _ticket_count():
	var seat = SEATS.find(role)
	if phase != 4 or state.is_empty() or seat < 0 or not (state.helped & (1 << seat)):
		return 0
	return int(state.delivered >= 1) + int(state.delivered >= 3) + int(state.delivered >= 6)
