extends RefCounted
## One authority for the actual flip tiles. Only commands travel upstream.
## A watcher never inherits an empty control when a partner leaves.
enum { IDLE, JOIN, WATCH, POLL, UP, RIGHT, DOWN, LEFT, PULSE, LEAVE, LOOK }
const BYTES = 400
const DIAL = 1 << 18
const ACTION = 39
var waiting = false
var generation = 0
var phase = 0
var role = 0
var score = 0
var slams = 0
var seconds = 0
var paid = 0
var heading = RIGHT
var audience = 0
var tick = 0
var cells = PackedByteArray()
var note = ""
var at_glass = false
var facing = false
var window = PackedByteArray()
var display = ""
var _looking = false
var _asked = false
var _show_until = 0
var _intent = IDLE
var _sequence = 0
var _queue = []
var _visit = 0
var _sent_visit = -1
var _can_play = false
var _needs_reset = false


func active():
	return _intent != IDLE


func report(words):
	note = words
	_show_until = Time.get_ticks_msec() + 2600


func join(watch):
	if active():
		return
	if not _can_play:
		report("Finish your other club activity first")
		return
	_intent = WATCH if watch else JOIN
	note = ""
	_sequence = 0


func leave():
	# Even a pending first reply may have opened a board. A single regular
	# packet retires that session before any new request can be sent.
	_needs_reset = _needs_reset or active()
	_visit += 1
	_intent = IDLE
	generation = 0
	phase = 0
	role = 0
	score = 0
	slams = 0
	paid = 0
	audience = 0
	seconds = 0
	tick = 0
	heading = RIGHT
	note = ""
	cells.clear()
	_queue.clear()


func reset():
	leave()
	at_glass = false
	facing = false
	window.clear()
	display = ""
	_looking = false
	_asked = false
	_can_play = false
	_needs_reset = false
	waiting = false


func update(jam, place, paused):
	if note and Time.get_ticks_msec() >= _show_until:
		note = ""
	_can_play = (
		at_glass and not paused and place == "arcade" and jam.seat
		and jam.net and not jam.message and not jam.direction and not jam.shelf
		and jam.command.is_empty() and not jam.processing_order
		and not jam.studio.active and not jam.workshop and not jam.concert.reserved()
		and not jam.desk.state and not jam.billiards.active
	)
	_looking = (
		facing and not active() and place == "arcade" and not paused
		and not jam.tuned and not jam.playback and not jam.offer and not jam.phone.target
		and not jam.workshop and not jam.studio.active and not jam.post.booth
		and not jam.direction and not jam.pattern and jam.command.is_empty()
	)
	if not _looking:
		window.clear()
		display = ""
	if active() and not _can_play:
		leave()
		report("Shift ended")


func act(direction, pulse):
	if phase != 3 or role == 3 or _queue.size() >= 3:
		return
	var kind = IDLE
	if role == 2 and pulse:
		kind = PULSE
	elif direction.y:
		kind = UP if direction.y < 0 else DOWN
	elif role == 1 and direction.x:
		kind = LEFT if direction.x < 0 else RIGHT
	if kind:
		_queue.append(kind)


func request(packet, command):
	if _needs_reset:
		_needs_reset = false
		return
	_asked = _looking and not active()
	if _asked:
		command[0] = ACTION
		command[1] = LOOK
		packet.encode_u32(0, DIAL)
		waiting = true
		return
	if not active() or not _can_play:
		return
	packet.encode_u32(0, DIAL)
	command[0] = ACTION
	command[1] = POLL if generation else _intent
	command.encode_u32(2, generation)
	if generation and _queue:
		command[1] = _queue.pop_front()
		_sequence += 1
		command.encode_u32(6, _sequence)
	_sent_visit = _visit
	waiting = true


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
			display = "House beaten!"
		_:
			display = "Round ended"
	return true


func receive(data):
	waiting = false
	if _asked:
		_asked = false
		return _aisle(data)
	if _visit != _sent_visit or not active():
		return true
	return _read_round(data)


func _read_round(data):
	var host_id = data.decode_u32(0)
	if not host_id:
		var message = "No game to watch" if _intent == WATCH else "No free controls"
		var was_playing = generation != 0
		var complete = phase >= 4
		leave()
		if not complete:
			report("Partner left the cabinet" if was_playing else message)
		return true
	var step = data.decode_u32(12)
	if (
		(generation and generation != host_id) or (role and role != data[5])
		or data[4] < phase or data[4] not in range(1, 8) or data[5] not in [1, 2, 3]
		or (_intent == WATCH) != (data[5] == 3) or data[9] > 1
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
