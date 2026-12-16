extends "res://showcase/encore_cabinet.gd"
## A single credit buys the whole couch a run. The club plays a separate
## free match with one seat per client and a shared, confirmed clock.
const KEYS = [
	[KEY_A, KEY_D, KEY_W, KEY_S, KEY_J, KEY_K, KEY_L],
	[KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_U, KEY_I, KEY_O],
]
const PAD = [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP,
	JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_X, JOY_BUTTON_A, JOY_BUTTON_Y]
const NAMES = ["COLIBRÍ", "JAGUAR", "SOL", "LUNA"]
const ZERO = [0, 0, 0, 0]
var bout = preload("res://showcase/relevo_match.gd").new()
var panel = preload("res://showcase/relevo_case.gd").new()
var score = preload("res://showcase/relevo_audio.gd").new()
var art = preload("res://showcase/relevo_art.gd").new()
var counter
var zoom = false
var held = ZERO.duplicate()
var _down = ZERO.duplicate()
var _edges = ZERO.duplicate()
var _slots = {}
var _axes = {}
var _remote = false
var _cursor = 0
var _mask = 0
var _time = 0.
var _fade = 0.
var _pad = false
var _card = 0.


func stage(host, cabinet, works):
	counter = host
	box = cabinet
	view = SubViewport.new()
	view.size = Vector2i(960, 540)
	view.disable_3d = true
	view.gui_disable_input = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	host.add_child(view)
	view.add_child(self)
	size = view.size
	mouse_filter = MOUSE_FILTER_IGNORE
	panel.build(works, box, view.get_texture())
	add_child(score)
	reset(false)


func reset(active: bool) -> void:
	earned_tickets = -1
	score.quiet()
	phase = READY if active else CARD
	_remote = false
	zoom = false
	_time = 0.
	_fade = 0.
	_card = 0.
	_cursor = 0
	_mask = 0
	_slots.clear()
	_axes.clear()
	held.fill(0)
	_down.fill(0)
	_edges.fill(0)
	bout.begin(15)
	_paint()


func _paint():
	queue_redraw()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw() -> void:
	if bout.s.is_empty():
		return
	var frame = bout.s.duplicate()
	if phase in [READY, CARD]:
		frame.phase = "title"
	art.paint(self, frame)


func hand_slot():
	return _cursor


func _source(event):
	if event is InputEventKey:
		var key = event.physical_keycode if event.physical_keycode else event.keycode
		return -2 if key in KEYS[1] else -1
	return event.device


func _control(event, source):
	if source < 0:
		var key = event.physical_keycode if event.physical_keycode else event.keycode
		if key in [KEY_ENTER, KEY_SPACE]:
			return 4
		return KEYS[-1 - source].find(key)
	return PAD.find(event.button_index)


func _move_stick(event):
	var id = event.device
	if not _slots.has(id) or event.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		return
	var axis = _axes.get(id, Vector2.ZERO)
	axis[event.axis] = event.axis_value
	_axes[id] = axis
	var bits = (1 if axis.x < -.38 else 2 if axis.x > .38 else 0)
	bits |= (4 if axis.y < -.38 else 8 if axis.y > .38 else 0)
	var seat = _slots[id]
	_down[seat] = (_down[seat] & 112) | bits
	if _remote:
		counter.club_relevo.buttons(_down[seat])


func _club_button(event):
	var link = counter.club_relevo
	if not link or not event.is_pressed() or (not _remote and phase != READY):
		return false
	var key = 0 if _pad else (event.physical_keycode if event.physical_keycode else event.keycode)
	var pad = event.button_index if _pad else -1
	if link.pick(key, pad):
		return true
	var watch = key == KEY_F10 or (pad == JOY_BUTTON_Y and not _remote)
	if not watch and key != KEY_F9 and pad != JOY_BUTTON_RIGHT_SHOULDER:
		return false
	if _remote:
		link.leave()
		reset(true)
	else:
		link.join(watch)
		_remote = link.active()
	return true


func _sit(id):
	var slot = _slots.size()
	if slot >= 4:
		return
	if _remote:
		if not _slots.is_empty() or counter.club_relevo.role in [0, 3]:
			return
		slot = hand_slot()
	elif phase == READY:
		if counter.solo_credit.is_valid() and not counter.solo_credit.call():
			_fade = 2.
			return
		phase = PLAY
		bout.begin(1)
		_time = 0.
	_mask |= 1 << slot
	_slots[id] = slot


func handle(event: InputEvent, _pos: Vector2) -> void:
	if event is InputEventJoypadMotion:
		_move_stick(event)
		return
	if not (event is InputEventKey or event is InputEventJoypadButton) or event.is_echo():
		return
	_pad = event is InputEventJoypadButton
	if event.is_pressed() and ((_pad and event.button_index == JOY_BUTTON_LEFT_STICK)
		or (not _pad and (event.physical_keycode == KEY_Q or event.keycode == KEY_Q))):
		zoom = not zoom
		counter._layout()
		return
	if _club_button(event) or (_remote and counter.club_relevo.phase != 3):
		return
	var id = _source(event)
	var code = _control(event, id)
	var press = event.is_pressed()
	if code < 0:
		return
	if phase == BELL and press and code == 4 and not _remote and _fade <= 0.:
		reset(true)
	if not _slots.has(id) and press and (_remote or code == 4):
		_sit(id)
	if not _slots.has(id):
		return
	var slot = _slots[id]
	var bit = 1 << code
	if press:
		_down[slot] |= bit
		_edges[slot] |= bit
	else:
		_down[slot] &= ~bit
	if _remote:
		counter.club_relevo.buttons(_down[slot])


