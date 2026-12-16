extends RefCounted
## One visitor's bound bunch and one editable draft. The open offer only
## moves a middle stem. WRAP is a separate, single-use household action.
const DIAL = 1 << 20
const CUT = 35
const WISHES = [18, 20, 24, 28, 32, 34]
var active = false
var waiting = false
var generation = 0
var sent = 0
var button = -1
var nonce = 0
var held = 0
var order = 0
var saved = 0
var reply = 0
var trades = 0
var seconds = 0
var cooldown = 0
var receipt = 0


# Each complete vase occupies exactly one code in 13..39. Leading white
# lilies count as stems too, unlike the empty vase.
static func stems(code):
	var result = []
	if code < 1 or code > 39:
		return result
	while code > 0:
		result.push_front((code - 1) % 3)
		code = floori((code - 1) / 3.)
	return result


static func full(code):
	return code >= 13 and code <= 39


func clear():
	generation += 1
	button = -1
	nonce = 0
	held = 0
	order = 0
	saved = 0
	seconds = 0
	reply = 0
	trades = 0
	cooldown = 0


func update(place, pos, paused, tuned):
	var near = (
		place == "overlook"
		and not paused
		and not tuned
		and pos.z >= 139.45
		and pos.z <= 151.35
		and pos.x >= 147.2
		and pos.x <= 157.62
		and pos.y >= 16.23
		and pos.y <= 17.48
	)  # Preserve a draft through a jump.
	if near != active:
		active = near
		clear()


func choose(key, shown_ticket):
	if not active or button >= 0 or not nonce or nonce != shown_ticket or key < 0 or key > 6:
		return false
	# A late STOP must never open a fresh offer after the server deadline.
	button = key
	return true


func poll(jam):
	if not active:
		return false
	if not jam.command.is_empty():
		clear()
		return false
	sent = generation
	waiting = true
	if button >= 0 and nonce and not jam.processing_order:
		jam.ask(CUT, nonce)
		if not jam.command.is_empty():
			jam.command[1] = button
			button = -1
			nonce = 0
	return true


func receive(data):
	waiting = false
	if generation != sent or not active:
		return true
	var ticket = data.decode_u32(8)
	if not ticket:
		clear()
		return true
	var card = data.slice(28, 36)
	if (
		card[0] > 39
		or card[1] not in WISHES
		or (card[2] and not full(card[2]))
		or card[3] > 9
		or card.decode_u16(4) > 300
		or card[6] > 15
	):
		return false
	# A trade may complete on a partner's turn. Never apply a locally
	# queued WRAP to the different bouquet that just arrived.
	if nonce and ticket != nonce:
		button = -1
	var swapped = trades != card[7]
	trades = card[7]
	nonce = ticket
	held = card[0]
	order = card[1]
	saved = card[2]
	cooldown = card.decode_u16(4)
	seconds = card[6]
	if card[3] or swapped:
		reply = 7 if swapped else card[3]
		receipt += 1
	return true
