extends RefCounted
## A pocket concert programme. It can be folded without leaving the queue.
const Sign = preload("res://showcase/v4/park_signs.gd")
const Town = preload("res://showcase/v4/across_town.gd")
const Score = preload("res://showcase/v4/outing_score.gd")
const Cast = preload("res://showcase/v4/closet.gd")
const PLACES = ["roof", "street", "shop", "arcade", "bar", "overlook"]
const STOPS = [
	"Orison Roof", "City streets", "Half Baked", "Vantry Arcade", "Harukiya", "Overlook"
]
const MONTH = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
const ARROWS = ["←", "↑", "→", "↓"]
const PAPER = Color("f9e4b7")
const INK = Color("241f37")
const LACQUER = Color("963a32")
const TEAL = Color("115851")
const GOLD = Color("e3af60")
const NAMES = [
	"Dot", "Tess", "Rue", "Hal", "Lu", "Maeve", "Sal", "Bea", "Kit", "Red",
	"Fin", "Izzy", "June", "Cliff", "Sol", "Gus", "Dell", "Art", "Nell", "Lou"
]
const FAMILY = [
	"Bell", "Ferry", "Brodie", "Reed", "Moss", "Cooper", "Stone", "Quay", "Brooks", "Nash",
	"Glass", "Lark", "Blake", "Flint", "Moon", "Lane", "Wells", "Page", "Green"
]
var day = -1
var page = {}
var notes = []
var showing = false
var phase = 0
var peer = 0
var step = 0
var flags = 0
var turn = 0
var arrival = 0
var visiting = false
var reverse = false
var _live = false
var _pad = false
var _queue_count = 0
var _ring_after = 0.
var _retry_save = 0.
var _alert = ""
var _left = 0.
var _reply = 0.
var _bounce = 0.
var _ready_once = false
var _last_issue = -1
var _last_link
var _album = ConfigFile.new()
var _path = ""
var _stamped = false
var _actor
var _clock = 0.
var _singer = ""
var _look = []


static func phrase(index):
	var code = (index * 1579 + 937) % 4096
	var tune = [index % 4]
	for n in 6:
		tune.append((code >> (2 * n)) & 3)
	tune.append(0)
	return tune


func _choose(c, index):
	day = index
	reverse = false
	page = Score.page(day)
	notes = phrase(day)
	var seedling = (day * 173 + 47) % 380
	_singer = NAMES[seedling % 20] + " " + FAMILY[floori(seedling / 20.)]
	_look = [(day * 7 + 3) % Cast.FORMS.size(), 2 + day % 3, (day * 3) % 7,
		(day + page.month) % 6, (day + page.date) % 6]
	if _path.is_empty():
		_path = c.demo.book.file.get_basename() + "_almanac.cfg"
		_album.load(_path)
	_stamped = _album.has_section_key("marks", str(day))
	if is_instance_valid(_actor):
		_actor.queue_free()
		_actor = null
	step = 0
	phase = 0
	peer = 0
	flags = 0
	_reply = 0.
	_last_issue = -1
	_queue_count = 0
	_retry_save = 0.
	_ready_once = false
	visiting = false


func _seal():
	if _retry_save > 0.:
		return
	if _stamped and (not peer or _album.get_value("marks", str(day), 0) == 2):
		return
	var key = str(day)
	var prior = _album.get_value("marks", key, 0)
	_album.set_value("marks", key, 2 if peer else 1)
	if preload("res://showcase/v4/profile_write.gd").commit(_path, _album):
		_stamped = true
	else:
		# Keep the solo stamp if an upgrade to a duet couldn't be saved.
		if prior:
			_album.set_value("marks", key, prior)
		else:
			_album.erase_section_key("marks", key)
		_stamped = prior != 0
		_retry_save = 15.
		notify("Stamp did not save.")


func notify(words):
	_alert = words
	_left = 4.5


func available(c):
	var d = c.demo
	if not c.visible or c.menu or c.tucked() or c.marquee.showing or d.negative.visible:
		return false
	if not is_instance_valid(d.player) or d.get_tree().paused or d.press.active():
		return false
	if d.stand.dedicated:
		var j = d.stand.jam
		if (not _live or j.at_cabinet() or j.shelf or j.desk.state or j.dreams.active()
				or j.billiards.active or j.studio.active or j.concert.reserved() or j.direction
				or j.phone.target or j.phone.reviewing or c.newsroom.priority(c)):
			return false
	if d.roof_active:
		return d.ready_for_input and not d._touring and d._travel_age < 0.
	return c.party.clear_view(d) or (d.district() == "overlook" and not d.street_scene.zoom)


