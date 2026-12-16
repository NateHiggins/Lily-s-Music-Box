extends RefCounted
## One outstanding answer per dial ticket. A late reply still settles the
## wallet in the main snapshot, but cannot relight a desk we left behind.
const DIAL = 1 << 21
const ANSWER = 34
var active = false
var waiting = false
var generation = 0
var sent = 0
var ticket = 0
var notes = []
var progress = 0
var reply = 0
var receipt = 0
var cooldown = 0
var air = 0.
var tune = 0
var button = -1


func update(place, pos, paused, tuned):
	var near = (
		not paused
		and not tuned
		and place == "overlook"
		and pos.x >= 152.84
		and pos.x <= 155.9
		and absf(pos.z - 129.) <= 2.56
		and pos.y >= 16.41
		and pos.y <= 17.12
	)
	if near == active:
		return
	active = near
	generation += 1
	reset()


func reset():
	button = -1
	ticket = 0
	progress = 0
	notes.clear()
	reply = 0
	cooldown = 0
	tune = 0
	air = 0.


func strike(key):
	if not active or not ticket or button >= 0 or key < 0 or key > 4:
		return false
	if (key == 4) != (progress == 4):
		return false
	button = key
	return true


func poll(jam):
	if not active:
		return false
	if not jam.command.is_empty():
		# Let the normal household dial handle any competing transaction.
		reset()
		return false
	waiting = true
	sent = generation
	if button >= 0 and ticket and not jam.processing_order:
		jam.ask(ANSWER, ticket)
		if not jam.command.is_empty():
			jam.command[1] = button
			button = -1
			ticket = 0
	return true


func receive(data):
	waiting = false
	if generation != sent or not active:
		return true
	var nonce = data.decode_u32(8)
	var line = data.slice(28, 60)
	var start = line.decode_double(8)
	var melody = line.decode_u32(16)
	if line[4] > 4 or line[5] > 6 or not is_finite(start) or start < 0. or melody > 0xffffff:
		return false
	for i in 4:
		if line[i] > 3 or (melody and ((melody >> (6 * i)) & 63) not in [1, 3, 5, 7]):
			return false
	if line[5]:
		reply = int(line[5])
		receipt += 1
	if not nonce:
		reset()
		return true
	ticket = nonce
	notes = Array(line.slice(0, 4))
	progress = int(line[4])
	cooldown = line.decode_u16(6)
	air = start
	tune = melody
	return true
