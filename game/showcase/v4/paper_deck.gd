extends RefCounted
## The club owns the steel ball, bats, points and clock. Drive the existing
## desk from its snapshots without starting the local simulation or record.
var _pad = false
var _watching = false
var _keys = {}
var _puller = ""
var _short = 0.
var _sound_on = false
var _from = Vector2.ZERO
var _target = Vector2.ZERO
var _elapsed = 0.
var _joined = false


func clear():
	_keys.clear()
	_puller = ""
	_short = 0.
	_sound_on = false
	_joined = false
	_target = Vector2.ZERO


func step_up(using_pad):
	clear()
	_pad = using_pad


func _button(key, pad):
	return pad if _pad else key


func guide(link, price):
	var back = _button("Esc   Back", "B   Back")
	if not link or not link.active():
		if _short > 0.:
			return "Earn a penny for solo play    ·    " + back
		var line = _button("Space   Solo", "A   Solo") + (" 1¢" if price else "")
		if link:
			var start = link.billing(_pad)
			if link.display and link.display != "Partner wanted":
				start = ""
			if link.note:
				start = link.note
			if start:
				line += "    ·    " + start
			line += _button("    F10   Watch", "    Y   Watch")
		return line + "    ·    " + back
	var action = "Calling Vantry…"
	var leave = _button("F10", "Y") if _watching else _button("F9", "X")
	if link.phase in [1, 2]:
		action = link.lobby() + "   ·   1,000 points, both flips, one return"
	elif link.phase == 3:
		match link.role:
			1:
				action = _button("A / ← or click left", "LB") + "   Left flipper"
			2:
				action = _button("D / → or click right", "RB") + "   Right flipper"
				if link.team == 2 and link.state.get("waiting", false):
					action = _button("Hold Space or click, release to launch", "Hold A, release to launch")
			4:
				action = _button("Hold Space then release", "Hold A then release") + "   Spring"
			5:
				action = _button("← →   Nudge", "LB / RB   Nudge")
				if link.state.nudge:
					action += "   ·   Cooling"
			3:
				action = "Watching   ·   %d points" % link.state.get("points", 0)
	elif link.phase >= 4:
		action = ["Shift complete!", "Shift over", "Round ended"][link.phase - 4]
		if link.paid and link.role != 3:
			action += "   ·   +1¢ in the club"
	return "%s    ·    %s   Leave round    ·    %s" % [action, leave, back]


# Consume club controls before the machine sees the event. Preserve a paid
# local credit across retries and let the original game own every solo input.
func handle(counter, machine, event, pos):
	var link = counter.club_paper
	if event.is_echo():
		return
	var down = event.is_pressed()
	var key = 0
	var pad = -1
	var source = ""
	if event is InputEventKey:
		key = event.physical_keycode if event.physical_keycode else event.keycode
		source = "key%d" % key
	elif event is InputEventJoypadButton:
		pad = event.button_index
		source = "pad%d/%d" % [event.device, pad]
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if down and not Rect2(0, 0, 720, 510).has_point(pos):
			return
		source = "mouse"
	else:
		return
	if down:
		_pad = pad >= 0
		if link and link.pick(key, pad):
			return
	var watch = key == KEY_F10 or pad == JOY_BUTTON_Y
	if link and down and (watch or key == KEY_F9 or pad == JOY_BUTTON_X):
		if link.active():
			if watch == _watching:
				link.leave()
				clear()
				machine.reset(true)
		else:
			clear()
			_watching = watch
			link.join(watch)
		return
	var launch = key in [KEY_SPACE, KEY_ENTER] or pad == JOY_BUTTON_A
	if link and link.active():
		if link.phase == 3 and link.role in link.SEATS:
			_operate(link, key, pad, source, down, launch, pos)
		return
	if down and (launch or source == "mouse"):
		_solo(counter, machine, event, pos)


func _solo(counter, machine, event, pos):
	# Never buy a credit on a stale input while a disconnect clears the desk.
	if _joined:
		return
	if counter.solo_credit.is_valid() and not counter.solo_credit.call():
		_short = 2.
		return
	clear()
	machine.reset(true)
	counter.paper_solo = true
	machine.handle(event, pos)


func _operate(link, key, pad, source, down, launch, pos):
	if source == "mouse":
		# A release keeps the meaning of its press even off the glass.
		launch = link.state.get("waiting", false) if down else _puller == source
	if launch:
		if link.role != link.launcher():
			return
		if down and not _puller and link.state.get("waiting", false):
			_puller = source
			link.pull(true)
		elif not down and _puller == source:
			_puller = ""
			link.pull(false)
		return
	var left = key in [KEY_A, KEY_LEFT] or pad in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER]
	var right = key in [KEY_D, KEY_RIGHT] or pad in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER]
	if source == "mouse":
		left = pos.x < 337.
		right = not left
	if link.role == 5 and down and (left or right):
		link.nudge(right)
		return
	if link.role not in [1, 2]:
		return
	if down and (left if link.role == 1 else right):
		if _keys.is_empty():
			link.flip(true)
		_keys[source] = true
	elif not down and _keys.erase(source) and _keys.is_empty():
		link.flip(false)


