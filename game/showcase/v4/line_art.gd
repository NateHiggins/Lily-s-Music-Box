extends RefCounted
## The paired dream is projected onto the playbill. Leave the world and
## each participant's own telephone underneath it.
const Reel = preload("res://showcase/dream_reel.gd")
const INK = Color("171324")
const PAPER = Color("ffe7be")
const GOLD = Color("ffbd50")
const TEAL = Color("73e2c4")
const RED = Color("fc826b")
const PLUM = Color("221c2e")
const SHADE = Color("62536f")
const BRASS = Color("b68351")

# Local presentation memory only.
var previous_id = -1
var previous_serial = -1
var previous_age = -1.
var previous_count = 0
var previous_fill = 0.
var retry_until = -1.
var border = PackedVector2Array(
	[
		Vector2(0, 8),
		Vector2(8, 0),
		Vector2(257, 0),
		Vector2(265, 8),
		Vector2(265, 82),
		Vector2(257, 90),
		Vector2(8, 90),
		Vector2(0, 82),
		Vector2(0, 8)
	]
)
var panel = border.slice(1)


# Keep the telephone and resident visible. All transforms use the same
# lower safe area, including narrow windows and ultrawide aspect ratios.
func board(c, id, height):
	var k = minf(c.size.x / 780., maxf(.85, c.size.y / 900.))
	var origin = Vector2(c.size.x * .5, c.size.y - (height + 24.) * k)
	c.draw_set_transform(origin, 0., Vector2.ONE * k)
	c.plate(Rect2(-352, 0, 704, height))
	var brass = Color("ae7d48")
	for side in [-1, 1]:
		for step in 3:
			c.draw_line(
				Vector2(side * 144, 24 + step * 3),
				Vector2(side * (308 - step * 26), 24 + step * 3),
				brass,
				1.
			)
		var socket = Vector2(side * 320, 27)
		c.draw_circle(socket, 7., brass)
		c.draw_circle(socket, 5., INK)
		c.draw_circle(socket, 3., TEAL)
	var title = Reel.UNIT[id] + "   ·   " + Reel.PEOPLE[id].to_upper()
	c.draw_string(c.FONT, Vector2(-145, 33), title, HORIZONTAL_ALIGNMENT_CENTER, 290, 18, GOLD)
	return [origin, k]


func reply(c, reel):
	var ending = reel.stage == "end"
	var height = 80 if ending else 166
	board(c, reel.id, height)
	if ending:
		c.line(Vector2(0, 61), reel.response, PAPER, 19, 662)
		return
	c.line(Vector2(0, 63), Reel.PROMPT[reel.id], PAPER, 21, 662)
	for i in 2:
		var active = i == reel.choice
		var left = -326 + i * 332
		var pin = Vector2(left + 17, 96)
		var color = GOLD if active else Color("917158")
		c.draw_rect(Rect2(left, 76, 320, 40), Color("463344") if active else Color("241f30"))
		c.draw_rect(Rect2(left, 76, 320, 40), color, false, 1.)
		c.draw_circle(pin, 8., color)
		c.draw_circle(pin, 6., INK)
		if active:
			c.draw_circle(pin, 4., TEAL)
			c.draw_line(pin + Vector2(-3, 0), pin + Vector2(0, 3), INK, 1.)
		c.line(
			Vector2(left + 171, 102), Reel.OPTIONS[reel.id][i], GOLD if active else PAPER, 17, 286
		)
	var pad = preload("res://showcase/input_device.gd").is_pad()
	var hint = (
		"D-pad   Choose     A   Answer     B   Later"
		if pad
		else "← →   Choose     Space   Answer     Esc   Later"
	)
	if reel.reconsider:
		hint = "The line is still open. Try the other reply."
	c.line(Vector2(0, 144), hint, TEAL, 16, 666)


