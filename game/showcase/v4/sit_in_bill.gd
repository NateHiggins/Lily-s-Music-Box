extends RefCounted
## A second leaf in the Open House bill. Conduct from a narrow strip
## once seated so that the band, the gloves and the street stay in shot.
const Sign = preload("res://showcase/v4/park_signs.gd")
const Device = preload("res://showcase/input_device.gd")
const Pit = preload("res://showcase/v4/pit.gd")
const TITLES = ["", "First call", "The answer", "All together"]
var page = false
var cursor = 0
var previous = PackedByteArray()
var previous_seat = -1
var message = ""
var expires = 0.


func inform(jam, text):
	message = text
	expires = jam.age + 3.


func update(jam):
	var sets = jam.sets
	var s = sets.data
	if s.is_empty():
		previous.clear()
		previous_seat = -1
		return ""
	var note = ""
	if previous_seat < 0 and sets.mine >= 0:
		page = true
		cursor = 0
	elif previous_seat >= 0 and sets.mine < 0:
		if previous[previous_seat] == 3:
			note = "Song over   •   Your notes are back"
		else:
			note = "Set over   •   Your notes are back"
		page = false
	if sets.refusal:
		sets.refusal = false
		inform(jam, "No seat   •   Finish your game or check the list")
	for i in range(0, sets.BYTES, sets.WIDTH):
		if (sets.mine < 0 and sets.needs_partner(s, i)
				and not sets.needs_partner(previous, i)):
			note = "One part open   •   %s   /   " % sets.VENUES[floori(i / sets.WIDTH)] + Device.pick("Home → Tab", "L3 → RB")
		if s[i] == 1 and sets.mine < 0 and (previous.is_empty() or previous[i] == 0):
			var spot = sets.VENUES[floori(i / 24.)]
			note = "Sit In   •   %s   /   " % spot + Device.pick("Home → Tab", "L3 → RB")
	previous = s.duplicate()
	previous_seat = sets.mine
	return note


func handle(jam, key, pad):
	var sets = jam.sets
	if key == KEY_TAB or pad == JOY_BUTTON_RIGHT_SHOULDER:
		page = not page
		return true
	if not page:
		return false
	if sets.action or jam.social_key:
		return true
	var enter = key in [KEY_ENTER, KEY_KP_ENTER] or pad == JOY_BUTTON_A
	if sets.mine >= 0:
		if key == KEY_BACKSPACE or pad == JOY_BUTTON_Y:
			sets.action = sets.LEAVE
		elif sets.data[sets.mine] == 2:
			_play(jam, key, pad)
	elif enter:
		var choice = sets.available(jam)
		if choice and not jam.queued_chorus:
			sets.action = choice
			expires = 0.
		else:
			inform(jam, hint(jam, pad >= 0))
	return true


func _play(jam, key, pad):
	if key == KEY_9 or pad == JOY_BUTTON_X:
		jam.instrument = (jam.instrument + 1) % 4
	elif key == KEY_0:
		jam.pattern = 0
	elif key >= KEY_1 and key <= KEY_8:
		cursor = key - KEY_1
		jam.pattern ^= 1 << cursor
	elif pad == JOY_BUTTON_DPAD_RIGHT or key == KEY_RIGHT:
		cursor = (cursor + 1) % 8
	elif pad == JOY_BUTTON_DPAD_LEFT or key == KEY_LEFT:
		cursor = (cursor + 7) % 8
	elif pad == JOY_BUTTON_A or key == KEY_SPACE:
		jam.pattern ^= 1 << cursor


func hint(jam, pad):
	var sets = jam.sets
	var local = sets.local_index(jam)
	if local < 0:
		return "Go to a place on this list to play"
	if jam.queued_chorus or jam.social[7] and jam.social[5] in [1, 2]:
		return "Finish Street Chorus or leave it on page 1"
	if jam.tuned or jam.offer or jam.playback or jam.direction:
		return "End your turn or go back to live music"
	var go = "A" if pad else "Enter"
	if sets.data[local] == 0:
		return go + "   Start a band here   •   Others can join"
	if sets.needs_partner(sets.data, local):
		return ("Walk within 6 m to play" if sets.distance(jam, local) > sets.RADIUS
			else go + "   Play the missing part")
	if sets.data[local] != 1:
		return "Band playing   •   F7   Dance nearby"
	return ("Get within 6 m of the band to join" if sets.distance(jam, local) > sets.RADIUS
		else go + "   Join the band   •   Stay close")


func _range(jam, i):
	var gap = jam.sets.distance(jam, i)
	if gap < 1.:
		return "Here"
	var delta = jam.sets.centre(jam.sets.data, i) - jam.here[1]
	var local = delta.rotated(Vector3.UP, -jam.here[2])
	var angle = roundi(atan2(local.x, -local.z) * 4. / PI)
	var direction = ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"][posmod(angle, 8)]
	return "%s  %d m" % [direction, ceili(gap)]