func _tone(c, pitch):
	if _alert.begins_with("Try"):
		_left = 0.
	var bell = c.demo.bells[pitch]
	bell.global_position = c.demo.player.camera.global_position
	bell.play()
	_bounce = .33


func _read(c, jam):
	var data = jam.outing
	var other = data.decode_u32(0)
	if other and other != peer:
		notify("Player %d will meet you at %s" % [other, page.spot])
	elif peer and not other and phase != 4:
		notify("Your pal left. Play on or find a pal.")
	elif (data[6] > _queue_count and not other and data[4] in [0, 5]
			and jam.age >= _ring_after):
		_ring_after = jam.age + 45.
		notify("Play with a friend at " + page.spot)
	_queue_count = data[6]
	var previous = step
	var connected = peer == other
	peer = other
	phase = data[4]
	flags = data[5]
	step = data[8]
	turn = data[9]
	arrival = data[10]
	if connected and step > previous and previous < 8 and step == previous + 1:
		_tone(c, notes[previous])
	if phase in [4, 5]:
		_seal()
	if jam.latest != _last_issue and data[11]:
		notify(["", "Try the arrow in the ring.", "Go back to finish the song.",
			"Wait for your turn."][data[11]])
	_last_issue = jam.latest


func _solo_note(c):
	_tone(c, notes[step])
	step += 1
	_reply = .44
	turn = 0 if step == 8 else 1 + (step % 2)


func _guest(c, dt):
	# The local accompanist is a cast member, never presented as a connected visitor.
	var d = c.demo
	if (not visiting or peer or d.district() != PLACES[page.place]
			or not is_instance_valid(d.player) or not c.visible):
		if is_instance_valid(_actor):
			_actor.hide()
		return
	var delta = d.player.global_position - page.target
	if delta.length() > 20. or delta.length() < .78:
		if is_instance_valid(_actor):
			_actor.hide()
		return
	if not is_instance_valid(_actor):
		_actor = preload("res://showcase/v4/neighbour.gd").new()
		d.add_child(_actor)
		_actor.fit(d.orchestra, 0, _look)
		_actor.scale = Vector3.ONE * .76
	_clock += dt
	var wave = _bounce > 0. or (step == 0 and fposmod(_clock, 5.) < 1.1)
	var pose = [PLACES[page.place], page.target, atan2(delta.x, delta.z) - PI, wave]
	_actor.follow(dt, pose, false, fposmod(_clock, 12.) if step == 8 else -1.)


func update(c, dt):
	var d = c.demo
	if not d or d._closing or not is_instance_valid(d.player):
		return
	_left = maxf(0., _left - dt)
	_retry_save = maxf(0., _retry_save - dt)
	_bounce = maxf(0., _bounce - dt)
	var j = d.stand.jam
	var live = d.daybook.club_live(d) and j.outing.size() == 12
	var index = d.daybook.day(d)
	if index != day or j != _last_link or _live != live:
		if _last_link != j:
			_ring_after = 0.
		_last_link = j
		_live = live
		_choose(c, index)
	if live:
		_read(c, j)
	else:
		arrival = int(d.district() == PLACES[page.place]
			and d.player.global_position.distance_to(page.target) <= page.radius)
		turn = 1 + (step % 2) if arrival and step < 8 else 0
		if turn == 2 and showing and not reverse:
			_reply -= dt
			if _reply <= 0.:
				_solo_note(c)
	if showing and not available(c):
		showing = false
	if not _ready_once and available(c):
		_ready_once = true
		# Leave the first errand clear. End and the pinned guide still work.
		var guiding = not d.stand.jam.net and c.table.mode == c.table.SOLO and (
			c.table.state.chapter == 0 or (c.table.state.chapter == 8 and c.table.state.cases < 6)
		)
		if not guiding and not peer and not _queue_count:
			notify("Today   ·   " + page.spot)
	_guest(c, dt)


func hint(c):
	if showing or (not c.cues.pinned and _left <= 0.) or not available(c):
		return ""
	var lead = _alert if _left > 0. else "Today   ·   " + page.spot
	return lead + "    /    " + c.Device.pick("End", "LB + Y") + "   Daily duet"


