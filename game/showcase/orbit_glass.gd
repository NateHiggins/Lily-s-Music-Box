extends RefCounted
## Club credit is free. The same physical controls can also start a separate
## paid card, but never as a side effect of leaving or losing the club.
const GLASS = Rect2(-72, -40, 865, 600)
const CHAIRS = ["", "P1", "P2", "WATCHING", "P3", "P4"]

var _pad = false
var _watching = false
var _joined = false
var _practice = 1
var _short = 0.
var _grace = 0.
var _token = -1
var _last_aim = 0
var _released = false
var _touched = false
var _sign = []


func clear():
	_joined = false
	_watching = false
	_practice = 1
	_short = 0.
	_grace = 0.
	_token = -1
	_last_aim = 0
	_released = false
	_touched = false
	_sign.clear()


func step_up(using_pad):
	clear()
	_pad = using_pad


func blur(link, m):
	# Nothing released in another window should fire on refocus.
	if link:
		link.clear_input()
	_release_controls(m)
	_released = false


func _release_controls(m):
	m._button = ""
	m._aim_left = false
	m._aim_right = false
	m._mouse = INF
	m._wind = 0.
	m.charge = 0.


func _key(key, pad):
	return pad if _pad else key


func guide(link, price):
	var back = _key("Esc", "B") + " Back"
	if not link or not link.active():
		if _short > 0.:
			return "You need 1¢ to play here   ·   " + back
		var local = "↑↓ %dP   ←→ Aim   ·   " % _practice + _key("Space", "A") + " hold, let go"
		if price:
			local += " 1¢"
		if not link:
			return local + "   ·   " + back
		var call = link.billing(_pad)
		if link.display and link.display != "Partner wanted":
			call = link.display
		if link.note:
			call = link.note
		return "   ·   ".join([local, call, _key("F10", "Y") + " Watch", back])
	var cue = "Calling Vantry…"
	var leave = _key("F10", "Y") if _watching else _key("F9", "X")
	if link.phase in [1, 2]:
		cue = link.lobby() + "   ·   Two rings per round"
	elif link.phase == 3 and not link.state.is_empty():
		cue = _play_hint(link)
	elif link.phase == 4:
		cue = "Final scores"
	elif link.phase == 7:
		cue = "Game over"
	return "%s   ·   %s Leave   ·   %s" % [cue, leave, back]


func _play_hint(link):
	var s = link.state
	var who = CHAIRS[link.role]
	if s.airborne or _released:
		return who + ("   ·   Closest wins" if s.tie else "   ·   Lit peg   ×2 points")
	if not link.my_turn():
		return "%s   ·   P%d to throw   ·   %ds" % [who, s.seat + 1, s.seconds]
	var toss = _key("Space / mouse", "A")
	return "%s   ·   ← → Aim   ·   Hold %s. Let go to toss.   ·   %ds" % [who, toss, s.seconds]


func handle(counter, m, event, pos):
	if event.is_echo():
		return
	var link = counter.club_orbit
	var key = 0
	var pad = -1
	var click = -1
	if event is InputEventKey:
		key = event.physical_keycode if event.physical_keycode else event.keycode
	elif event is InputEventJoypadButton:
		pad = event.button_index
	elif event is InputEventMouseButton:
		click = event.button_index
	elif not event is InputEventMouseMotion:
		return
	if event.is_pressed():
		_pad = pad >= 0
		if link and link.pick(key, pad):
			return
		var watch = key == KEY_F10 or pad == JOY_BUTTON_Y
		if link and (watch or key == KEY_F9 or pad == JOY_BUTTON_X):
			_enrol(link, m, watch)
			return
	if not link or not link.active():
		_local(counter, m, event, pos, key, pad, click)
		return
	if not link.my_turn():
		return
	# The next packet can open the second hand before the next frame draws.
	if _token != link.state.token or m.club_role != link.role:
		update(link, m, true, 0.)
	if not _released:
		_control(link, m, event, pos, click)


func _enrol(link, m, watch):
	if link.active():
		if watch == _watching:
			link.leave()
			clear()
			m.reset(true)
			_grace = .35
		return
	clear()
	_watching = watch
	link.join(watch)
	_joined = link.active()


func _local(counter, m, event, pos, key, pad, click):
	if _joined or _grace > 0.:
		return
	if m.club_role < 0 and (event is InputEventMouseMotion or key in [KEY_A, KEY_D,
			KEY_LEFT, KEY_RIGHT] or pad in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]):
		m.handle(event, pos)
		return
	if not event.is_pressed() or (click >= 0 and not GLASS.has_point(pos)):
		return
	var more = key in [KEY_UP, KEY_W] or pad == JOY_BUTTON_DPAD_UP
	var less = key in [KEY_DOWN, KEY_S] or pad == JOY_BUTTON_DPAD_DOWN
	if more or less or click in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step = 1 if more or click == MOUSE_BUTTON_WHEEL_UP else -1
		_practice = 1 + posmod(_practice - 1 + step, 4)
		counter.controls.steer(Vector2.UP * step)
		if m.club_role < 0:
			_size_local(m)
		return
	if key not in [KEY_SPACE, KEY_ENTER] and pad != JOY_BUTTON_A and click != MOUSE_BUTTON_LEFT:
		return
	if counter.solo_credit.is_valid() and not counter.solo_credit.call():
		_short = 2.
		return
	counter.orbit_solo = true
	if m.club_role >= 0:
		m.reset(true)
	_size_local(m)
	clear()
	m.handle(event, pos)