func _audio(m, s):
	if s.pulling and not m.pulling:
		m._sound("spring", .82)
	if not s.waiting and m.waiting:
		m._sound("staple", .72)
	if s.balls < m.balls:
		m._sound("paper", .88)
	if s.overtime > m.overtime or s.balls > m.balls:
		m._sound("bell", 1.15)
	for i in 2:
		if s.held[i] and not m.held[i]:
			m._sound("staple", .96 + i * .1)
		if s.sling[i] > m.sling[i]:
			m._sound("card", .92 + i * .15)
	for i in 3:
		if s.flash[i] > m.flash[i]:
			m._sound("key", 1. + .18 * i)


func _status(link, s):
	match link.phase:
		0:
			return link.display
		1:
			return "PARTNER WANTED   ·   %ds" % link.seconds
		2:
			var job = ["LEFT", "RIGHT", "WATCHING", "SPRING", "NUDGE"][link.role - 1]
			if link.role == 2 and link.team == 2:
				job += " + SPRING"
			return "%s   ·   START IN %d" % [job, link.seconds]
		3:
			return _objective(s, link.team)
		4:
			return "SHIFT COMPLETE"
		_:
			return "CLOCKED OUT"


func _objective(s, team):
	if s.pulling:
		return "SPRING   %d%%" % (s.charge * 100.)
	if s.waiting:
		return "RIGHT PLAYER   ·   LAUNCH" if team == 2 else "PLAYER 3   ·   LAUNCH"
	if s.flips != 3:
		return ["USE BOTH FLIPPERS", "TRY RIGHT FLIPPER", "TRY LEFT FLIPPER"][s.flips]
	if not s.returns:
		return "RETURN THE BALL"
	return "FILE 1,000 POINTS"


func _move(m, s, delta):
	# Bridge successive snapshots within one packet interval. Snap on a
	# drain, a fresh game or a long stall so the ball never crosses the deck.
	if s.ball != _target:
		_from = s.ball if _target == Vector2.ZERO else m.ball
		_target = s.ball
		_elapsed = 0.
	_elapsed += delta
	if s.waiting or _target.distance_squared_to(_from) > 120. * 120.:
		_elapsed = 1.
	m.ball = _from.lerp(_target, minf(_elapsed / .04, 1.))
	m.speed = s.speed
	m.waiting = s.waiting
	m.pulling = s.pulling
	m.charge = s.charge
	m.gate_open = s.gate_open
	m.skill = s.skill
	m.lights = s.lights
	m.balls = s.balls
	m.points = s.points
	m.overtime = s.overtime
	m.stamp = s.stamp
	m.bonus = s.bonus
	for i in 2:
		m.held[i] = s.held[i]
		m.lift[i] = s.lift[i]
		m.sling[i] = s.sling[i]
	for i in 3:
		m.flash[i] = s.flash[i]


func update(link, m, seated, delta):
	_short = maxf(0., _short - delta)
	var playing = link and link.active() and seated
	if not link or link.state.is_empty() or (not seated and not link.facing):
		if m.club_role >= 0:
			m.reset(seated)
			_sound_on = false
		if _joined and not playing:
			clear()
		return
	_joined = playing
	var s = link.state
	var sounding = playing and link.phase == 3
	if sounding and not _sound_on:
		m.phase = m.PLAY
		m._music()
	elif _sound_on and not sounding:
		m.waltz.stop()
	m.club_role = link.role if playing else 0
	m.phase = m.PLAY if sounding else m.READY
	if playing and s.won and (s.lights != m.lights or _sound_on):
		if s.lights == 7:
			m._sound("bell", 1.22)
		else:
			m._sound("key", 1. if s.lights == 1 else 1.25)
	if sounding:
		_audio(m, s)
	_sound_on = sounding
	_move(m, s, delta)
	m.notice = _status(link, s)
	m.club_footer = "N • W • C" if s.won else ""
	if s.won:
		m.stamp = "PAPERS FILED"
		m.bonus = 1.
		m.club_header = "DOUBLE SHIFT   •   COMPLETE"
		return
	var label = "PAIR" if link.team == 2 else "%dP" % link.team
	m.club_header = label + "   1,000    •    BALLS  %d" % s.balls
	if sounding:
		m.club_header = label + "   1,000    •    %ds    •    BALLS  %d" % [link.seconds, s.balls]