func directory(c, jam, pad):
	var sets = jam.sets
	var s = sets.data
	Sign.new(c, Vector2(-253, -166), 21.).paint("keys")
	Sign.new(c, Vector2(253, -166), 21.).paint("duet")
	c.heading(Vector2(0, -168), "Sit In    •    Open House")
	c.line(Vector2(0, -138), "Walk to a band or start one here", c.JADE, 16)
	var local = sets.local_index(jam)
	for n in sets.VENUES.size():
		var i = n * sets.WIDTH
		var y = -96 + n * 31
		var here = local == i
		if here:
			c.draw_rect(Rect2(-274, y-20, 548, 27), Color("43303a"))
		var state = ["Open stage", "Join now", "Playing", "Finale"][s[i]]
		var detail = "You are here" if here else ""
		if s[i]:
			if sets.needs_partner(s, i):
				state = "One part open"
			else:
				state += "   •   %d" % s[i+1]
			detail = "%ds" % s[i+2]
			if here:
				detail += "    " + _range(jam, i)
		c.line(Vector2(-176, y), sets.VENUES[n], c.CREAM, 17, 180)
		c.line(Vector2(13, y), state, c.JADE if s[i] else Color("c2afa6"), 16, 175)
		c.line(Vector2(184, y), detail, c.CREAM, 15, 170)
	c.draw_line(Vector2(-273, 81), Vector2(273, 81), Color("b98351"), 1.)
	c.line(Vector2(0, 112), "2–16 players   •   Match 3 tunes   •   2 bars each",
		c.CREAM, 16)
	c.line(Vector2(0, 144), message if expires > jam.age else hint(jam, pad), c.JADE, 17, 563)
	c.line(Vector2(0, 178), "RB   Arcade      B   Close" if pad else
		"Tab   Arcade & Chorus      Home   Close", c.CORAL, 15)


func live(c, jam, pad, opened):
	var sets = jam.sets
	var i = sets.mine
	var s = sets.data
	var scale = minf(1.15, c.size.x / 652.)
	var y = 113 if s[i] == 2 else 75
	c.draw_set_transform(Vector2(c.size.x * .5, 12), 0., Vector2.ONE * scale)
	c.plate(Rect2(-312, 0, 624, y))
	var part = TITLES[s[i+3]]
	var team = "%d of %d in tune" % [s[i+22], s[i+1]]
	var exit = "Y   Leave" if pad else "Backspace   Leave"
	if not opened:
		exit = "L3   Controls" if pad else "Home   Controls"
	if s[i] == 1:
		var call = "Waiting for players" if s[i+1] == 1 else "Starting in"
		c.line(Vector2(0, 30), "SIT IN    •    %d here    •    %s   %ds" % [
			s[i+1], call, s[i+2]], c.CREAM, 17)
		c.line(Vector2(0, 55), "Stand close   •   Match the notes for 2 bars   /   " + exit,
			c.JADE, 15)
	elif s[i] == 3:
		c.line(Vector2(0, 30), "CURTAIN    •    You played all 3 tunes!", c.CREAM, 18)
		c.line(Vector2(0, 54), "%d players   •   Set ends in %ds   /   %s" % [
			s[i+1], s[i+2], exit], c.JADE, 15)
	else:
		if sets.needs_partner(s, i):
			team = "Waiting for a partner"
		c.line(Vector2(0, 27), "%d / 3    %s    •    %s    •    %ds" % [
			s[i+3], part, team, s[i+2]], c.CREAM, 17)
		_score(c, jam, s[i+20], s[i+21], s[i+23], opened)
		var help = "1–8   Notes on/off     9   Instrument     0   Clear"
		if pad and not opened:
			help = "Match your notes to the lights"
		elif pad:
			help = "← →   Pick    A   On/off    X   Instrument"
		if sets.needs_partner(s, i):
			help = "Keep your part. A player can join here."
		c.line(Vector2(0, 96), help + "     /     " + exit, c.CREAM, 15, 580)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func _score(c, jam, voice, mask, held, opened):
	var match_voice = jam.instrument == voice
	c.line(Vector2(-201, 52), "Play " + Pit.NAMES[voice], c.CREAM, 16, 160)
	c.line(Vector2(-201, 72), "Now " + Pit.NAMES[jam.instrument],
		c.JADE if match_voice else c.CORAL, 14, 155)
	var beat = floori(jam.clock / jam.STEP) % 8
	for i in 8:
		var pos = Vector2((i - 3.5) * 30, 56)
		var want = bool(mask & (1 << i))
		var hit = bool(jam.pattern & (1 << i))
		var colour = c.JADE if hit and want else c.CORAL if hit else Color("efbe71")
		c.draw_circle(pos, 12., colour if want or hit else Color("483641"))
		c.line(pos + Vector2.DOWN * 5, str(i+1), c.INK if want or hit else c.CREAM, 14, 22)
		# A small + or − above each wrong beat also works without colour.
		if want != hit:
			var mark = pos + Vector2.UP * 20
			c.draw_line(mark + Vector2.LEFT * 4, mark + Vector2.RIGHT * 4, colour, 2.)
			if want:
				c.draw_line(mark + Vector2.UP * 3, mark + Vector2.DOWN * 3, colour, 2.)
		if i == cursor and opened:
			c.draw_arc(pos, 14., 0, TAU, 20, c.CREAM, 1.5)
		if i == beat:
			c.draw_circle(pos + Vector2.DOWN * 18, 2.4, c.CREAM)
	var label = "Change instrument"
	if match_voice:
		label = "Keep the beat" if jam.pattern == mask else "+ Add   − Remove"
	c.line(Vector2(204, 53), label, c.JADE, 15, 153)
	for j in 16:
		c.draw_rect(Rect2(144 + j * 7.6, 62, 5., 7.), c.JADE if j < held else Color("54434d"))
