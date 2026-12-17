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
const Doors = preload("res://showcase/arcade_thresholds.gd")
var showing = false
var follow = -1
var phone = -1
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
var _last_phones = 0
var _phone_until = 0.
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


func update(band, city = null):
	var jam = band.jam
	if jam != _owner:
		_owner = jam
		follow = -1
		phone = -1
		gigs = gigs.get_script().new()
		showing = false
		waiting = false
		_last.clear()
		_rings = 0
		_moths = 0
		_post = 0
		_lifts = 0
		_last_phones = 0
		_phone_until = 0.
		until = 0.
	if not band.dedicated or not jam.open_house or jam.social.size() != 32:
		return
	if phone >= 0:
		if jam.dreams.active() or not city or city.district() not in ["street", "orison"] or phone > city.personal or phone == city.pending_reply:
			phone = -1
		elif not (jam.dreams.openings & (1 << phone)):
			_announce(jam, "Call closed at " + jam.dreams.DOORS[phone])
			phone = -1
	var closed := ""
	if follow >= 0 and _openings(jam)[follow] <= 0 and not jam.at_cabinet():
		closed = BOOTHS[follow]
	if follow >= 0 and (closed or jam.at_cabinet() or jam.where not in ["arcade", "street"]):
		follow = -1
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
	if closed:
		_announce(jam, closed + ("   •   Seat gone   •   L3   Pick again" if _pad else "   •   Seat gone   •   Home   Pick again"))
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


# The listing is public. Directions use only this camera and the cabinet
# anchors in the current hall, never another player's position.
func _openings(jam):
	var s = jam.social
	return [s[0], s[1], s[2], s[3],
		jam.orbit_opening if jam.orbit_enabled else -1,
		jam.memory_opening if jam.memory_enabled else -1,
		jam.post_opening if jam.post_enabled else -1,
		jam.lift_opening if jam.lift_enabled else -1]


# Keep the approach on the pavement until the player faces an opening.
# Only the entrance uses passage coordinates. The cabinets move with the hall.
func _street_stop(p: Vector3) -> Vector3:
	var front := Doors.FRONT
	if p.z < front or (p.x > Doors.WEST and p.x < Doors.EAST and p.z < 38.6):
		var aligned := absf(p.x - 14.) < 1.25
		return Vector3(14., 0., front + 1. if aligned else front - 1.5)
	var west := p.x < 14.
	var edge := Doors.WEST if west else Doors.EAST
	var step := 1. if west else -1.
	var centre := (Doors.REAR + (Doors.NEWS if west else Doors.PAWN)) * .5
	var pavement := edge - step * 1.5
	if p.z > Doors.REAR and (p.x - pavement) * step > .4:
		return Vector3(pavement, 0., p.z)
	if absf(p.z - centre) > .65:
		return Vector3(pavement, 0., centre)
	return Vector3(edge + step, 0., centre)


func directions(city):
	var result = {}
	var district = city.district()
	if district not in ["arcade", "street"]:
		return result
	var camera = city.get_viewport().get_camera_3d()
	if not is_instance_valid(camera):
		return result
	var right = Vector2(camera.global_basis.x.x, camera.global_basis.x.z).normalized()
	var forward = Vector2(right.y, -right.x)
	if district == "street":
		var passage = city.world.passage_region
		var feet = city.player.global_position
		var here = passage.to_local(feet)
		if absf(here.y) > 3.:
			return result
		var delta = passage.to_global(_street_stop(here)) - feet
		var road := Vector2(delta.x, delta.z)
		var bearing := Vector2(road.dot(right), -road.dot(forward)).normalized()
		for index in BOOTHS.size():
			result[index] = [bearing, roundi(road.length()), false]
		return result
	var hall = city.bar_scene.post.encore
	if hall.counter.mode >= 0:
		return result
	# A straight line from either side door cuts across shop walls.
	# Follow the cross aisle to the central promenade before turning.
	var feet_local: Vector3 = hall.to_local(city.player.global_position)
	var cross_aisle := feet_local.z > Doors.NEWS and feet_local.z <= Doors.REAR + .1 and absf(feet_local.x - 14.) > .85
	var bend := Vector3(14., 0., (Doors.REAR + (Doors.NEWS if feet_local.x < 14. else Doors.PAWN)) * .5)
	var links = city.stand.jam.cabinets
	for slot in hall.MARKS.size():
		var link = hall.counter.club_game(slot)
		if not link:
			continue
		var index = links.find(link)
		if index < 0 or index >= BOOTHS.size():
			continue
		var turn = cross_aisle and slot != hall.target
		var offset = hall.to_global(bend if turn else hall.MARKS[slot]) - city.player.global_position
		var ground = Vector2(offset.x, offset.z)
		var axis = Vector2(ground.dot(right), -ground.dot(forward))
		result[index] = [axis.normalized(), roundi(ground.length()), slot == hall.target, turn]
	return result


