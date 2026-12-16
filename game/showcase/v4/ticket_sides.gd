extends Control
## Two optional games on the arcade's original camera and listening machine.
## A record drives its own notes. The finder follows the actual camera, but
## the three practice exposures never enter the postcard writer.
signal started

const Beats = preload("res://showcase/v4/record_beats.gd")
const Glass = preload("res://showcase/v4/memory_glass.gd")
const GOLD = Glass.GOLD
const INK = Glass.INK
const CREAM = Glass.STOCK
const MINT = Glass.JADE
const WINDOW = .15
const EXPOSURE = 5.
const SHOTS = 3
const TAPS = 8
var active = false
var index = 0
var hits = 0
var target = Vector3.ZERO
var result = ""
var _photo = false
var _c
var _age = 0.
var _guard = 0.
var _notice = 0.
var _notes = PackedFloat32Array()
var _latency = 0.
var _aim = Vector3.ZERO
var _elapsed = 0.
var _wins = 0
var _song = -1
var _pad = false
var _side = 1


func _ready():
	_c = get_parent()
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func clear():
	active = false
	result = ""
	_guard = 0.
	hide()


func _start():
	if _c.shutter > 0. or _c.printing:
		return
	clear()
	_photo = _c.mode == _c.PHOTO
	_age = 0.
	index = 0
	hits = 0
	_wins = 0
	if _photo:
		_side = 1 if randi() % 2 else -1
		_c.result = ""
		_next_moth()
	else:
		_song = _c.pick
		_notes = Beats.notes(str(_c.tracks[_song]))
		if _notes.size() != TAPS:
			_message("Try another record")
			return
		_c._play_record(_song)
		if not _c.music.playing:
			_message("Try another record")
			return
		_elapsed = 0.
		_latency = AudioServer.get_output_latency()
	active = true
	started.emit()
	show()
	queue_redraw()


func _message(words):
	active = false
	result = words
	_notice = 4.
	_guard = .4
	hide()


func _next_moth():
	var hall = _c.get_parent()
	var x = [1.06, -.94, .55][index] * _side
	_aim = hall.to_global(Vector3(14. + x, [2.65, 2.2, 3.35][index], [46., 45., 44.][index]))
	target = _aim


func ready_shot():
	if not active or not _photo or _age < .2:
		return false
	var eye = _c.player.camera
	if eye.is_position_behind(target):
		return false
	return eye.unproject_position(target).distance_to(size * .5) <= .069 * minf(size.x, size.y)


func seconds_to_hit():
	return _notes[index] - _elapsed if active and not _photo else INF


func tick(delta):
	_guard = maxf(0., _guard - delta)
	if not active:
		_notice = maxf(0., _notice - delta)
		if _notice <= 0.:
			result = ""
		return
	_age += delta
	if _photo:
		var drift = Vector3(.44 * sin(_age * 2.4), .28 * sin(_age * 3.1), .27 * cos(_age * 2.))
		target = _aim + _c.get_parent().global_basis * drift
		if _age >= EXPOSURE:
			_mark(false)
	else:
		if _c.current != _song or not _c.music.playing:
			_message("Try another record")
			return
		# Credit the beat heard at the speakers. Monotonic within a take
		# even when an audio buffer begins halfway through a frame.
		_elapsed = maxf(_elapsed, _c.music.get_playback_position()
			+ AudioServer.get_time_since_last_mix() - _latency)
		while active and seconds_to_hit() < -WINDOW:
			_mark(false)
	queue_redraw()


func _mark(hit):
	if hit:
		hits += 1
		_wins |= 1 << index
	_age = 0.
	index += 1
	var total = SHOTS if _photo else TAPS
	if index == total:
		var award = hits if _photo else _c.Penny.ticket_tier(hits, 2, 5, 8)
		var name_on_strip = "Moth Hunt" if _photo else "Needle Drop"
		var paid = _c._award(name_on_strip, award)
		var words = "%d/%d   ·   " % [hits, total]
		if award == 0:
			words += "Try again!"
		elif paid:
			words += "You won 1 ticket" if paid == 1 else "You won %d tickets" % paid
		else:
			words += "Check your ticket book"
		_message(words)
	elif _photo:
		_next_moth()


