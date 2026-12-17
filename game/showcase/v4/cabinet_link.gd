extends RefCounted
## Two to four controls, one round and a public view from the aisle.
## A watcher never inherits an empty control when a partner leaves.
enum { IDLE, JOIN, WATCH, POLL, UP, RIGHT, DOWN, LEFT, PULSE, LEAVE, LOOK }
const DIAL = 1 << 18
const SEATS = [1, 2, 4, 5] # 3 is the old spectator channel.
var team = 2
var filled = 0
var requested = 2
var _open_house = false
var action_code
var machine_name = ""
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
var _prize_checked = false


func active():
	return _intent != IDLE


func report(words):
	note = words
	_show_until = Time.get_ticks_msec() + 2600


func pick(key, button):
	if active():
		return false
	if button == JOY_BUTTON_LEFT_SHOULDER or key == KEY_TAB:
		requested = 2 if requested == 4 else requested + 1
		return true
	return false


func billing(pad):
	var call = "X" if pad else "F9"
	if display == "Partner wanted":
		return "%s   Join free   %d/%d" % [call, filled, team]
	return "%s   Team of %d free   ·   %s   Team size" % [call, requested, "LB" if pad else "Tab"]


func lobby():
	if _open_house and filled >= 2 and phase == 1:
		return "%d/%d   ·   Start in %ds" % [filled, team, seconds]
	return "%d/%d players   ·   %ds" % [filled, team, seconds]


func join(watch):
	if active():
		return
	if not _can_play:
		report("Finish your other game first")
		return
	var offer = JOIN if display == "Partner wanted" else [JOIN, 11, 12][requested - 2]
	_clear_window()
	_intent = WATCH if watch else offer
	note = ""
	_sequence = 0


func leave():
	# Even a pending first reply may have opened a board. A single regular
	# packet retires that session before any new request can be sent.
	_needs_reset = _needs_reset or active()
	_visit += 1
	_prize_checked = false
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
	_open_house = jam.open_house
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
		report("Game over")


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


func _attendance(data):
	var index = 11 if action_code == 39 else (7 if action_code == 46 else 8)
	var group = data[index] >> 4
	if group not in [0, 4, 5, 6, 7, 8, 9, 10, 11, 12]:
		return false
	team = 4 if group >= 8 else (3 if group else 2)
	filled = group - (team - 2) * 4 if group else (1 if data[4] == 1 else 2)
	data[index] &= 15
	return data[5] in [0, 3] or data[5] in SEATS.slice(0, team)


func receive(data):
	waiting = false
	if not _attendance(data):
		return false
	if _asked:
		_asked = false
		return _aisle(data)
	if _visit != _sent_visit or not active():
		return true
	var host_id = data.decode_u32(0)
	if not host_id:
		var message = "No game to watch" if _intent == WATCH else "Game full"
		var was_playing = generation != 0
		var complete = phase >= 4
		leave()
		if not complete:
			report("Your partner left" if was_playing else message)
		return true
	if (
		(generation and generation != host_id) or (role and role != data[5])
		or data[4] < phase or not data[5] or (_intent == WATCH) != (data[5] == 3)
	):
		return false
	return _read_round(data)


# The club's paid flag is for its penny ledger. Tickets stay on this device.
# A link has one generation per visit. Leave clears it and rejects late replies.
func claim_tickets(award: Callable):
	if (
		_prize_checked or not active() or not _can_play or phase != 4
		or not generation or role not in SEATS or not award.is_valid()
	):
		return
	_prize_checked = true
	var amount = _ticket_count()
	if amount > 0:
		award.call(machine_name, amount)


func _ticket_count():
	return 0


func _clear_board():
	pass


func _clear_window():
	display = ""


func _aisle(_data):
	return false


func _read_round(_data):
	return false
