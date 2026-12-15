extends "res://showcase/v4/doubles.gd"
## The public table is simulated by the club. Both cues use the receiving
## half of doubles, with turn 1 always meaning this player's shot.
const BYTES = 90
var selected = 0
var choices = []
var last_selected = 0
var sender = 0
var opponent = 0
var game_id = 0
var playing = []
var view_only = false
var aiming = 0


func cancel():
	super.cancel()
	opponent = 0
	view_only = false


func detach():
	super.detach()
	playing.clear()
	sender = 0
	game_id = 0
	selected = 0
	choices.clear()
	last_selected = 0


func toggle():
	if invitation:
		cancel()
		return
	if playing.is_empty() and not selected and not sender:
		return
	super.toggle()
	if invitation:
		view_only = not playing.is_empty()
		opponent = 0 if view_only else (sender if sender else selected)
		pool.refresh_input_hint(pool.pad)


func caption():
	var key = "X" if pool.pad else "F9"
	if not invitation:
		if playing.size():
			return "%s   Watch seats %d and %d" % [key, playing[0], playing[1]]
		if sender:
			return "%s   Accept doubles with seat %d" % [key, sender]
		if selected:
			return (
				"%s   Invite seat %d to doubles   •   %s   Change seat"
				% [key, selected, "Y" if pool.pad else "Tab"]
			)
		return "Bring a neighbour to the table"
	if not active:
		return "Waiting for seat %d   •   %s   Cancel" % [opponent, key]
	if view_only or watching() and pool.count < 4:
		var status = "Seat %d at the cue" % aiming
		if frozen:
			status = "Table paused"
		elif pool.rolling:
			status = "Balls in motion"
		elif pool.count == 4:
			status = "Rack cleared!"
		return (
			"Seats %d and %d   •   %d / 4 pocketed   •   %d strokes\n%s   /   %s   Leave"
			% [playing[0], playing[1], pool.count, shots, status, key]
		)
	return super.caption()


func wire():
	var out = PackedByteArray()
	out.resize(25)
	if not invitation or not is_instance_valid(pool) or view_only:
		return out
	out.encode_u32(0, invitation)
	out.encode_u32(4, opponent)
	out.encode_u32(8, game_id if active else 0)
	out.encode_u32(12, shots)
	out.encode_float(16, wrapf(pool.bearing, -PI, PI))
	out.encode_float(20, pool.power)
	out[24] = 2 if pending else int(pool.drawing)
	return out


func cycle_target():
	if not invitation and choices.size():
		selected = choices[(choices.find(selected) + 1) % choices.size()]
		pool.refresh_input_hint(pool.pad)


func update_selection(club, number):
	choices.clear()
	if not is_instance_valid(pool):
		return
	var centre = pool._point(Vector2.ZERO)
	for id in club.roster:
		var row = club.roster[id]
		if (
			id != club.seat
			and row[0] == "bar"
			and row[1].distance_to(centre) <= 4.
			and not club.muted.has(id)
		):
			choices.append(id)
	choices.sort()
	if number != last_selected and number in choices:
		selected = number
	last_selected = number
	if selected not in choices:
		selected = choices[0] if choices.size() else 0
	if invitation and opponent and (club.muted.has(opponent) or not club.roster.has(opponent)):
		cancel()


func read(data, number, muted):
	if not is_instance_valid(pool):
		return true
	var current = data.decode_u32(0)
	var first = data.decode_u32(4)
	var second = data.decode_u32(8)
	var echo = data.decode_u32(12)
	if muted.has(first) or muted.has(second):
		current = 0
		first = 0
	sender = first if not current else 0
	if (active or view_only) and current != game_id:
		cancel()
	game_id = current
	playing = [first, second] if current else []
	if not pool.held or pool.versus:
		return true
	if not invitation:
		pool.refresh_input_hint(pool.pad)
		return true
	if not current:
		return true
	if not view_only:
		if number not in playing or opponent not in playing:
			cancel()
			return true
		if echo != invitation:
			return true
	if data[20] > 1 or data[29] > 7:
		return false
	aiming = playing[data[20]]
	var flags = data[29]
	var d = PackedFloat32Array(
		[
			1,
			1,
			data.decode_u32(16),
			data.decode_float(21),
			data.decode_float(25),
			int(bool(flags & 2)),
			flags & 1,
			int(not view_only and number == aiming)
		]
	)
	d.append_array(data.slice(30).to_float32_array())
	if not valid(d, false):
		return false
	if not active:
		active = true
		pool._rack()
	frozen = bool(flags & 4)
	if frozen and pool.drawing:
		pool.drawing = false
		pool.power = 0.
	mirror(d)
	return true