func handle(code, pad, accept):
	_pad = pad >= 0
	if code == KEY_F or pad == JOY_BUTTON_X:
		if active:
			clear()
		else:
			_start()
		return true
	if not active:
		if _guard > 0. and accept:
			return true
		result = ""
		return false
	if accept:
		_c.controls.tap()
		if _photo and _age >= .2:
			_mark(ready_shot())
		elif not _photo and seconds_to_hit() <= .33 and _age > .16:
			# A tap in the lead-in spends that note, even if it was early.
			_mark(absf(seconds_to_hit()) <= WINDOW)
	return true


func guide(normal, pad):
	var key = "X" if pad else "F"
	if not active:
		if result:
			return result + "   ·   " + key + "   Play again   ·   " + ("B" if pad else "Esc") + "   Back"
		var title = "Moth Hunt" if _c.mode == _c.PHOTO else "Needle Drop"
		return normal + "    ·    " + key + "   " + title + "   ★"
	var button = "A" if _pad else "Enter"
	var tip = "Aim at the moth   ·   %s   Snap" if _photo else "Tap %s when the note hits the ring"
	return tip % button + "   ·   " + ("X" if _pad else "F") + "   Stop"


func _draw():
	if not active:
		return
	var unit = minf(size.x / 960., size.y / 540.)
	if _photo:
		_finder(unit)
	else:
		_groove(unit)


func _pegs(total, y):
	for i in total:
		var spot = Vector2((i - (total - 1) * .5) * 22., y)
		draw_circle(spot, 6., GOLD)
		draw_circle(spot, 4.8, INK)
		if _wins & (1 << i):
			draw_circle(spot, 4., MINT)
		elif i < index:
			draw_line(spot + Vector2(-3, 3), spot + Vector2(3, -3), CREAM, 2.)
		elif i == index:
			draw_circle(spot, 3., CREAM)


func _finder(unit):
	var mid = size * .5
	var eye = _c.player.camera
	var radius = .069 * minf(size.x, size.y)
	var point = eye.unproject_position(target) if not eye.is_position_behind(target) else -size
	var inside = Rect2(size * .1, size * .8).has_point(point)
	var ring = MINT if ready_shot() else CREAM
	if index and _age < .2:
		ring = GOLD if _wins & (1 << (index - 1)) else Glass.RUBY
	draw_arc(mid, radius, 0., TAU, 60, INK, 5. * unit, true)
	draw_arc(mid, radius, 0., TAU * (1. - _age / EXPOSURE), 60, ring, 3. * unit, true)
	if inside:
		draw_circle(point, 22. * unit, Color(0., 0., .06, .64))
		Glass.moth(self, point, Vector2.ONE * unit * .51, GOLD, _age * 3.)
	else:
		var p = eye.to_local(target)
		var arrow = Vector2(p.x, -p.y).normalized()
		if arrow.is_zero_approx():
			arrow = Vector2.RIGHT
		draw_set_transform(mid + arrow * radius * 1.65, arrow.angle(), Vector2.ONE * unit)
		var wedge = PackedVector2Array([Vector2(-7, -10), Vector2(10, 0), Vector2(-7, 10)])
		draw_colored_polygon(wedge, GOLD)
		wedge.append(wedge[0])
		draw_polyline(wedge, INK, 1.5, true)
	draw_set_transform(mid, 0., Vector2.ONE * unit)
	_pegs(SHOTS, radius / unit + 16.)


func _groove(unit):
	draw_set_transform(Vector2(size.x * .5, 21. * unit), 0., Vector2.ONE * unit)
	var strip = Rect2(-198, 0, 396, 80)
	draw_rect(strip, INK)
	draw_rect(strip.grow(-3), GOLD, false, 1.6)
	_pegs(TAPS, 18.)
	var gate = Vector2(-123, 53)
	var window = absf(seconds_to_hit()) <= WINDOW
	var tint = MINT if window else GOLD
	if index and _age < .18:
		tint = CREAM if _wins & (1 << (index - 1)) else Glass.RUBY
	for y in [-9., 0., 9.]:
		draw_line(Vector2(-178, gate.y + y), Vector2(178, gate.y + y), Glass.RIM, 1.)
	draw_circle(gate, 21., INK)
	draw_circle(gate, 21., tint, false, 3., true)
	for i in range(index, TAPS):
		var wait = _notes[i] - _elapsed
		if wait > 1.75:
			break
		var head = gate + Vector2(wait * 164., 3.)
		var hue = MINT if window and i == index else CREAM
		draw_circle(head, 7., hue)
		draw_line(head + Vector2(6, 0), head + Vector2(6, -19), hue, 2.8)
		draw_line(head + Vector2(6, -19), head + Vector2(13, -15), hue, 2.8)
