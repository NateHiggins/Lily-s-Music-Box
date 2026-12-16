extends RefCounted
## One board for a local keeper or an authoritative club pair. The server
## changes both tickets after a stroke, so latched input cannot skip a stop.
const DIAL = 1 << 19
const TURN = 36
const ORDERS = [[7, 3, 6], [2, 5, 1], [5, 1, 7], [3, 8, 2], [8, 4, 1], [1, 6, 3]]
var active = false
var waiting = false
var generation = 0
var sent = 0
var nonce = 0
var key = -1
var level = 4
var order = 0
var solved = 0
var role = 0
var seconds = 0
var last = 0
var serial = 0
var paid = false
var cooldown = 0
var finale = 0.
var partner = 0
var total = 0


func reset():
	generation += 1
	nonce = 0
	key = -1
	level = 4
	order = 0
	solved = 0
	role = 0
	seconds = 0
	last = 0
	serial = 0
	paid = false
	cooldown = 0
	finale = 0.
	partner = 0
	total = 0


func update(place, pos, paused, tuned):
	var near = (
		place == "overlook"
		and not paused
		and not tuned
		and pos.x >= 149.
		and pos.x <= 151.26
		and absf(pos.z - 102.6) <= 2.2
		and pos.y >= 20.67
		and pos.y <= 21.89
	)
	if near != active:
		active = near
		reset()


func choose(action, visible_ticket):
	if not active or action < 0 or action > 3:
		return false
	if action != 3 and (not nonce or key >= 0):
		return false
	if action != 3 and (nonce != visible_ticket or solved == 3):
		return false
	if action < 2 and role and role != action + 2:
		return false
	key = action
	return true


func poll(jam):
	if not active:
		return false
	if not jam.command.is_empty():
		reset()
		return false
	# Withdrawal leaves the dial for a poll. It also works when a partner
	# moved the wheel after STOP was painted and invalidated our ticket.
	if key == 3:
		reset()
		return false
	waiting = true
	sent = generation
	if key >= 0 and nonce and not jam.processing_order:
		jam.ask(TURN, nonce)
		if not jam.command.is_empty():
			jam.command[1] = key
			nonce = 0
			key = -1
	return true


func receive(data):
	waiting = false
	if generation != sent or not active:
		return true
	var ticket = data.decode_u32(8)
	if not ticket:
		reset()
		return true
	var card = data.slice(28, 60)
	var until_time = card.decode_double(12)
	var other = card.decode_u32(20)
	if (
		card[0] > 8
		or card[1] >= ORDERS.size()
		or card[2] > 3
		or card[3] > 3
		or card[4] > 9
		or card[5] > 20
		or card[6] > 2
		or card[7] > 1
		or card.decode_u16(8) > 300
		or not is_finite(until_time)
		or until_time < 0.
		or (card[2] == 3) != (until_time > 0.)
		or (card[3] >= 2) != (other > 0)
		or (card[3] == 1) != (card[5] > 0)
		or card.decode_u32(28)
	):
		return false
	if nonce and ticket != nonce and key != 3:
		key = -1
	nonce = ticket
	level = card[0]
	order = card[1]
	solved = card[2]
	role = card[3]
	seconds = card[5]
	last = card[6]
	paid = bool(card[7])
	cooldown = card.decode_u16(8)
	serial = card.decode_u16(10)
	finale = until_time
	partner = other
	total = card.decode_u32(24)
	return true


static func pressure(value, wheel):
	return clampi(value + (-2 if wheel == 0 else 3), 0, 8)


func spin(wheel):
	var to = pressure(level, wheel)
	if solved == 3 or to == level:
		return
	level = to
	last = wheel + 1
	serial += 1
	if level == target():
		solved += 1


func target():
	return ORDERS[order][mini(2, solved)]


# The attendant gives one tip, never plays the rest of a turn for you.
func tip():
	var route = [[level, -1]]
	var seen = {level: true}
	while not route.is_empty():
		var step = route.pop_front()
		for wheel in 2:
			var next = pressure(step[0], wheel)
			if seen.has(next):
				continue
			var first = wheel if step[1] < 0 else step[1]
			if next == target():
				return first
			seen[next] = true
			route.append([next, first])
	return -1
