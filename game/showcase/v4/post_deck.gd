extends RefCounted
## The clerk at the window files each envelope. Everyone else can slide
## a numbered token over a box. Reading or pointing never sorts local mail.
const Glass = preload("res://showcase/v4/post_glass.gd")
var _letters
var _state = {}
var _role = 0
var _cursor = 0
var _clock = 0.
var _refresh = 0.
var _short = 0.
var _pad = false
var _last_join = false
var _hands = 1
var _watch = false


func clear():
	_state = {}
	_cursor = 0
	_role = 0
	_clock = 0.
	_refresh = 0.
	_short = 0.
	_last_join = false
	_watch = false


func step_up(using_pad):
	clear()
	_pad = using_pad


func sorting():
	return not _state.is_empty() and _state.phase == 3


func paint(machine):
	Glass.paint(machine, _state, _role, _cursor, _clock)


func detach(machine):
	if machine.club_face != self:
		return
	machine.game = null
	machine.bins = []
	machine.dial = 0
	machine.correct = false
	machine.reset(machine.phase == machine.READY)
	clear()


func _attach(machine):
	if not _letters:
		var mail = machine.Games[4].new()
		if not mail.load_deck():
			return false
		mail.gone.clear()
		_letters = mail
	# The brass slots follow the same directory as the local machine.
	# Never call begin(), start() or file_into() for a shared round.
	machine.game = _letters
	machine.bins = _letters.units()
	machine.bins.append(_letters.DEAD)
	machine.club_face = self
	return true


func update(link, machine, seated, delta):
	_clock += delta
	_refresh -= delta
	_short = maxf(0., _short - delta)
	_hands = machine.hotseat.count
	if not link or (not seated and (not link.facing or link.state.is_empty())):
		detach(machine)
		return
	var fresh = machine.club_face != self
	if fresh and not _attach(machine):
		return
	_last_join = link.active()
	if (not fresh and _refresh > 0. and _cursor == link.cursor
			and _state == link.state and _role == link.role):
		return
	var old_count = _state.get("sent", -1)
	var old_mark = _state.get("mark", 0)
	_state = link.state
	_role = link.role
	_cursor = link.cursor
	machine.dial = _state.cursor if sorting() else 0
	if sorting() and _state.mark and (old_count != _state.sent or not old_mark):
		machine.correct = _state.mark == 1
		machine.stroke = .44
		# Let the original drive run the postmaster's head and stamp once.
		# READY/CARD keep the solo clock and local prize hook off.
		machine.set_process(true)
	_refresh = 1. / 24. if seated or link.active() else .1
	machine.view.render_target_update_mode = SubViewport.UPDATE_ONCE
	machine.queue_redraw()


func guide(link, price):
	var back = "B   Back" if _pad else "Esc   Back"
	if not link or not link.active():
		if _short > 0.:
			return "You need 1¢ to play here.    " + back
		var local = ("A" if _pad else "Enter") + "   Local" + (" 1¢" if price else "")
		local += "   ↑↓   %dP" % _hands
		if not link:
			return local + "   ·   " + back
		var join = link.billing(_pad)
		if link.display and link.display != "Partner wanted":
			join = "Game in play"
		return (link.note if link.note else join) + (
			"    Y   Watch" if _pad else "    F10   Watch"
		) + "   ·   " + local
	var watching = _watch
	var key = ("Y" if watching else "X") if _pad else ("F10" if watching else "F9")
	var action = "Joining…"
	if link.phase in [1, 2]:
		action = link.lobby() + "   ·   Take turns. Help each other."
	elif link.phase == 3:
		var turn = "Player %d" % (link.state.seat + 1)
		if link.state.mark:
			action = "Right box!" if link.state.mark == 1 else "See the green box."
		elif watching:
			action = "Watching   ·   " + turn + " sends"
		elif link.my_turn():
			action = "Your turn!   " + (
				"D-pad   Pick    A   Send" if _pad else "Arrows   Pick    Enter / click   Send"
			)
		else:
			action = "Help " + turn + "   ·   " + (
				"D-pad   Point" if _pad else "Arrows or click   Point"
			)
	elif link.phase in [4, 5]:
		action = "Mail sent!    %d / 8 right" % link.state.right
	elif link.phase == 7:
		action = "Round ended"
	return action + "   ·   " + key + "   Leave   ·   " + back


func handle(counter, machine, event, pos):
	var link = counter.club_post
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
		if not link.active():
			_watch = watch
			link.join(watch)
		elif _watch == watch:
			link.leave()
			clear()
		return
	var accept = key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] or button == JOY_BUTTON_A
	var direction = Vector2i.ZERO
	if key in [KEY_LEFT, KEY_A] or button == JOY_BUTTON_DPAD_LEFT:
		direction.x = -1
	if key in [KEY_RIGHT, KEY_D] or button == JOY_BUTTON_DPAD_RIGHT:
		direction.x = 1
	if key in [KEY_UP, KEY_W] or button == JOY_BUTTON_DPAD_UP:
		direction.y = -1
	if key in [KEY_DOWN, KEY_S] or button == JOY_BUTTON_DPAD_DOWN:
		direction.y = 1
	if link and link.active():
		if link.can_point():
			_point(counter, link, direction, click, accept, pos)
	elif not _last_join:
		_local(counter, machine, link, direction.y, accept or click)


func _point(counter, link, direction, click, accept, pos):
	if direction != Vector2i.ZERO:
		link.point(posmod(link.cursor + direction.x + direction.y * 5, 25))
		counter.controls.steer(Vector2(direction))
	if click:
		var index = Glass.cell(pos)
		if index < 0:
			return
		link.point(index)
		counter.controls.steer(pos - Vector2(360, 255))
	if accept or click:
		if not link.my_turn():
			link.point(link.cursor)
			counter.controls.tap()
		elif link.send_letter():
			counter.controls.tap()


func _local(counter, machine, link, vertical, start):
	if vertical:
		_hands = 1 + posmod(machine.hotseat.count - 1 - vertical, 4)
		machine.hotseat.reset(_hands)
		return
	if start and (not link or not link.note):
		if counter.solo_credit.is_valid() and not counter.solo_credit.call():
			_short = 2.
			return
		detach(machine)
		counter.post_solo = true
		counter.controls.tap()
		machine.begin()