func handle(c, event):
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	var using_pad = event is InputEventJoypadButton
	var key = 0 if using_pad else (event.keycode if event.keycode else event.physical_keycode)
	var pad = event.button_index if using_pad else -1
	var toggle = key == KEY_END or (pad == JOY_BUTTON_Y
		and Input.is_joy_button_pressed(event.device, JOY_BUTTON_LEFT_SHOULDER))
	if (not showing and not toggle) or not available(c):
		showing = false
		return false
	if not event.is_pressed() or event.is_echo():
		return showing and event.is_echo()
	_pad = using_pad
	if toggle or key in [KEY_ESCAPE, KEY_F4] or pad == JOY_BUTTON_B:
		showing = not showing if toggle else false
		reverse = false
		visiting = visiting or showing
		_left = 0.
		return key != KEY_F4
	var flip = key == KEY_TAB or pad == JOY_BUTTON_RIGHT_SHOULDER
	if flip:
		reverse = not reverse
	if flip or reverse:
		return true
	var button = 0
	var pitch = [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN].find(key)
	if using_pad:
		pitch = [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP,
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN].find(pad)
	if _live and (key == KEY_J or pad == JOY_BUTTON_X):
		button = 2 if phase in [1, 2, 3, 4] else 1
	elif _live and peer and (key == KEY_N or pad == JOY_BUTTON_Y):
		button = 5
	elif key in [KEY_ENTER, KEY_KP_ENTER] or pad == JOY_BUTTON_A:
		if phase in [4, 5]:
			showing = false
		elif phase == 2 and arrival == 2:
			button = 3
			c.signal_time = 1.2
		elif step == 8 and arrival and (not peer or arrival == 2):
			if _live:
				button = 4
			else:
				phase = 5
				_seal()
		else:
			showing = false
	elif pitch >= 0 and turn == 1 and step < 8:
		if _live:
			button = pitch + 6
		elif pitch == notes[step]:
			_solo_note(c)
		else:
			notify("Try the arrow in the ring.")
	if button and not c.demo.stand.jam.daily_key:
		c.demo.stand.jam.daily_key = button
	return true


# gdlint: disable=max-returns
func _cue(c):
	var action = "A" if _pad else "Enter"
	if _left > 0. and (_alert.begins_with("Try") or _alert.begins_with("Stamp")):
		return _alert
	if phase in [4, 5]:
		return action + "   Close"
	if phase == 2 and arrival == 2:
		return "Wait for a wave." if flags & 1 else action + "   Wave to Player %d" % peer
	if not arrival:
		if c.demo.district() != PLACES[page.place]:
			return "Close now. Open this ticket at the spot."
		var v = page.target - c.demo.player.global_position
		var local = c.demo.player.camera.global_basis.inverse() * v
		var way = "Go ahead"
		if local.z > 0.:
			way = "Turn around"
		elif absf(local.x) > absf(local.z) * .3:
			way = "Go left" if local.x < 0. else "Go right"
		if absf(v.y) > 2.5 and Vector2(v.x, v.z).length() < 3.:
			way = "Go up" if v.y > 0. else "Go down"
		return "%s   •   %d m" % [way, ceili(v.length())]
	if peer and arrival < 2:
		return "Wait here for Player %d." % peer
	if step == 8:
		return "Wait for your pal." if flags & 4 else action + "   Get your stamp"
	if turn == 2:
		return ("Player %d" % peer if peer else _singer) + " plays now."
	return ("D-pad" if _pad else "Arrow keys") + "    •    Tap the arrow in the ring."


# gdlint: enable=max-returns
func _line(c, at, words, color, size, limit):
	var face = ThemeDB.fallback_font
	var measured = face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var fit = mini(size, floori(size * limit / maxf(1., measured)))
	c.line(at, words, color, fit, limit + 4.)


