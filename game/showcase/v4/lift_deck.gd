extends RefCounted
## A shared call board for the original brass lift. The club drives the car
## and the landing figures. Only a local credit starts the solo clock.
const Glass = preload("res://showcase/v4/lift_glass.gd")
var _state = {}
var _role = 0
var _cursor = -1
var _clock = 0.
var _refresh = 0.
var _short = 0.
var _pad = false
var _hands = 1
var _watch = false
var _last_join = false


func clear():
	_state = {}
	_role = 0
	_cursor = -1
	_clock = 0.
	_refresh = 0.
	_short = 0.
	_watch = false
	_last_join = false


func step_up(using_pad):
	clear()
	_pad = using_pad


func running():
	return not _state.is_empty() and _state.phase == 3


func paint(machine):
	Glass.paint(machine, _state, _role, _cursor, _clock)


func detach(machine):
	if machine.club_face == self:
		machine.dial = 1
		machine.reset(machine.phase == machine.READY)
		clear()


func _drive(machine):
	var car = machine.game
	car.waiting.clear()
	car.aboard.clear()
	car.at = Glass.preview_level(_clock) if _state.get("phase", 0) < 3 else _state.at
	machine.dial = clampi(roundi(car.at), 0, 7)
	if running():
		for rider in _state.riders:
			if rider.aboard:
				car.aboard.append(rider)
			else:
				car.waiting.append(rider)
		car.delivered = _state.delivered
		car.gave_up = _state.gave_up
		car.target = machine.dial if not _state.stops else _state.stops[0]
		car.door = car.Door.OPEN if _state.doors else car.Door.SHUT
		machine.dial = _cursor if _cursor >= 0 and _role in Glass.SEATS else car.target
	# Same linkage, no Otis.tick(), no local ticket hook.
	machine._drive(0.)


func update(link, machine, seated, delta):
	_clock += delta
	_refresh -= delta
	_short = maxf(0., _short - delta)
	_hands = machine.hotseat.count
	if not link or (not seated and not link.facing):
		_last_join = false
		detach(machine)
		return
	var fresh = machine.club_face != self
	if fresh:
		machine.game = machine.Games[3].new()
		machine.club_face = self
	_last_join = link.active()
	if (not fresh and _refresh > 0. and _cursor == link.cursor
			and _state == link.state and _role == link.role):
		return
	_state = link.state
	_role = link.role
	_cursor = link.cursor
	_drive(machine)
	_refresh = 1. / 12. if seated else .15
	machine.view.render_target_update_mode = SubViewport.UPDATE_ONCE
	machine.queue_redraw()


func guide(link, price):
	var back = "B   Back" if _pad else "Esc   Back"
	if not link or not link.active():
		if _short > 0.:
			return "You need 1¢ to play here.    " + back
		var local = ("A" if _pad else "Enter") + "   Local" + (" 1¢" if price else "")
		local += "    ↑↓   %dP" % _hands
		if not link:
			return local + "   ·   " + back
		var join = link.billing(_pad)
		if link.display and link.display != "Partner wanted":
			join = "Game in play"
		return (link.note if link.note else join) + (
			"    Y   Watch" if _pad else "    F10   Watch"
		) + "   ·   " + local
	var key = ("Y" if _watch else "X") if _pad else ("F10" if _watch else "F9")
	var action = "Joining…"
	if link.phase in [1, 2]:
		action = link.lobby() + "   ·   Pick up riders. Take them home."
	elif link.phase == 3:
		if _watch:
			action = "Watching   ·   %d rides" % link.state.delivered
		elif link.can_send(link.cursor):
			action = "↑↓   Pick a light    " + ("A" if _pad else "Enter or click") + "   Send"
		else:
			action = "Wait for your light."
	elif link.phase in [4, 5]:
		action = "Time’s up!   %d rides" % link.state.delivered
	elif link.phase == 7:
		action = "Round ended"
	return action + "   ·   " + key + "   Leave   ·   " + back


func handle(counter, machine, event, pos):
	if not event.is_pressed() or event.is_echo():
		return
	var link = counter.club_lift
	var key = 0
	var button = -1
	var click = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if event is InputEventKey:
		key = event.physical_keycode if event.physical_keycode else event.keycode
	elif event is InputEventJoypadButton:
		button = event.button_index
	elif not click or not Rect2(0, 0, 720, 510).has_point(pos):
		return
	_pad = button >= 0
	if link and link.pick(key, button):
		return
	var watch = key == KEY_F10 or button == JOY_BUTTON_Y
	if link and (watch or key == KEY_F9 or button == JOY_BUTTON_X):
		if not link.active():
			_watch = watch
			link.join(watch)
		elif _watch == watch:
			link.leave()
			clear()
		return
	var accept = key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] or button == JOY_BUTTON_A
	var step = 0
	if key in [KEY_UP, KEY_W] or button == JOY_BUTTON_DPAD_UP:
		step = 1
	elif key in [KEY_DOWN, KEY_S] or button == JOY_BUTTON_DPAD_DOWN:
		step = -1
	if link and link.active():
		if link.phase == 3 and link.role in Glass.SEATS:
			_call_floor(counter.controls, link, step, accept, click, pos)
	elif not _last_join:
		_local(counter, machine, link, step, accept or click)


func _call_floor(controls, link, step, accept, click, pos):
	if step:
		for i in range(1, 9):
			var next = posmod(link.cursor + step * i, 8)
			if link.can_send(next):
				link.cursor = next
				controls.steer(Vector2(0, -step))
				break
	elif accept or click:
		var landing = Glass.cell(pos) if click else link.cursor
		if landing >= 0 and link.send_floor(landing):
			if click:
				controls.steer(pos - Vector2(360, 255))
			controls.tap()


func _local(counter, machine, link, step, start):
	if step:
		_hands = 1 + posmod(machine.hotseat.count - 1 + step, 4)
		machine.hotseat.reset(_hands)
	elif start and (not link or not link.note):
		if counter.solo_credit.is_valid() and not counter.solo_credit.call():
			_short = 2.
			return
		detach(machine)
		counter.lift_solo = true
		counter.controls.tap()
		machine.begin()
