extends RefCounted
## Open House is a voluntary bill, tucked away when a player is busy.
## The club supplies the score and filters attendance for each visitor.
const BOOTHS = [
	"WYRM-STACK", "Paper Jam", "Lily’s Midway", "¡Relevo!", "Brass Orbit", "Sand-Glass Memory", "Postmaster’s Trial", "Run the Car"
]
const LOCATION = [
	"West • Keys", "West • front", "East • Otis", "West • shoes", "East • shoes", "East • Moth", "West • Mail", "East • Pawn"
]
const HOUSE = "open-house.txt"
var showing = false
var gigs = preload("res://showcase/v4/sit_in_bill.gd").new()
var waiting = false
var host = ""
var flash = ""
var until = 0.
var _owner
var _last = PackedByteArray()
var _rings = 0
var _moths = 0
var _post = 0
var _lifts = 0
var _pad = false
var _down = 0
var _echo = 0.


func preferred():
	var venue = OS.get_executable_path().get_base_dir().path_join(HOUSE)
	if not host and FileAccess.file_exists(venue):
		var label = FileAccess.get_file_as_string(venue).strip_edges().to_lower()
		if valid(label):
			host = label
	return host


func valid(address):
	if not address or address.length() > 80:
		return false
	if address.is_valid_ip_address():
		return not ":" in address
	for part in address.split("."):
		if not part or part.length() > 63 or part.begins_with("-") or part.ends_with("-"):
			return false
		for ch in part.to_lower():
			if ch not in "abcdefghijklmnopqrstuvwxyz0123456789-":
				return false
	return true


func edit(c, event, key):
	if key == KEY_ESCAPE:
		c.open_form = false
		c.input_ip = false
		c.table.message = ""
	elif key == KEY_BACKSPACE:
		host = host.left(maxi(0, host.length() - 1))
	elif key in [KEY_ENTER, KEY_KP_ENTER]:
		var address = host if host else "127.0.0.1"
		if not valid(address):
			c.table.message = "Check the venue address"
			return
		c.menu = c.demo.stand.begin(c.demo, false, address, "", 29442, "*", true, {}, true) != OK
		c.open_form = c.menu
		c.input_ip = c.menu
		c.consult = 5.
	elif event.unicode > 0 and host.length() < 80:
		var ch = String.chr(event.unicode).to_lower()
		if ch in "abcdefghijklmnopqrstuvwxyz0123456789-.":
			host += ch


func invitation(c, mid):
	c.line(mid + Vector2.UP * 65, "OPEN HOUSE     /     1–16", c.JADE, 19)
	c.line(mid + Vector2.UP * 34, "Meet new players   •   No code   •   Voice off")
	c.line(mid + Vector2.UP * 6, "Type the club address or leave it blank to play here.", c.CREAM, 15)
	var label = host.right(42) + "_" if host else "Local club on this PC"
	c.line(mid + Vector2.DOWN * 35, label, c.JADE, 20)
	c.line(mid + Vector2.DOWN * 77, "Enter   Join     •     Backspace   Edit     •     Esc   Back")
	c.line(mid + Vector2.DOWN * 108, "People can see your character and actions.", c.CORAL, 15)


func _note(band, pitch):
	if band.receiver.size() <= pitch:
		return
	var cue = band.receiver[pitch]
	if cue:
		cue.play()


func _announce(jam, text):
	flash = text
	until = jam.age + 5.