func paint(c):
	var scale = minf(1.28, minf(c.size.x / 670., c.size.y / 480.))
	c.draw_set_transform(c.size * .5, 0., Vector2.ONE * scale)
	var rect = Rect2(-313, -211, 626, 422)
	c.draw_rect(Rect2(-308, -202, 626, 422), Color("070514a0"))
	c.draw_rect(rect, PAPER)
	c.draw_rect(rect.grow(-6), INK, false, 2.)
	c.draw_rect(rect.grow(-10), INK, false, 1.)
	c.draw_rect(Rect2(-297, -195, 594, 43), INK)
	_line(c, Vector2(-224, -168), "%02d  %s" % [page.date, MONTH[page.month-1]], GOLD, 19, 114)
	c.draw_string(c.FONT, Vector2(-150, -167), "The Daily Duet",
		HORIZONTAL_ALIGNMENT_CENTER, 300, 24, PAPER)
	var total = _album.get_section_keys("marks").size() if _album.has_section("marks") else 0
	_line(c, Vector2(221, -168), "%d  /  365" % total, GOLD, 17, 120)
	if reverse:
		var at = c.demo.stand.jam.minute if _live else c.demo.daybook.local_minute()
		Town.paint(self, c, at)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var done = phase in [4, 5]
	var play = arrival and (not peer or arrival == 2) and phase != 2
	var title = STOPS[page.place]
	if c.demo.district() != PLACES[page.place]:
		title = "Go to " + title
	var task = page.invitation
	var tip = page.lead
	var sign = page.sign
	if done:
		title = "You did it!"
		task = "You got a stamp."
		tip = "Come back for a new song."
		sign = "stamp"
	elif play:
		title = "Your turn!" if turn == 1 else "Listen!"
		task = "Match the arrow." if turn == 1 else "Wait for your turn."
		tip = "%d of 8 notes" % step
		sign = "note"
		if step == 8:
			title = "Song done!"
			task = "Get your stamp."
			tip = "Stay here till you both stamp." if peer else "Save it in your book."
			sign = "stamp"
	elif arrival:
		title = "You’re here!"
		task = "Wave to start." if arrival == 2 else "Stay at this spot."
		tip = "You both need to wave." if arrival == 2 else "Stand close to your pal."
		sign = "pal"
	Sign.new(c, Vector2(-211, -72), 56.).paint(sign)
	_line(c, Vector2(64, -104), title, TEAL, 25, 417)
	_line(c, Vector2(64, -69), task, INK, 21, 417)
	_line(c, Vector2(64, -37), tip, INK, 18, 423)
	for i in 37:
		c.draw_circle(Vector2(-288 + i * 16, 1), 1.35, LACQUER)
	var cast = "Guest    •    " + _singer
	if peer:
		cast = "Your pal    •    Player %d" % peer
	elif phase == 1:
		cast = "Finding a pal…   You can play now."
	elif _live:
		cast = "A pal wants to play!" if _queue_count else "Play alone or with a pal."
	_line(c, Vector2(0, 31), cast, TEAL, 17, 554)
	if not play or done:
		_route(c, done)
	else:
		_notes(c)
	_line(c, Vector2(0, 124), _cue(c), LACQUER, 19, 565)
	c.draw_line(Vector2(-280, 141), Vector2(280, 141), INK)
	var keys = ("B" if _pad else "End") + "   Close"
	if _live:
		var join = "Leave" if phase in [1, 2, 3, 4] else "Find a pal"
		keys = ("X" if _pad else "J") + "   " + join + "     ·     " + keys
		if peer:
			keys = ("Y" if _pad else "N") + "   New pal     ·     " + keys
	keys = ("RB" if _pad else "Tab") + "   Flip     ·     " + keys
	_line(c, Vector2(0, 175), keys, INK, 17, 568)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func _route(c, done):
	var labels = ["Go", "Play", "Stamp"]
	for i in 3:
		var x = -196 + i * 174
		if i:
			var start = Vector2(x-55, 73)
			c.draw_line(start, start + Vector2(18,0), LACQUER, 2.)
			c.draw_polyline([start+Vector2(12,-6), start+Vector2(18,0),
				start+Vector2(12,6)], LACQUER, 2.)
		Sign.new(c, Vector2(x, 73), 21.).paint(["arrow", "note", "stamp"][i])
		var active = (i == 2 if done else i == 0)
		_line(c, Vector2(x+57, 80), labels[i], LACQUER if active else INK, 18, 72)


func _notes(c):
	for i in 8:
		var p = Vector2((i - 3.5)*62., 74)
		var color = TEAL if i < step else LACQUER if i == step else INK
		if i < step or i == step and turn:
			c.draw_circle(p, 21., color)
		if i == step and turn == 1:
			c.draw_arc(p, 25., 0., TAU, 40, color, 1.8, true)
		if i == step-1 and _bounce and turn != 1:
			c.draw_arc(p, 30. - 18.*_bounce, 0., TAU, 40, TEAL, 1.5, true)
		c.line(p + Vector2.DOWN * 7., ARROWS[notes[i]],
			PAPER if i < step or i == step and turn else color, 24, 42)