func paint(c, d, seat, waiting):
	var placement = board(c, d.id, 182)
	var k = placement[1]
	c.line(Vector2(0, 59), Reel.VOICE[d.id], PAPER, 17, 666)
	c.draw_line(Vector2(-48, 72), Vector2(-48, 159), BRASS, 1.)
	var cue = _cue(d, seat)
	var retry = _retry(d, seat)
	if waiting:
		cue = [waiting, "The line is on hold"]
	elif d.age < 0.:
		cue = [d.direction(seat), Reel.TITLES[d.id]]
	elif retry:
		cue[1] = retry
	c.line(Vector2(144, 93), c.pair_text(cue[0]), GOLD, 18, 363)
	c.line(Vector2(144, 119), c.pair_text(cue[1]), TEAL, 16, 363)
	c.line(Vector2(144, 153), "Step away to leave the call", PAPER, 15, 350)
	c.draw_set_transform(placement[0] + Vector2(-324, 72) * k, 0., Vector2.ONE * k)
	var t = maxf(0., d.age)
	var helper = d.holds[1 - d.lead]
	c.draw_colored_polygon(panel, PLUM)
	c.draw_polyline(border, BRASS, 1.2, true)
	match d.id:
		0:
			_clock(c, d, t, helper)
		1:
			_post(c, d, t)
		2:
			_signal(c, d, t, helper)
		3:
			_groove(c, d, t)
		4:
			_china(c, d, helper)
		5:
			_prints(c, d, seat)
	var fill = d.progress
	if d.id == 0 and d.count < 3:
		fill = d.count / 3.
	if d.age < 0.:
		fill = 1. + d.age / 1.25
	c.draw_rect(Rect2(12, 80, 241, 4), SHADE)
	c.draw_rect(Rect2(12, 80, 241 * clampf(fill, 0., 1.), 4), PAPER if d.age < 0. else TEAL)
	if d.id == 0 and d.count == 3:
		for i in 3:
			c.draw_rect(Rect2(71 + 60 * i, 79, 2, 6), INK)
	c.draw_set_transform(Vector2.ZERO, 0., Vector2.ONE)


# Follow the host's actual acceptance windows, including the two dead ends
# of Peter's fold. Every colour cue also changes shape or wording.
func _bridge_up(d):
	return d.progress > .10 and d.progress < .92


# The guest may skip intermediate frames. Read resets in the shared state,
# never synthesize outcomes from this seat's own button events.
func _retry(d, seat):
	var same = previous_id == d.id and previous_serial == d.serial and d.age >= previous_age
	if not same or d.age < 0.:
		retry_until = -1.
	elif d.id == 1 and previous_count == d.count and previous_fill > 0. and d.progress <= 0.:
		retry_until = d.age + .9
	elif d.id == 4 and previous_count == d.count and previous_fill - d.progress > .5:
		retry_until = d.age + .8
	elif d.id == 5 and previous_count and not d.count:
		retry_until = d.age + .9
	previous_id = d.id
	previous_serial = d.serial
	previous_age = d.age
	previous_count = d.count
	previous_fill = d.progress
	if d.age < retry_until:
		if d.id == 1 and d.progress <= 0.:
			return "Bridge unfolded" if seat == d.lead else "Fold again"
		if d.id == 4 and seat == d.lead and d.progress < .57:
			return "Missed   ·   Watch the next piece"
		if d.id == 5 and not d.count:
			return "Shutter closed   ·   Try again"
	return ""


func _cue(d, seat):
	var main = seat == d.lead
	var helper = d.holds[1 - d.lead]
	if d.id == 0:
		return _clock_cue(d, main, helper)
	if d.id == 1:
		return _post_cue(d, main)
	if d.id == 2:
		return _signal_cue(d, main)
	if d.id == 3:
		return _groove_cue(d, main, helper)
	if d.id == 4:
		return _china_cue(d, main, helper)
	return _prints_cue(d, seat)


func _clock_cue(d, main, helper):
	if d.count == 3:
		var rest = "Let go together" if true in d.holds else "Stay quiet"
		return ["Both release F7", "%s   ·   %d s" % [rest, ceili(4. * (1. - d.progress))]]
	if not main:
		return ["Hold F7 to stop the clock", "Keep holding" if helper else "The clock is running"]
	var ready = helper and d.age >= d.count * .84
	var hint = "Wait for the mark" if helper else "Wait for the clock to stop"
	return ["F7   Erase the mark", "Tap now" if ready else hint]


