extends RefCounted
## One mechanical theatre, driven by the club. The display follows the belt
## between replies. Only the server resolves jumps, contact and payment.
const Track = preload("res://showcase/midway_track.gd")
const CHAIRS = ["", "1 GOLD", "2 JADE", "WATCHING", "3 ROSE", "4 SKY"]
var _pad = false
var _watching = false
var _joined = false
var _short = 0.
var _release = 0.
var _last_tick = -1
var _elapsed = 0.


func clear():
	_joined = false
	_watching = false
	_short = 0.
	_release = 0.
	_last_tick = -1
	_elapsed = 0.


func step_up(using_pad):
	clear()
	_pad = using_pad


func _button(key, pad):
	return pad if _pad else key


func guide(link, price):
	var back = _button("Esc   Back", "B   Back")
	if not link or not link.active():
		if _short > 0.:
			return "You need 1¢ to play alone    ·    " + back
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
	var prompt = "Calling Vantry…"
	var leave = _button("F10", "Y") if _watching else _button("F9", "X")
	if link.phase in [1, 2]:
		prompt = link.lobby() + "    ·    Take turns. Make 12 jumps!"
	elif link.phase == 3:
		prompt = CHAIRS[link.role]
		if link.role == 3:
			prompt += "    ·    %d notes" % link.state.notes
		else:
			if link.role == link.state.turn:
				prompt += _button("   ·   Space / click", "   ·   A") + " when you see JUMP!"
			else:
				prompt += "   ·   Wait for your number"
	elif link.phase >= 4:
		prompt = ["You did it!", "Out of tickets", "Game over"][link.phase - 4]
		if link.paid and link.role != 3:
			prompt += "    ·    +1¢ in the club"
	return "%s    ·    %s   Leave game    ·    %s" % [prompt, leave, back]


func handle(counter, machine, event, pos):
	if not event.is_pressed() or event.is_echo():
		return
	var link = counter.club_midway
	var key = 0
	var pad = -1
	var click = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if event is InputEventKey:
		key = event.physical_keycode if event.physical_keycode else event.keycode
	elif event is InputEventJoypadButton:
		pad = event.button_index
	elif not click or not _aimed(counter, link, event.position, pos):
		return
	_pad = pad >= 0
	if link and link.pick(key, pad):
		return
	var watch = key == KEY_F10 or pad == JOY_BUTTON_Y
	if link and (watch or key == KEY_F9 or pad == JOY_BUTTON_X):
		if link.active():
			if watch == _watching:
				link.leave()
				clear()
				machine.reset(true)
		else:
			clear()
			_watching = watch
			link.join(watch)
			_joined = link.active()
		return
	if not click and key not in [KEY_SPACE, KEY_ENTER, KEY_UP] and pad != JOY_BUTTON_A:
		return
	if link and link.active():
		if link.phase == 3 and link.role in link.SEATS and link.state.turn == link.role:
			counter.controls.tap(link.SEATS.find(link.role) % 2)
			link.jump()
		return
	_solo(counter, machine, event, pos)


func _aimed(counter, link, pointer, glass):
	if link and link.active():
		var cap = counter.controls.cap_at(pointer)
		if cap >= 0:
			return link.role in link.SEATS and link.SEATS.find(link.role) % 2 == cap
	return Rect2(0, 0, 720, 510).has_point(glass)


func _solo(counter, machine, event, pos):
	# A jump during a disconnect must not spend a local credit.
	if _joined or _release > 0.:
		return
	if counter.solo_credit.is_valid() and not counter.solo_credit.call():
		_short = 2.
		return
	clear()
	machine.reset(true)
	counter.midway_solo = true
	counter.controls.tap()
	machine.handle(event, pos)


func _move(t, s, delta, fresh):
	# Let the belt lag by one small sample. Both racks and puppet use the
	# same offset and stop at the last confirmed position on a stalled link.
	if _last_tick != s.tick:
		_last_tick = s.tick
		_elapsed = 0.
		t.obstacles.clear()
		for item in s.obstacles:
			t.obstacles.append(item.duplicate())
	else:
		_elapsed += delta
	var gap = s.distance - t.distance
	if s.phase == 3 and not fresh and gap >= 0. and gap < s.speed * .2:
		var target = s.distance + s.speed * (_elapsed - .034)
		var next = lerpf(t.distance + s.speed * delta, target, .3)
		t.distance = clampf(next, t.distance, s.distance)
	else:
		t.distance = s.distance
	var behind = s.distance - t.distance
	t.speed = s.speed
	t.cleared = s.cleared
	t.tickets = s.tickets
	t.notes = s.notes
	t.height = s.height
	t.airtime = s.airtime
	if behind > 0. and s.airtime > 0.:
		t.airtime = minf(Track.FLIGHT, s.airtime + behind / s.speed)
		var ratio = t.airtime / Track.FLIGHT
		t.height = 4. * Track.APEX * ratio * (1. - ratio)
	for i in t.obstacles.size():
		t.obstacles[i].x = s.obstacles[i].x + behind


func _cue(m, s):
	m.club_go = false
	m.club_turn = s.turn if s.phase == 3 else 0
	match s.phase:
		1:
			return "PARTNER WANTED    •    %ds" % s.seconds
		2:
			var part = CHAIRS[m.club_role] if m.club_role else "GET READY"
			return "%s    •    START IN %d" % [part, s.seconds]
		4:
			return "BRAVO   •   12 JUMPS"
		5:
			return "OUT OF TICKETS"
		6:
			return "GAME OVER"
	return _turn_cue(m)


func _turn_cue(m):
	var lead = INF
	for item in m.track.obstacles:
		if item.hit or item.passed:
			continue
		lead = (item.x - Track.RUNNER) / m.track.speed
		m.club_go = lead <= m.CUE_OPEN and lead >= m.CUE_CLOSE and m.track.airtime <= 0.
		break
	var cue = CHAIRS[m.club_turn]
	if m.club_go:
		return cue + "    •    JUMP!"
	if m.track.airtime > 0. and lead < .76:
		return cue + ("    •    BRAVO!" if m.chime > 0. else "    •    IN THE AIR")
	return cue + "    •    READY"


func update(link, m, seated, delta):
	_short = maxf(0., _short - delta)
	_release = maxf(0., _release - delta)
	var playing = link and link.active() and seated
	if not link or link.state.is_empty() or (not seated and not link.facing):
		if m.club_role >= 0:
			m.reset(seated)
		if _joined and not playing:
			clear()
			_release = .35
		return
	_joined = playing
	var s = link.state
	var fresh = m.club_role < 0 or s.tick < _last_tick
	if fresh:
		_last_tick = -1
		m.bow = 0.
	# READY suppresses attract playback and the single-player score writer.
	m.phase = m.READY
	m.club_role = link.role if playing else 0
	var t = m.track
	var notes = t.notes
	var tickets = t.tickets
	var flying = t.airtime > 0.
	_move(t, s, delta, fresh)
	m.landing = maxf(0., m.landing - delta)
	m.bump = maxf(0., m.bump - delta)
	m.chime = maxf(0., m.chime - delta)
	if playing and not fresh and s.phase in [3, 5]:
		if flying and t.airtime <= 0.:
			m.land()
		m.score_sound(notes, tickets)
	if s.phase >= 4:
		if playing and s.phase == 4 and m.bow == 0. and not fresh:
			m.bell.pitch_scale = 2.
			m.bell.play()
		m.bow = minf(.54, m.bow + delta)
	m.notice = _cue(m, s)