func _size_local(m):
	m.players = _practice
	m._throw_order = range(_practice)
	m._board()


func _control(link, m, event, pos, click):
	var old = m._button
	var cap = -1
	var mouse = m._mouse
	if click == MOUSE_BUTTON_LEFT and event.is_pressed():
		cap = m._pedals.cap_at(event.position)
		if cap >= 0:
			if cap != m._hand:
				return
			pos = Vector2(360., 255.)
	m.handle(event, pos)
	# Picking the cap itself means throw along the existing sight line.
	if cap >= 0:
		m._mouse = mouse
	m._track_aim(0.)
	var mm = roundi(m.aim * 1000.)
	if old.is_empty() and not m._button.is_empty():
		link.hold(mm)
	elif not old.is_empty() and m._button.is_empty():
		_released = true
		link.release(mm)
	elif mm != _last_aim:
		link.aim(mm)
	_last_aim = mm


func _aim(link, m, dt):
	m._track_aim(dt)
	if m._aim_left != m._aim_right:
		m._pedals.steer(Vector2.LEFT if m._aim_left else Vector2.RIGHT)
	var mm = roundi(m.aim * 1000.)
	if mm != _last_aim:
		link.aim(mm)
		_last_aim = mm


func update(link, m, seated, dt):
	_short = maxf(0., _short - dt)
	_grace = maxf(0., _grace - dt)
	var live = link and link.active() and seated
	if _joined and not live:
		clear()
		_grace = .35
	if not link or link.state.is_empty() or (not seated and not link.facing):
		if m.club_role >= 0:
			m.reset(seated)
			if seated:
				_size_local(m)
		return
	_joined = live
	var s = link.state
	var role = link.role if live else 0
	var fresh = m.club_role != role or s.token != _token or s.clock < m._clock
	if fresh:
		_token = s.token
		_released = false
		_touched = s.touched
		_release_controls(m)
		m.club_role = role
		m.aim = s.aim
		_last_aim = roundi(m.aim * 1000.)
		_sign.clear()
	# Drive the field, hoop and dial from one frame. Never take a local score
	# or advance a turn. A spectator arriving mid-flight gets the same arc.
	_card(m, s)
	if live and link.my_turn():
		if not _released:
			_aim(link, m, dt)
	elif s.held and not fresh:
		# Smooth remote hands only until release. The final mark is exact.
		m.aim = lerpf(m.aim, s.aim, 1. - exp(-dt * 36.))
		m.charge = lerpf(m.charge, s.charge, 1. - exp(-dt * 45.))
	else:
		m.aim = s.aim
		m.charge = s.charge
	_motion(m, s, dt, fresh, live)
	m._present(s.phase == 3)
	if s.phase == 7:
		m._hoop.hide()


func _card(m, s):
	var sign_data = [s.phase, s.token, s.seat, s.hand, s.round_no, s.touched, s.star,
		s.tie, s.players, s.seconds if s.phase in [1, 2] else 0]
	if _sign == sign_data:
		return
	_sign = sign_data
	m.phase = m.BELL if s.phase == 4 else m.PLAY
	m.players = s.players
	m.seat = s.seat
	m.toss = s.toss
	m.round_no = s.round_no
	m._hand = s.hand
	m.tie = s.tie
	m.star = s.star
	m.ranks.clear()
	for i in 4:
		m.scores[i] = s.scores[i]
		m.accuracy[i] = s.accuracy[i]
		m._runs[i] = s.runs[i]
		if s.ranks[i] != 255:
			m.ranks.append(s.ranks[i])
	m._prizes()
	m.notice = _caption(m, s)
	m._board()


func _caption(m, s):
	match s.phase:
		1: return "PARTNER WANTED   •   %ds" % s.seconds
		2: return "GET READY   •   %ds" % s.seconds
		7: return "MATCH ENDED"
	if not s.touched:
		return ""
	var who = "P%d    •    " % (s.seat + 1)
	if s.tie:
		return who + "%.1f MM FROM CENTRE" % (s.accuracy[s.seat] * .1)
	if s.result >= 0:
		var bonus = s.result == s.star
		var points = m._value(s.result) * (2 if bonus else 1)
		who += ("DOUBLE    " if bonus else "") + "+%d" % points
	else:
		who += "SO CLOSE!"
	return who


func _follow(previous, sample, dt):
	# Ease across consecutive samples and hold at the latest confirmed time.
	if sample < previous or sample - previous > .15:
		return sample
	return minf(previous + dt, sample)


func _motion(m, s, dt, fresh, live):
	m._clock = s.clock if fresh else _follow(m._clock, s.clock, dt)
	m._drift()
	var launch = s.airborne and not m.airborne
	m.airborne = s.airborne
	m._result = s.result if s.touched else -1
	if not s.airborne:
		m._elapsed = 0.
		return
	m._mark = m._where()
	m._origin = m._hand_position()
	m._duration = .5 + .28 * m.charge
	m._elapsed = s.elapsed if fresh else _follow(m._elapsed, s.elapsed, dt)
	if launch and live and not fresh and not s.touched:
		m._throw_sound()
	if s.touched:
		m._elapsed = maxf(m._duration, m._elapsed)
		if live and not _touched:
			m._landing_sound()
		_touched = true