func _post_cue(d, main):
	var fold = _bridge_up(d)
	if main:
		return ["F7   Jump the forms", "Jump now" if fold else "Wait for a flat bridge"]
	return ["F7   Fold the paper", "Wait for the jump" if d.progress > 0. else "Fold now"]


func _signal_cue(d, main):
	if main:
		return ["Hold F7 to tune up", "Release to tune down   ·   Stay centred"]
	return [
		"Hold F7 between the posts", "Hold now" if d.gold() else "Release until the signal returns"
	]


func _groove_cue(d, main, helper):
	if d.count:
		return [
			"Listen to the rain" if main else "Hold F7 to fade in the street",
			"Fading" if helper else "Needle set"
		]
	if main:
		return ["F7   Stop the record", "Tap now" if d.gold() else "Wait for the needle to line up"]
	return ["Wait for the needle to stop", "Then hold F7 to let the street in"]


func _china_cue(d, main, helper):
	if not main:
		var aim = "Release to recenter" if helper else "Wait for the centre"
		return [
			"Hold F7 to steady the saucer",
			("Keep holding" if helper else "Hold now") if d.gold() else aim
		]
	var ready = helper and d.gold() and d.progress >= .57
	var hint = "Wait for it to fall" if helper and d.gold() else "Wait for a steady saucer"
	return ["F7   Catch the piece", "Catch now" if ready else hint]


func _prints_cue(d, seat):
	if d.count & (1 << seat):
		return ["Your shutter is open", "Waiting for the other photograph"]
	return [
		"Both tap F7 together",
		(
			"Expose now"
			if d.count
			else "You have the left picture" if seat == 0 else "You have the right picture"
		)
	]


func _stroke(c, x, y, u, v, tint, weight = 2.):
	c.draw_line(Vector2(x, y), Vector2(u, v), tint, weight, true)


func _clock(c, d, t, held):
	var pivot = Vector2(52, 40)
	c.draw_rect(Rect2(13, 65, 78, 7), BRASS)
	c.draw_rect(Rect2(21, 17, 62, 49), GOLD)
	for side in [-1, 1]:
		for i in 3:
			var h = 13 + i * 6
			var x = 52 + side * (32 + 4 * i)
			_stroke(c, x, h, x, 63, BRASS)
	c.draw_circle(pivot, 32., INK)
	c.draw_circle(pivot, 29., PAPER)
	for i in 12:
		var axis = Vector2.UP.rotated(i * TAU / 12.)
		c.draw_line(pivot + axis * 21., pivot + axis * 26., INK, 2., true)
	c.draw_line(
		pivot,
		pivot + Vector2.UP.rotated(0. if held or d.count == 3 else t * 2.) * 20.,
		INK,
		3.,
		true
	)
	_stroke(c, 52, 40, 42, 34, INK, 3.)
	c.draw_circle(pivot, 3., INK)
	c.draw_rect(Rect2(107, 12, 142, 59), BRASS)
	c.draw_rect(Rect2(105, 9, 142, 59), PAPER)
	_stroke(c, 118, 9, 118, 68, RED)
	for i in 3:
		var y = 21 + i * 17
		_stroke(c, 122, y + 7, 238, y + 7, BRASS, 1.)
		if d.age < i * .84 or i < d.count:
			continue
		var x = 139 + i * 39
		_stroke(c, x - 5, y - 5, x + 5, y + 5, INK, 3.)
		_stroke(c, x - 5, y + 5, x + 5, y - 5, INK, 3.)
		if held and i == d.count:
			c.draw_circle(Vector2(x, y), 10., INK, false, 1.5, true)