func update(band):
	var jam = band.jam
	if jam != _owner:
		_owner = jam
		gigs = gigs.get_script().new()
		showing = false
		waiting = false
		_last.clear()
		_rings = 0
		_moths = 0
		_post = 0
		_lifts = 0
		until = 0.
	if not band.dedicated or not jam.open_house or jam.social.size() != 32:
		return
	var now = jam.social
	if _last.is_empty():
		_announce(jam, "Open House    •    %d here    •    Home   See who’s playing" % now[4])
	elif now[5] != _last[5] and now[5] == 1:
		waiting = false
		_announce(jam, "Street Chorus    •    Home   Join the next race")
	elif now[5] == 2 and now[7] and now[9] != _last[9]:
		_note(band, (now[9] % 8) if now[9] > _last[9] else 8)
		_down = 1 if now[9] > _last[9] else -1
		_echo = jam.age + .24
	elif now[5] == 3 and _last[5] != 3 and now[7]:
		_announce(jam, _result(jam, now))
		_note(band, 7 if now[11] else 2)
	for i in 4:
		if now[i] and (_last.is_empty() or not _last[i]):
			_announce(jam, "%s   •   %s   •   Home   Arcade bill" % [BOOTHS[i], _chairs(now[i])])
	if jam.orbit_opening and not _rings:
		_announce(jam, "Brass Orbit   •   %s   •   Home   Arcade bill" % _chairs(jam.orbit_opening))
	_rings = jam.orbit_opening
	if jam.memory_opening and not _moths:
		_announce(jam, "Gilded Moth   •   %s   •   Home   Arcade bill" % _chairs(jam.memory_opening))
	_moths = jam.memory_opening
	if jam.post_opening and not _post:
		_announce(jam, "Postmaster   •   %s   •   Home   Arcade bill" % _chairs(jam.post_opening))
	_post = jam.post_opening
	if jam.lift_opening and not _lifts:
		_announce(jam, "Run the Car   •   %s   •   Home   Arcade bill" % _chairs(jam.lift_opening))
	_lifts = jam.lift_opening
	if not jam.social_key:
		waiting = jam.queued_chorus
	var alert = gigs.update(jam)
	if jam.kind == jam.PITCH and jam.direction:
		gigs.page = false
	if alert:
		_announce(jam, alert)
	_last = now.duplicate()


func _chairs(value):
	return "%d / %d playing" % [value & 15, value >> 4]


func _result(jam, s):
	var who = s.decode_u32(12)
	var lead = "Draw" if not who else "Player %d leads" % who
	if s[8] == 1:
		lead = "Practice"
	elif who == jam.seat:
		lead = "You win"
	return "%s   •   %d/16   •   %s" % [
		lead, s[9], "House in harmony!" if s[11] else "Try for 10 each"
	]


func ready(c):
	var band = c.demo.stand
	if not band.dedicated or not band.jam.open_house or not band.jam.seat:
		return false
	var jam = band.jam
	return (jam.social.size() == 32 and not c.menu and not c.tucked()
		and not jam.at_cabinet() and not jam.desk.state and not jam.dreams.active()
		and not jam.billiards.active and not jam.workshop and not jam.studio.active
		and not jam.concert.reserved() and not jam.post.booth and not jam.shelf)


func handle(c, event):
	if not ready(c):
		showing = false
		return false
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	_pad = event is InputEventJoypadButton
	var key = 0 if _pad else (event.keycode if event.keycode else event.physical_keycode)
	var pad = event.button_index if _pad else -1
	var toggle = key == KEY_HOME or pad == JOY_BUTTON_LEFT_STICK
	if (not showing and not toggle) or not event.is_pressed() or event.is_echo():
		return false
	if toggle or key in [KEY_ESCAPE, KEY_F4] or pad == JOY_BUTTON_B:
		showing = not showing if toggle else false
		return key != KEY_F4
	var jam = c.demo.stand.jam
	var s = jam.social
	if gigs.handle(jam, key, pad) or jam.social_key or jam.sets.action:
		return true
	if key in [KEY_ENTER, KEY_KP_ENTER] or pad == JOY_BUTTON_A:
		if jam.sets.mine >= 0:
			gigs.page = true
		else:
			var cancel = waiting or (s[7] and s[5] in [1, 2])
			jam.social_key = 2 if cancel else 1
			waiting = not cancel and s[5] in [2, 3]
	elif s[7] and s[5] == 2:
		if key == KEY_LEFT or pad == JOY_BUTTON_DPAD_LEFT:
			jam.social_key = 3
		elif key == KEY_RIGHT or pad == JOY_BUTTON_DPAD_RIGHT:
			jam.social_key = 4
	return true