func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and phase == PLAY:
		_edges.fill(0)
		_down.fill(0)
		_axes.clear()
		if _remote and counter.club_relevo:
			counter.club_relevo.buttons(0)


func _tick(bits, players):
	held = bits
	bout.step(bits, players)
	score.play_tick(bout.s)
	if bout.s.phase != "play":
		phase = BELL
		_fade = .9
		if not _remote:
			var cleared := int(bout.s.wave) + int(bout.s.go)
			_finish_tickets("¡Relevo!", 5 if bout.s.phase == "won" else ticket_tier(cleared, 1, 5, 10))
		if _remote:
			counter.club_relevo.finish(bout.s.phase == "won")


func _online():
	var link = counter.club_relevo
	if not link or not link.active():
		reset(true)
		return
	if link.role in link.SEATS:
		_cursor = link.SEATS.find(link.role)
	if phase == READY and link.phase >= 3 and link.players:
		bout.begin(link.players)
		phase = PLAY
	for bits in link.frames:
		if phase == PLAY:
			_tick(bits, link.players)
	if not link.frames.is_empty():
		_paint()
		link.frames.clear()
	if link.phase >= 4:
		score.quiet()


func _local(delta):
	_time += minf(.25, delta)
	while _time >= 1. / 30. and phase == PLAY:
		_time -= 1. / 30.
		var input = []
		for i in 4:
			input.append(_down[i] | _edges[i])
		_edges.fill(0)
		_tick(input, _mask)
		_paint()


func _preview(delta):
	_card += delta
	if _card < (.1 if phase == READY else .2):
		return
	_card = 0.
	if phase == CARD and (not box.is_visible_in_tree()
		or box.global_position.distance_squared_to(counter.player.global_position) > 120.):
		return
	var t = bout.s.tick
	if t > 345:
		bout.begin(15)
	for step in 3:
		bout.step([18, 22, 26, 18], 15)
	_paint()


func _process(delta: float) -> void:
	_fade = maxf(0., _fade - delta)
	if _remote:
		_online()
	elif phase == PLAY:
		_local(delta)
	if phase in [CARD, READY]:
		_preview(delta)
	if phase != CARD:
		for i in 4:
			panel.drive(i, held[i] if phase == PLAY else 0, delta)


func _club_hint(link):
	var leave = "RB" if _pad else "F9"
	if not link or not link.role:
		return "Joining…"
	var seat = "Watching" if link.role == 3 else NAMES[_cursor]
	if link.phase in [1, 2]:
		return "%s   ·   %s   ·   %s leave" % [seat, link.lobby(), leave]
	if link.phase >= 4 or phase == BELL:
		return "Final bell   ·   %s leave" % leave
	if link.role == 3:
		return "Watching   ·   %s leave" % leave
	var tip = _rescue_tip()
	return (tip if tip else seat) + "   ·   " + _moves() + "   ·   " + leave + " leave"


func _rescue_tip():
	# Help is only possible next to a downed teammate. Don't cycle prompts
	# on a timer while players try to learn the controls.
	if bout.s.mask & (bout.s.mask - 1):
		for hero in bout.s.heroes:
			if not hero.hp and bout.s.mask & (1 << hero.id):
				return "Stand close. Hold hit to help."
	return ""


func _moves():
	if _pad:
		return "Stick move   X hit   A jump   Y power   L3 zoom"
	if _slots.has(-2) and not _slots.has(-1):
		return "Arrows move   U hit   I jump   O power   Q zoom"
	return "WASD move   J hit   K jump   L power   Q zoom"


func hint() -> String:
	var link = counter.club_relevo
	if _remote:
		return _club_hint(link)
	if phase == BELL:
		return "X   Replay    B   Back" if _pad else "J   Replay    Esc   Back"
	if phase == PLAY:
		var tip = _rescue_tip()
		if not tip:
			if not _pad and _slots.has(-1) and _slots.has(-2):
				tip = "Arrows move   U hit   I jump   O power"
			elif _slots.size() < 4:
				tip = "Join   X on a pad"
				if not _slots.has(-1): tip += " or J"
				elif not _slots.has(-2): tip += " or U"
			else:
				tip = "Fill the bar for power"
		return _moves() + "    ·    " + tip
	if _fade > 0.:
		return "You need 1¢ to play here"
	var text = ("X" if _pad else "J") + "   Play here   1–4"
	if counter.solo_credit.is_valid():
		text += " 1¢"
	if link:
		if link.note:
			return link.note
		text += "   ·   " + link.billing(_pad).replace("X ", "RB ")
		text += "   ·   Y watch" if _pad else "   ·   F10 watch"
	return text + ("   ·   B back" if _pad else "   ·   Esc back")