func _point(c, at, aim, radius):
	var ink = c.JADE if aim[2] else c.CORAL
	if aim[2] or aim[0].is_zero_approx():
		c.draw_circle(at, radius * .75, ink, false, 1.5, true)
		c.draw_circle(at, 1.6, ink)
		return
	var stem = aim[0] * radius
	var wing = stem.orthogonal() * .64
	c.draw_colored_polygon(PackedVector2Array([
		at + stem, at - stem + wing, at - stem * .45, at - stem - wing
	]), ink)


func _choose(c, delta):
	var bearings = directions(c.demo)
	var offers = _openings(c.demo.stand.jam)
	var choices = [-1]
	for i in _listed(c.demo):
		choices.append(BOOTHS.size() + i)
	for i in BOOTHS.size():
		if offers[i] > 0 and bearings.has(i):
			choices.append(i)
	var old = BOOTHS.size() + phone if phone >= 0 else follow
	var next = choices[posmod(maxi(0, choices.find(old)) + delta, choices.size())]
	phone = next - BOOTHS.size() if next >= BOOTHS.size() else -1
	follow = next if phone < 0 else -1


func _listed(city):
	var choices = []
	if city.district() not in ["street", "orison"]:
		return choices
	var link = city.stand.jam.dreams
	for i in link.DOORS.size():
		if i <= city.personal and i != city.pending_reply and link.openings & (1 << i):
			choices.append(i)
	return choices


func route(city):
	var jam = city.stand.jam
	if phone < 0 or _owner != jam or not jam.open_house or not jam.net or jam.dreams.active():
		return -1
	return phone if phone in _listed(city) else -1


func _hall_guide(c, top):
	var city = c.demo
	var house = city.street_scene.house
	var flat = house.FLATS[phone]
	var room = city.stand.jam.dreams.DOORS[phone]
	var here = house.to_local(city.player.global_position)
	var floor_here = clampi(roundi(here.y / house.H), 0, 5)
	var label = "Floor %d" % (flat[0] + 1)
	var goal = "Lift"
	if house.travel >= 0.:
		goal = "Riding"
	elif house.near_lift:
		if house.stops == flat[0] and floor_here != flat[0]:
			label = "A   Ride" if c.Device.pick("E", "A") == "A" else "E   Ride"
		elif floor_here != flat[0]:
			goal = "Pick floor %d" % (flat[0] + 1)
			label = "←   →"
		else:
			goal = "Find door"
	elif floor_here == flat[0]:
		goal = "Find door"
	elif here.x < -2.49 and here.z > 1.6:
		goal = "Upstairs" if flat[0] > floor_here else "Downstairs"
	c.plate(Rect2(top - Vector2(173, 10), Vector2(346, 42)))
	c.line(top + Vector2(-60, 17), room + "   •   " + goal, c.CREAM, 16, 204)
	c.line(top + Vector2(106, 17), label, c.JADE, 16, 107)
	return true


func _door_guide(c, top):
	var city = c.demo
	var camera = city.get_viewport().get_camera_3d()
	if not is_instance_valid(camera):
		return false
	var house = city.street_scene.house
	var target = house.gate + Vector3(0., 0., 1.6)
	var delta = target - city.player.global_position
	var right = Vector2(camera.global_basis.x.x, camera.global_basis.x.z).normalized()
	var road = Vector2(delta.x, delta.z)
	var axis = Vector2(road.dot(right), -road.dot(Vector2(right.y, -right.x)))
	var aim = [axis.normalized(), roundi(road.length()), house.door]
	var label = ("A   Enter" if _pad else "E   Enter") if house.door else "%d m" % maxi(1, aim[1])
	c.plate(Rect2(top - Vector2(173, 10), Vector2(346, 42)))
	_point(c, top + Vector2(-144, 11), aim, 9.)
	c.line(top + Vector2(-25, 17), "Orison   •   " + city.stand.jam.dreams.DOORS[phone], c.CREAM, 16, 195)
	c.line(top + Vector2(113, 17), label, c.JADE, 16, 77)
	return true


func _guide(c, top):
	var aim = directions(c.demo).get(follow)
	if not aim:
		follow = -1
		return false
	var label = ("A   Play" if _pad else "E   Play") if aim[2] else "%d m" % maxi(1, aim[1])
	c.plate(Rect2(top - Vector2(173, 10), Vector2(346, 42)))
	_point(c, top + Vector2(-144, 11), aim, 9.)
	var stop = "Vantry Arcade" if c.demo.district() == "street" else BOOTHS[follow]
	if aim.size() > 3 and aim[3]:
		stop = "Main aisle"
	c.line(top + Vector2(-25, 17), stop, c.CREAM, 16, 195)
	c.line(top + Vector2(113, 17), label, c.JADE, 16, 77)
	return true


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
		if key == KEY_ESCAPE or pad == JOY_BUTTON_B:
			follow = -1
			phone = -1
		showing = not showing if toggle else false
		return key != KEY_F4
	var jam = c.demo.stand.jam
	var s = jam.social
	if gigs.handle(jam, key, pad) or jam.social_key or jam.sets.action:
		return true
	if key in [KEY_UP, KEY_DOWN] or pad in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		_choose(c, -1 if key == KEY_UP or pad == JOY_BUTTON_DPAD_UP else 1)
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