func paint(c, top):
	if not ready(c):
		return false
	var jam = c.demo.stand.jam
	var s = jam.social
	if jam.sets.mine >= 0 and (not showing or gigs.page) and (showing or not c.cues.pinned):
		gigs.live(c, jam, _pad, showing)
		return true
	if not showing:
		if (c.cues.pinned or jam.direction or jam.age >= until
				or jam.notice and jam.age < jam.until_time):
			return false
		c.plate(Rect2(top - Vector2(259, 10), Vector2(518, 42)))
		c.line(top + Vector2.DOWN * 17, flash, c.JADE, 16, 492)
		return true
	var center = c.size * .5
	var scale = minf(1.22, minf(c.size.x / 675., c.size.y / 464.))
	c.draw_set_transform(center, 0., Vector2.ONE * scale)
	c.plate(Rect2(-312, -211, 624, 422))
	if gigs.page and jam.sets.data.size() == jam.sets.BYTES and jam.sets.mine < 0:
		gigs.directory(c, jam, _pad)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		return true
	c.heading(Vector2(0, -168), "Vantry   •   Open House")
	c.line(Vector2(0, -140), "%d here    •    You are %d    •    F4 then %s   Report or block" % [
		s[4], jam.seat, "X" if _pad else "R"], c.JADE, 16)
	var openings = [s[0], s[1], s[2], s[3]]
	if jam.orbit_enabled:
		openings.append(jam.orbit_opening)
	if jam.memory_enabled:
		openings.append(jam.memory_opening)
	if jam.post_enabled:
		openings.append(jam.post_opening)
	if jam.lift_enabled:
		openings.append(jam.lift_opening)
	for i in openings.size():
		var y = -120 + i * (15 if openings.size() == 8 else 17)
		var seats = openings[i]
		var info = _chairs(seats) if seats else "—"
		c.line(Vector2(-181, y), BOOTHS[i], c.CREAM, 15, 208)
		c.line(Vector2(26, y), LOCATION[i], c.CORAL, 15, 173)
		c.line(Vector2(196, y), info, c.JADE, 15, 152)
	c.line(Vector2(0, 4), "A   Play     •     X   Join   (RB for ¡Relevo!)" if _pad else
		"E   Play     •     F9   Join", c.JADE, 15)
	c.draw_line(Vector2(-273, 16), Vector2(273, 16), Color("b98351"), 1.)
	_chorus(c, jam, s)
	var byline = c.newsroom.line(c, true, _pad)
	if byline:
		c.line(Vector2(0, 190), byline, c.JADE, 15, 578)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	return true


func _chorus(c, jam, s):
	var banner = ["Open call", "Starts in", "On air", "Finale"][s[5]]
	if s[5]:
		banner += "   %ds" % s[6]
	c.line(Vector2(0, 48), "STREET CHORUS     •     " + banner, c.CREAM, 19)
	if s[5] >= 2:
		for i in 16:
			var x = (i - 7.5) * 33.
			var hit = i < s[9]
			var ink = c.JADE if hit else Color("46354b")
			if s[7] and s[9] == i:
				ink = c.CORAL if _down < 0 and _echo > jam.age else c.CREAM
			c.draw_circle(Vector2(x, 79), 14., ink)
			c.line(Vector2(x, 85), "←" if s[16+i] == 1 else "→", c.INK if hit or ink == c.CREAM
				else c.CREAM, 19, 28)
	else:
		c.line(Vector2(0, 85), "Race through 16 arrows. A wrong note costs one step.", c.CREAM, 16)
	var stats = "%d in chorus   •   Average 10 for a house win" % s[8]
	if s[5] == 2:
		stats = "%d playing     •     You %d     /     Best %d     •     Aim for 10 each" % [
			s[8], s[9], s[10]]
	if s[5] == 3:
		stats = _result(jam, s)
	c.line(Vector2(0, 120), stats, c.JADE, 17)
	var act = "Join" if s[5] <= 1 else "Join next"
	if waiting:
		act = "Queued • Cancel"
	elif s[7] and s[5] != 3:
		act = "Leave round"
	var buttons = ("A   %s    ← →   Play    RB   Sit In    B   Back" if _pad
		else "Enter   %s    ← →   Play    Tab   Sit In    Home   Back")
	c.line(Vector2(0, 165), buttons % act, c.CREAM, 16, 566)
