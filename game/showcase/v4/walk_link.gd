extends RefCounted
## The club keeps the stamps and plays the shared animation. Only the local
## visitor can move a camera, select directions or unlock a costume by touch.
const BYTES = 44
const OP = 42
const Device = preload("res://showcase/input_device.gd")
var state = {"cases": 0, "visits": 0, "minute": 0., "echo": [-1., -1., -1., -1., -1., -1.]}
var slots = [0, 0, 0, 0]
var waiting = false
var request_seat = 0
var using_pad = false
var _pending_cases = 0
var _pending_seat = 0
var _denied = 0
var _asked_at = 0
var _confirmed = 0
var _last = -1
var _open = false


func clear():
	request_seat = 0
	slots.fill(0)
	state.echo.fill(-1.)
	_confirmed = 0
	_last = -1


func available(jam):
	return (
		_open and jam.net and jam.seat and state.cases and not jam.resting
		and not jam.phone.target and not jam.phone.reviewing and not jam.tuned
		and not jam.paper.at_glass and not jam.wyrm.at_glass and not jam.studio.active
		and not jam.workshop and not jam.post.booth and not jam.post.audience
	)


func locate(city, place, paused):
	state.cases = city.personal
	state.visits &= (1 << state.cases) - 1
	_open = (
		state.cases > 0 and place in ["street", "arcade"] and not paused
		and not city.bill.menu and not city.bill.tucked() and not city.negative.visible
	)
	if not _open:
		clear()


func request(jam, packet, command):
	# pack_rows uses 1 as the local seat placeholder. On ordinary arcade
	# poses it is still present in the word reserved for the receiver dial.
	var dial = packet.decode_u32(0)
	if (
		not available(jam) or dial not in [0, 1, jam.BOWER]
		or jam.where not in ["street", "arcade"] or command[0] != 0
	):
		return
	if dial == 1:
		packet.encode_u32(0, 0)
	command[0] = OP
	_pending_cases = state.cases
	_pending_seat = request_seat
	command[1] = _pending_cases
	command[2] = _pending_seat
	waiting = true


func receive(data):
	waiting = false
	if (
		data.size() != BYTES or data[0] >= (1 << _pending_cases)
		or data[1] > 1 or data[2] or data[3]
	):
		return false
	var times = []
	var seats = []
	for i in 6:
		var elapsed = data.decode_float(4 + i * 4)
		if not is_finite(elapsed) or elapsed < -1. or elapsed > 86401.:
			return false
		times.append(elapsed)
	for i in 4:
		var occupant = data.decode_u32(28 + 4 * i)
		if occupant and seats.has(occupant):
			return false
		seats.append(occupant)
	if _open and state.cases == _pending_cases:
		state.visits |= data[0]
		state.echo = times
		slots = seats
		_confirmed = _pending_seat
		_last = Time.get_ticks_msec()
		if data[1] and _pending_seat and request_seat == _pending_seat:
			request_seat = 0
			_denied = _last + 2200
	return true


func bench_of(number, memorial, position):
	var index = slots.find(number)
	if index < 0 or memorial.roots.is_empty():
		return -1
	var bench = 3 + (index >> 1)
	if state.cases <= bench or position.distance_to(memorial.sitting_at(bench, index % 2)) > .45:
		return -1
	return bench


func action(event, bill, club):
	var pad = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_RIGHT_SHOULDER
	var key = event is InputEventKey and (event.keycode == KEY_O or event.physical_keycode == KEY_O)
	if not (pad or key) or not event.is_pressed() or event.is_echo():
		return false
	var city = bill.demo
	if (
		not available(club) or bill.menu or bill.tucked() or club.shelf or club.direction
		or city.cinema.gameplay_binding(event) or not bill.party.clear_view(city)
	):
		return false
	using_pad = pad
	Device.observe(event)
	var walk = city.memorial
	_denied = 0
	if walk.seated >= 0 or request_seat:
		request_seat = 0
		walk.stand(city)
	elif walk.nearest in [3, 4]:
		var front = walk.roots[walk.nearest].to_local(city.player.global_position).z
		if front >= .21 and city.player.is_physics_processing():
			_confirmed = 0
			request_seat = walk.nearest
			_asked_at = Time.get_ticks_msec()
	else:
		walk.touring = not walk.touring
	bill.consult = 5.
	return true


func update(city, jam):
	var walk = city.memorial
	var now = Time.get_ticks_msec()
	if not available(jam) or (_last >= 0 and now - _last > 1250):
		clear()
	if walk.roots.is_empty() and state.cases and jam.seat and _open:
		walk.mount(city)
	if walk.seated >= 0 and (
		not request_seat or bench_of(jam.seat, walk, city.player.global_position) != walk.seated
	):
		walk.stand(city)
	state.minute = jam.minute
	walk.update(city, jam.here if jam.seat else [], self)
	if not available(jam):
		walk.hint = ""
		return
	var here = walk.nearest
	if here >= 0 and (state.visits & (1 << here)):
		city.book.award(14 + here)
	if request_seat and walk.seated < 0:
		var index = slots.find(jam.seat)
		if here != request_seat or now - _asked_at > 1500:
			request_seat = 0
		elif index >= 0 and 3 + (index >> 1) == here and _confirmed == here:
			walk.sit(city, index % 2)
	var key = "RB" if using_pad else "O"
	walk.hint = walk.hint.replace("F8", key)
	if here in [3, 4] and now < _denied:
		walk.hint = "Both places taken   •   Try again in a moment"


func guiding(city, jam):
	var walk = city.memorial
	return (
		available(jam) and (walk.touring or walk.nearest >= 0)
		and not city.bill.cues.pinned and not jam.shelf and not jam.editing
		and not jam.direction and not jam.offer and not jam.billiards.sender
		and not jam.pattern and not jam.message and not jam.desk.state
		and not (jam.edition and jam.paper_until > jam.age)
		and not (jam.notice and jam.age < jam.until_time)
	)


func prompt(city, jam):
	if not available(jam) or jam.shelf or jam.direction or jam.editing or jam.offer:
		return ""
	var walk = city.memorial
	if walk.hint:
		return walk.hint
	if city.bill.cues.pinned or city.bill.consult > 0.:
		return "%s   Orison walk   •   %d of %d found" % [
			"RB" if using_pad else "O", walk.count, state.cases
		]
	return ""