func calls(city):
	var link = city.stand.jam.dreams
	var doors = PackedStringArray()
	for i in link.DOORS.size():
		if i <= city.personal and i != city.pending_reply and link.openings & (1 << i):
			doors.append(link.DOORS[i])
	return "Orison   •   Help at " + "  ".join(doors) if not doors.is_empty() else ""


func paint(c, top):
	if not ready(c):
		return false
	var jam = c.demo.stand.jam
	var s = jam.social
	if jam.sets.mine >= 0 and (not showing or gigs.page) and (showing or not c.cues.pinned):
		gigs.live(c, jam, _pad, showing)
		return true
	var phones = calls(c.demo)
	if jam.dreams.openings & ~_last_phones and phones:
		_phone_until = jam.age + 5.
	_last_phones = jam.dreams.openings
	if not showing:
		if route(c.demo) >= 0 and not jam.direction:
			if c.demo.district() == "orison":
				return _hall_guide(c, top)
			return _door_guide(c, top)
		var ringing = phones and jam.age < _phone_until and jam.age >= until
		if (c.cues.pinned or jam.direction or (follow < 0 and jam.age >= until and not ringing)
				or jam.notice and jam.age < jam.until_time):
			return false
		if follow >= 0:
			return _guide(c, top)
		c.plate(Rect2(top - Vector2(259, 10), Vector2(518, 42)))
		c.line(top + Vector2.DOWN * 17, phones if ringing else flash, c.JADE, 16, 492)
		return true
	var center = c.size * .5
	var scale = minf(1.22, minf(c.size.x / 675., c.size.y / 464.))
	c.draw_set_transform(center, 0., Vector2.ONE * scale)
	c.plate(Rect2(-312, -211, 624, 422))
	if gigs.page and jam.sets.data.size() == jam.sets.BYTES and jam.sets.mine < 0:
		gigs.directory(c, jam, _pad)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		return true
	if route(c.demo) >= 0:
		c.draw_rect(Rect2(-286, -190, 570, 30), Color("49324c"))
		c.line(Vector2(0, -168), "Orison   •   Follow to " + jam.dreams.DOORS[phone], c.JADE, 19)
	elif phones:
		c.line(Vector2(0, -168), phones + ("    •    RB   Join at phone" if _pad else "    •    F7   Join at phone"), c.CREAM, 19, 572)
	else:
		c.heading(Vector2(0, -168), "Vantry   •   Open House")
	c.line(Vector2(0, -140), "%d here    •    You are %d    •    F4 then %s   Report or block" % [
		s[4], jam.seat, "X" if _pad else "R"], c.JADE, 16)
	var openings = _openings(jam)
	var bearings = directions(c.demo)
	var can_follow = false
	var count = openings.size() - openings.count(-1)
	var y = -120
	for i in openings.size():
		var seats = openings[i]
		if seats < 0:
			continue
		var aim = bearings.get(i)
		var info = _chairs(seats) if seats else "—"
		if follow == i:
			c.draw_rect(Rect2(-286, y - 13, 570, 16), Color("49324c"))
		c.line(Vector2(-181, y), BOOTHS[i], c.CREAM, 15, 208)
		if aim and c.demo.district() == "street":
			can_follow = can_follow or seats > 0
			if follow == i:
				_point(c, Vector2(-37, y - 5), aim, 6.)
				c.line(Vector2(36, y), "Arcade  %d m" % maxi(1, aim[1]), c.CORAL, 15, 126)
			else:
				c.line(Vector2(26, y), LOCATION[i], c.CORAL, 15, 173)
		elif aim:
			_point(c, Vector2(-24, y - 5), aim, 6.)
			var hint = "Here" if aim[2] else "%d m" % maxi(1, aim[1])
			c.line(Vector2(26, y), hint, c.CORAL, 15, 78)
			can_follow = can_follow or seats > 0
		else:
			c.line(Vector2(26, y), LOCATION[i], c.CORAL, 15, 173)
		c.line(Vector2(196, y), info, c.JADE, 15, 152)
		y += 15 if count == 8 else 17
	var help = "A   Play     •     X   Join   (RB for ¡Relevo!)" if _pad else "E   Play     •     F9   Join"
	if can_follow or not _listed(c.demo).is_empty():
		help = "↑ ↓   Pick a call or game" if phones else "↑ ↓   Pick an open game"
		if follow >= 0 or phone >= 0:
			help += "     •     " + ("L3   Follow     B   Clear" if _pad else "Home   Follow     Esc   Clear")
	c.line(Vector2(0, 4), help, c.JADE, 15)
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
	if follow >= 0 or phone >= 0:
		buttons = "A   %s    ← →   Play    RB   Sit In" if _pad else "Enter   %s    ← →   Play    Tab   Sit In"
	c.line(Vector2(0, 165), buttons % act, c.CREAM, 16, 566)