func _post(c, d, t):
	for i in 3:
		var x = 11 + i * 101
		for j in 4:
			c.draw_rect(Rect2(x + j % 2 * 3, 44 + j * 7, 39, 5), PAPER if j % 2 else GOLD)
		if i == 2:
			break
		var flat = i < d.count or (i == d.count and _bridge_up(d))
		var fold = Vector2(x + 71, 44 if flat else 69)
		var tint = TEAL if flat else BRASS
		c.draw_polyline(
			PackedVector2Array([Vector2(x + 39, 44), fold, Vector2(x + 101, 44)]), tint, 4., true
		)
		if i == d.count and flat:
			c.draw_arc(Vector2(x + 71, 42), 29., PI, TAU, 20, PAPER, 2., true)
			_stroke(c, x + 100, 42, x + 92, 35, PAPER)
			_stroke(c, x + 100, 42, x + 102, 32, PAPER)
	# A folded paper bird carries the message from stack to stack.
	var p = Vector2(30 + 101 * d.count, 30 + sin(4. * t) * 3.)
	var tip = p + Vector2(20, -6)
	var wing = p + Vector2(-13, -16 + sin(7. * t) * 6.)
	c.draw_colored_polygon(
		PackedVector2Array([p + Vector2(-18, -2), tip, p + Vector2(-2, 10)]), GOLD
	)
	c.draw_colored_polygon(PackedVector2Array([wing, tip, p]), PAPER)
	c.draw_line(p, tip, INK, 1.5, true)


func _tuner(c, d):
	# .32 to .68 on the shared dial. A hollow needle becomes a
	# filled diamond when it enters the bracket.
	c.draw_rect(Rect2(20, 65, 225, 3), SHADE)
	c.draw_rect(Rect2(92, 64, 81, 5), GOLD)
	for post in [92, 173]:
		_stroke(c, post, 56, post, 74, PAPER)
	var x = 20 + 225 * clampf(d.dial, 0., 1.)
	c.draw_circle(Vector2(x, 66), 7., INK)
	if d.gold():
		c.draw_colored_polygon(
			PackedVector2Array(
				[Vector2(x - 7, 66), Vector2(x, 57), Vector2(x + 7, 66), Vector2(x, 75)]
			),
			TEAL
		)
	else:
		c.draw_circle(Vector2(x, 66), 6., PAPER, false, 2., true)


func _signal(c, d, t, held):
	for x in [40, 225]:
		_stroke(c, x - 13, 52, x, 20, BRASS, 3.)
		_stroke(c, x + 13, 52, x, 20, BRASS, 3.)
		_stroke(c, x - 6, 37, x + 11, 50, GOLD)
		_stroke(c, x + 6, 37, x - 11, 50, GOLD)
		c.draw_circle(Vector2(x, 17), 5., PAPER)
		for side in [-1, 1]:
			var a = 0. if side > 0 else PI
			for i in 2:
				c.draw_arc(Vector2(x, 17), 10 + 5 * i, a - .8, a + .8, 10, GOLD, 2., true)
	var connected = held and d.gold()
	var trace = PackedVector2Array()
	for i in 73:
		var amp = 5. + (14. if connected else 6.) * cos(i * .15 + t)
		trace.append(Vector2(60 + 2 * i, 29 + amp * sin(i * .57 + t * 7.)))
	c.draw_polyline(trace, TEAL if connected else PAPER, 3. if connected else 2., true)
	if not connected:
		# The interrupted trace closes when both players agree.
		c.draw_rect(Rect2(124, 8, 17, 43), PLUM)
		_stroke(c, 124, 41, 138, 18, RED, 3.)
	_tuner(c, d)


