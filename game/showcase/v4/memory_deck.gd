extends RefCounted
## A shared reel for the Gilded Moth. Local cartridges keep their own
## scores, player count, print history and one-credit retry rules.
const Glass = preload("res://showcase/v4/memory_glass.gd")
const LOCAL = ["Maze", "Puzzle", "Pairs"]
var _state = {}
var _cursor = 0
var _role = 0
var _clock = 0.
var _refresh = 0.
var _watch = false
var _pad = false
var _print = -1
var _photo
var _choice = 0
var _hands = 1
var _short = 0.
var _last_join = false


func clear():
	_state = {}
	_clock = 0.
	_refresh = 0.
	_print = -1
	_photo = null
	_short = 0.
	_last_join = false


func step_up(using_pad):
	clear()
	_pad = using_pad


func paint(machine):
	Glass.paint(machine, _state, _role, _cursor, _clock, _photo)


func detach(machine):
	if machine.club_face == self:
		machine.club_face = null
		machine.view.render_target_update_mode = SubViewport.UPDATE_ONCE
		machine.queue_redraw()


func update(link, machine, seated, delta):
	_clock += delta
	_refresh -= delta
	_short = maxf(0., _short - delta)
	_choice = machine.choice
	_hands = machine.hotseat.count
	if not seated and (not link or not link.facing or link.state.is_empty()):
		detach(machine)
		return
	if not link:
		_last_join = false
		detach(machine)
		return
	var fresh = machine.club_face != self
	if fresh:
		machine.club_face = self
	_last_join = link.active()
	if (not fresh and _refresh > 0. and _cursor == link.cursor
			and _state == link.state and _role == link.role):
		return
	_state = link.state
	_role = link.role
	_cursor = link.cursor
	if not _state.is_empty() and _print != _state.print_id:
		_print = _state.print_id
		var name = machine.PRINTS[_print]
		_photo = load("res://assets/ui/newspaper/pictures/f_" + name + ".webp")
	_refresh = 1. / 24. if seated or link.active() else .1
	machine.view.render_target_update_mode = SubViewport.UPDATE_ONCE
	machine.queue_redraw()


func guide(link, price):
	var back = "B   Back" if _pad else "Esc   Back"
	if not link or not link.active():
		if _short > 0.:
			return "You need 1¢ to play here.    " + back
		var local = ("RB   Pick    A" if _pad else "Q/E   Pick    Enter") + "   " + LOCAL[_choice]
		if price:
			local += " 1¢"
		local += "    ↑↓   %dP" % _hands
		if not link:
			return local + "   ·   " + back
		var join = link.billing(_pad)
		if link.display and link.display != "Partner wanted":
			join = "Game in play"
		if link.note:
			join = link.note
		return join + ("    Y   Watch" if _pad else "    F10   Watch") + "   ·   " + local
	var key = ("Y" if _watch else "X") if _pad else ("F10" if _watch else "F9")
	var action = "Joining…"
	if link.phase in [1, 2]:
		action = link.lobby() + "   ·   Take turns. Flip one card each."
	elif link.phase == 3:
		var table = link.state
		if table.second >= 0:
			action = "A pair!" if table.mask & (1 << table.first) else "Remember these two!"
		elif link.my_turn():
			var cue = "D-pad   Pick    A   Flip" if _pad else "Arrows   Pick    Enter   Flip"
			action = "Your turn!   " + cue
		else:
			action = "Player %d   ·   %ds" % [table.seat + 1, link.seconds]
			if _watch:
				action = "Watching   ·   " + action
		action += "   ·   %d / 8 pairs" % table.matched
	elif link.phase == 4:
		action = "All eight pairs!    %d tries" % link.state.tries
	elif link.phase == 5:
		action = "Out of turns!"
	elif link.phase == 7:
		action = "Round ended"
	return action + "    ·    " + key + "   Leave    ·    " + back


func handle(counter, machine, event, pos):
	var link = counter.club_memory
	if not event.is_pressed() or event.is_echo():
		return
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
		if link.active():
			if _watch == watch:
				link.leave()
				clear()
		else:
			_watch = watch
			link.join(watch)
		return
	var accept = key in [KEY_ENTER, KEY_SPACE] or button == JOY_BUTTON_A
	if link and link.active():
		if link.my_turn():
			_point(counter, link, key, button, click, accept, pos)
		return
	if not _last_join:
		_local(counter, machine, link, key, button, accept or click)


func _local(counter, machine, link, key, button, start):
	if key in [KEY_UP, KEY_DOWN] or button in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		var step = -1 if key == KEY_DOWN or button == JOY_BUTTON_DPAD_DOWN else 1
		_hands = 1 + posmod(machine.hotseat.count - 1 + step, 4)
		machine.hotseat.reset(_hands)
		return
	if key in [KEY_Q, KEY_E] or button == JOY_BUTTON_RIGHT_SHOULDER:
		machine.choice = posmod(machine.choice + (-1 if key == KEY_Q else 1), 3)
		_choice = machine.choice
		_short = 0.
		return
	if start and (not link or not link.note):
		if counter.solo_credit.is_valid() and not counter.solo_credit.call():
			_short = 2.
			return
		detach(machine)
		clear()
		counter.memory_solo = true
		counter.controls.tap()
		machine.begin()


func _point(counter, link, key, button, click, accept, pos):
	var direction = Vector2i.ZERO
	if key in [KEY_LEFT, KEY_A] or button == JOY_BUTTON_DPAD_LEFT:
		direction.x = -1
	if key in [KEY_RIGHT, KEY_D] or button == JOY_BUTTON_DPAD_RIGHT:
		direction.x = 1
	if key in [KEY_UP, KEY_W] or button == JOY_BUTTON_DPAD_UP:
		direction.y = -1
	if key in [KEY_DOWN, KEY_S] or button == JOY_BUTTON_DPAD_DOWN:
		direction.y = 1
	if direction != Vector2i.ZERO:
		var x = posmod(link.cursor % 4 + direction.x, 4)
		var y = posmod(floori(link.cursor / 4.) + direction.y, 4)
		link.point(y * 4 + x)
		counter.controls.steer(Vector2(direction))
	if click:
		var index = Glass.cell(pos)
		if index < 0:
			return
		link.point(index)
		counter.controls.steer(pos - Vector2(360, 255))
	if (click or accept) and link.flip():
		counter.controls.tap()
