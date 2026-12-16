extends RefCounted
## Two controls, one round and a public view from the aisle.
## A watcher never inherits an empty control when a partner leaves.
enum { IDLE, JOIN, WATCH, POLL, UP, RIGHT, DOWN, LEFT, PULSE, LEAVE, LOOK }
const DIAL = 1 << 18
var action_code
var waiting = false
var generation = 0
var phase = 0
var role = 0
var seconds = 0
var paid = 0
var audience = 0
var tick = 0
var note = ""
var at_glass = false
var facing = false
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
	_clear_window()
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
	paid = 0
	audience = 0
	seconds = 0
	tick = 0
	note = ""
	_clear_board()
	_queue.clear()


func reset():
	leave()
	at_glass = false
	facing = false
	_clear_window()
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
		_clear_window()
	if active() and not _can_play:
		leave()
		report("Shift ended")


func request(packet, command):
	if _needs_reset:
		_needs_reset = false
		return
	_asked = _looking and not active()
	if _asked:
		command[0] = action_code
		command[1] = LOOK
		packet.encode_u32(0, DIAL)
		waiting = true
		return
	if not active() or not _can_play:
		return
	packet.encode_u32(0, DIAL)
	command[0] = action_code
	command[1] = POLL if generation else _intent
	command.encode_u32(2, generation)
	if generation and _queue:
		command[1] = _queue.pop_front()
		_sequence += 1
		command.encode_u32(6, _sequence)
	_sent_visit = _visit
	waiting = true


func receive(data):
	waiting = false
	if _asked:
		_asked = false
		return _aisle(data)
	if _visit != _sent_visit or not active():
		return true
	var host_id = data.decode_u32(0)
	if not host_id:
		var message = "No game to watch" if _intent == WATCH else "No free controls"
		var was_playing = generation != 0
		var complete = phase >= 4
		leave()
		if not complete:
			report("Partner left the cabinet" if was_playing else message)
		return true
	if (
		(generation and generation != host_id) or (role and role != data[5])
		or data[4] < phase or data[5] not in [1, 2, 3] or (_intent == WATCH) != (data[5] == 3)
	):
		return false
	return _read_round(data)


func _clear_board():
	pass


func _clear_window():
	display = ""


func _aisle(_data):
	return false


func _read_round(_data):
	return false