func _groove(c, d, t):
	var pivot = Vector2(52, 32)
	c.draw_circle(pivot, 26., GOLD)
	c.draw_circle(pivot, 24., INK)
	for i in 3:
		c.draw_arc(pivot, 14 + 4 * i, 0, TAU, 32, BRASS, 1., true)
	c.draw_circle(pivot, 10., RED)
	c.draw_circle(pivot + Vector2.UP.rotated(0. if d.count else t * 3.) * 6., 3., PAPER)
	c.draw_circle(Vector2(11, 13), 5., GOLD)
	_stroke(c, 11, 13, 22, 31, PAPER, 3.)
	_stroke(c, 22, 31, 32, 35, PAPER, 3.)
	for i in 7:
		var h = 4. + 9. * absf(sin(t * 5. + i * .8))
		var x = 89 + 8 * i
		_stroke(c, x, 32 - h, x, 32 + h, TEAL if i < d.progress * 7 else BRASS, 3.)
	# Rain comes up over the bench as the record fades.
	for j in 14:
		if j >= d.progress * 14:
			break
		var y = 7 + fposmod(j * 19 + t * 48., 36.)
		var x = 150 + j * 7
		_stroke(c, x, y, x - 3, y + 7, TEAL, 1.5)
	_stroke(c, 150, 54, 252, 54, BRASS)
	_stroke(c, 166, 53, 166, 13, PAPER, 3.)
	c.draw_circle(Vector2(166, 14), 8., GOLD if d.count else BRASS)
	for x in [193, 233]:
		_stroke(c, x, 54, x, 31, GOLD, 3.)
	for y in [32, 39, 46]:
		_stroke(c, 184, y, 242, y, PAPER, 4.)
	_tuner(c, d)


func _china(c, d, held):
	var x = 20 + 225 * clampf(d.dial, 0., 1.)
	var ready = d.gold() and held and d.progress >= .57
	var y = 13 + 31 * clampf(d.progress, 0., 1.)
	for j in 3:
		c.draw_circle(
			Vector2(15, 12 + j * 13),
			4.,
			TEAL if j < d.count else BRASS,
			j < d.count,
			-1. if j < d.count else 1.5,
			true
		)
	var shard = PackedVector2Array(
		[Vector2(120, y - 4), Vector2(142, y - 8), Vector2(137, y + 3), Vector2(130, y + 6)]
	)
	c.draw_colored_polygon(shard, GOLD if ready else PAPER)
	_stroke(c, 127, y - 4, 132, y + 3, INK)
	if ready:
		for side in [-1, 1]:
			var tip = 132 + side * 18
			_stroke(c, tip, y, tip + side * 8, y - 6, TEAL, 3.)
			_stroke(c, tip, y, tip + side * 8, y + 6, TEAL, 3.)
	var at = Vector2(clampf(x, 31., 234.), 48)
	c.draw_polyline(
		PackedVector2Array(
			[at + Vector2(-28, -4), at + Vector2(-15, 4), at + Vector2(15, 4), at + Vector2(28, -4)]
		),
		PAPER,
		4.,
		true
	)
	c.draw_rect(Rect2(at.x - 11, 53, 22, 3), GOLD)
	if held:
		_stroke(c, at.x - 28, 44, at.x + 28, 44, TEAL if d.gold() else RED, 2.5)
	_tuner(c, d)


func _prints(c, d, seat):
	for j in 2:
		var x = 16 + j * 139
		var open = d.count & (1 << j)
		c.draw_rect(Rect2(x, 8, 94, 65), PAPER)
		c.draw_rect(Rect2(x + 4, 12, 86, 53), GOLD if open else SHADE)
		_stroke(c, x + 47, 12, x + 47, 65, INK, 3.)
		_stroke(c, x + 4, 30, x + 90, 30, INK, 3.)
		for i in j + 1:
			var pivot = Vector2(x + 25 + i * 44, 65)
			c.draw_circle(pivot + Vector2.UP * 22., 8., INK)
			c.draw_arc(pivot, 8., PI, TAU, 16, INK, 14., true)
		if seat == j:
			_stroke(c, x + 29, 74, x + 65, 74, TEAL, 3.)
		if open:
			_stroke(c, x + 64, 20, x + 71, 25, INK, 3.)
			_stroke(c, x + 71, 25, x + 80, 15, INK, 3.)
	var shutter = Vector2(132, 40)
	c.draw_circle(shutter, 17., BRASS)
	c.draw_circle(shutter, 14., INK)
	c.draw_circle(shutter, 4. + 8. * clampf(d.progress, 0., 1.), PAPER)
