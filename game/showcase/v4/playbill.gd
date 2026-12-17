extends Control
## Live letterpress strip, two-player rhythm board and the dream dial.
const CREAM = Color("ffe3b0")
const JADE = Color("87e1c5")
const CORAL = Color("ff916e")
const INK = Color("100e1aee")
const FONT = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const Device = preload("res://showcase/input_device.gd")
const DREAM = preload("res://showcase/dream_reel.gd")
var card_consent = 0
var table
var menu = true:
	set(value):
		menu = value
		if not value:
			network_page = false
			pick_row = 0
			if saved_pointer >= 0:
				Input.mouse_mode = saved_pointer
				saved_pointer = -1
var cues = preload("res://showcase/v4/subtitles.gd").new()
var consult = 0.
var state_key = []
var opportunity = false
var last_landmark = -1
var rearm = 0.
var radio_call = preload("res://showcase/v4/switchboard.gd").new()
var daily = preload("res://showcase/v4/daily.gd").new()
var party = preload("res://showcase/v4/party_button.gd").new()


func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and table:
		party.reset(table)
		demo.turntable.cancel()
		demo.arranger.cancel()
		if demo.stand.dedicated:
			demo.stand.jam.phone.hang_up()
			demo.stand.jam.dreams.release()


func _pad_changed(id, attached):
	if not attached and demo and demo.stand.dedicated:
		demo.stand.jam.phone.hang_up()
		demo.stand.jam.dreams.release()
	if not attached and party.source == id:
		party.reset(table)


func pair_text(text):
	if demo.stand.dedicated and demo.stand.jam.dreams.active():
		return text.replace("F7", "RB") if demo.stand.jam.dreams.pad_used else text
	return party.label(text, demo)


func _ready():
	Input.joy_connection_changed.connect(_pad_changed)
	cues.bill = self
	add_child(cues)


var _bill_index = -1


# Viewport routes presses back to front. Temporary priority prevents the bag,
# venue or a nearby machine from acting on the same Tab, A, X or Y as the bill.
func _bill_priority():
	var layer = get_parent()
	var board = marquee.showing and visible and marquee.ready(self)
	# Harukiya also uses the arrows to change songs. During a commission
	# let the reporter file first. Leave exhibits and cabinets in charge.
	if marquee.showing and not board:
		marquee.showing = false
	var jam = demo.stand.jam
	var album = (visible and not menu and demo.stand.dedicated and jam.cards_ready
		and (jam.shelf or jam.card_offer()) and not tucked())
	if album or daily.showing or board or (visible and newsroom.priority(self)):
		if _bill_index < 0:
			_bill_index = layer.get_index()
		if layer.get_index() != demo.get_child_count() - 1:
			demo.move_child(layer, demo.get_child_count() - 1)
	elif _bill_index >= 0:
		marquee.showing = false
		demo.move_child(layer, mini(_bill_index, demo.get_child_count() - 1))
		_bill_index = -1


# Keep setup out of the first visit. Existing numeric shortcuts still work.
var network_page = false
var pick_row = 0
var saved_pointer = -1


func _front():
	return menu and not input_ip and not table.mode and not demo.stand.jam.net and not demo.stand.offline()


func _pointer():
	if _front() and visible:
		if saved_pointer < 0:
			saved_pointer = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif saved_pointer >= 0:
		Input.mouse_mode = saved_pointer
		saved_pointer = -1


func _rows():
	if network_page:
		return [
			[KEY_2, "Host a pair"], [KEY_3, "Join a pair"],
			[KEY_4, "Host a band"], [KEY_5, "Join a band"],
			[KEY_6, "Join a club"], [KEY_8, "Open House"], [KEY_ESCAPE, "Back"]
		]
	return [
		[KEY_1, "Play solo"], [KEY_F5, "My look"],
		[KEY_SLASH, "How to play"], [KEY_TAB, "Multiplayer   ·   Preview"],
		[KEY_F2, "Settings"], [KEY_ESCAPE, "Quit"]
	]


func _button_box(i):
	var step = 32 if network_page else 34
	return Rect2(size * .5 + Vector2(-166, -99 + step * i),
		Vector2(332, step - 4))


func _title(mid):
	heading(mid + Vector2.UP * 139, "Multiplayer Preview" if network_page else "Please Stay on the Line")
	line(mid + Vector2.UP * 113, "Use a trusted network. Bring your own host." if network_page
		else "A   N I C K E L ’ S   W O R T H   O F   T R O U B L E", JADE, 14)
	var rows = _rows()
	for i in rows.size():
		var box = _button_box(i)
		var selected = i == pick_row
		var tint = INK if selected else CREAM
		draw_rect(box, CREAM if selected else Color("30233b"))
		if selected:
			draw_rect(box.grow(1), Color("bc8447"), false, 1.)
		var center = box.get_center()
		line(center + Vector2.DOWN * 6, rows[i][1], tint, 17, 250)
		if selected:
			for side in [-1, 1]:
				var spot = center + Vector2.RIGHT * side * 144
				draw_rect(Rect2(spot - Vector2.ONE * 3, Vector2.ONE * 6), Color("994329"))
	if not network_page:
		line(mid + Vector2.DOWN * 122, ["Ride the train into town." if demo.negative.fresh and demo.roof_active else "Explore the city at your own pace.",
			"Choose your toon and outfit.", "See the controls and games.", "Play on a local network.",
			"Adjust the screen, sound and controls.", "Ask before closing the game."][pick_row], JADE, 16)
	line(mid + Vector2.DOWN * 155, table.message if table.message else Device.pick(
		"↑ ↓   Choose     ·     Enter   Select", "D-pad   Choose     ·     A   Select"), CORAL, 15, 550)


func _front_key(event):
	var rows = _rows()
	var k = 0
	if event is InputEventMouse:
		for i in rows.size():
			if _button_box(i).has_point(event.position):
				if event is InputEventMouseMotion and event.relative.length_squared() > 0:
					pick_row = i
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					pick_row = i
					k = KEY_ENTER
				break
	elif event is InputEventJoypadButton and event.pressed:
		k = {JOY_BUTTON_DPAD_DOWN: KEY_DOWN, JOY_BUTTON_DPAD_UP: KEY_UP,
			JOY_BUTTON_A: KEY_ENTER, JOY_BUTTON_B: KEY_ESCAPE}.get(event.button_index, 0)
	elif event is InputEventKey and event.pressed and not event.echo:
		k = event.keycode if event.keycode else event.physical_keycode
	if not k:
		return 0
	Device.observe(event)
	if k in [KEY_UP, KEY_DOWN]:
		pick_row = posmod(pick_row + (1 if k == KEY_DOWN else -1), rows.size())
		return -1
	if k in [KEY_ENTER, KEY_KP_ENTER]:
		k = rows[pick_row][0]
	if k == KEY_TAB or (network_page and k == KEY_ESCAPE):
		network_page = not network_page
		pick_row = 0 if network_page else 3
		return -1
	if k == KEY_ESCAPE:
		demo.confirm_quit()
		return -1
	if k == KEY_F2:
		demo.show_controls()
		return -1
	if k == KEY_SLASH:
		demo.show_park_guide()
		return -1
	if k in [KEY_3, KEY_5, KEY_6, KEY_8]:
		network_page = true
		pick_row = [KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_8].find(k)
	return k


func _process(dt):
	_pointer()
	daily.update(self, dt)
	marquee.update(demo.stand, demo)
	_bill_priority()
	consult = maxf(0., consult - dt)
	if not visible or menu:
		return
	var jam = demo.stand.jam
	# A doorway is scenery. Open the guide for progress, connection changes
	# or a newly reachable action, even if we never changed rooms.
	var key = [table.mode, table.connected, table.state.chapter, table.away, table.next_call()]
	# Start the short direction cue when feet touch down, after the fall.
	if table.mode == table.SOLO and table.state.chapter in [0, 3, 4, 8]:
		var street = demo.street_scene
		var walking = zone == "street" and is_instance_valid(street) and street.phase == street.Phase.WALK
		key.append(walking)
	if table.mode == table.SOLO and table.state.chapter in [4, 6]:
		key.append(station_mark)
	if jam.net:
		key = ["club", jam.seat, jam.message, jam.here[0] if jam.here else ""]
		if demo.stand.dedicated:
			key.append_array(
				[jam.direction, jam.kind, jam.billiards.sender, jam.record, jam.edition]
			)
	elif demo.stand.offline():
		key = ["lost", jam.message]
	if key != state_key:
		state_key = key
		consult = 5.
		rearm = 0.
	var walk = demo.memorial
	if walk.touring and not walk.hint.is_empty():
		consult = maxf(consult, 1.)
	if walk.nearest != last_landmark:
		last_landmark = walk.nearest
		if last_landmark >= 0:
			consult = maxf(consult, 5.)
	var ready_now = not jam.net and table.connected and actionable()
	if ready_now:
		if not opportunity and rearm <= 0.:
			consult = maxf(consult, 3.8)
		rearm = .85
	else:
		rearm = maxf(0., rearm - dt)
	opportunity = ready_now


func actionable():
	match table.state.chapter:
		0:
			return table.can_lift(table.seat)
		1:
			return table.paired("shop", 2.75)
		2:
			return table.can_deliver(table.seat) and not _register_behind()
		4:
			return zone == "overlook" and table.paired("overlook", 14.)
		5:
			return zone == "overlook" and table.paired("overlook", 14.) and table.players[table.seat][4]
		8:
			return box_near or table.joint_call() >= 0
	return false


func reading():
	return cues.pinned or consult > 0.


func private_card(reel):
	return (
		reel.visible
		and not reel.practice
		and (reel.stage == "reply" or (reel.stage == "end" and reel.result))
	)


func sky_key():
	if demo.skywatch.pad_available(demo):
		return Device.pick("L", "D-pad Up")
	return "L"


func shared_card():
	if demo.stand.dedicated:
		var dreams = demo.stand.jam.dreams
		return dreams.active() and dreams.line.ready == 3
	return table.line.ready == 3 and not table.line.done and table.joint_call() >= 0


func tucked():
	return (
		demo.atelier.visible
		or (is_instance_valid(demo.errands) and demo.errands.bag.visible)
		or (demo.roof_active and (demo._scoping or demo._roof_panel.visible))
		or (is_instance_valid(demo.street_scene) and demo.street_scene.house.reel.visible)
	)


var address = ""
var code = ""
var open_form = false
var newsroom = preload("res://showcase/v4/press_call.gd").new()
var marquee = preload("res://showcase/v4/open_marquee.gd").new()
var joining_jam = false
var club = false
var entering_code = false
var input_ip = false
var demo
var zone = ""
var signal_time = 0.
var peer_hint = ""
var bearing = ""
var station_cue = ""
var station_mark = Vector3.INF
var elapsed = 0.
var box_near = false
var art = preload("res://showcase/v4/line_art.gd").new()


func line(at, text, color = CREAM, size = 17, width = 600):
	draw_string(
		ThemeDB.fallback_font,
		at - Vector2(width * .5, 0),
		text,
		HORIZONTAL_ALIGNMENT_CENTER,
		width,
		size,
		color
	)


func plate(rect):
	draw_rect(rect, INK)
	draw_rect(rect.grow(-4), Color("b98351"), false, 1.2)
	draw_rect(rect.grow(-8), Color("765335"), false, 1.)
	for corner in [
		rect.position,
		rect.end,
		Vector2(rect.end.x, rect.position.y),
		Vector2(rect.position.x, rect.end.y)
	]:
		draw_circle(corner + corner.direction_to(rect.get_center()) * 10., 3., CREAM)


func heading(at, text):
	draw_string(FONT, at - Vector2(290, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 580, 23, CREAM)


func _draw():
	card_consent = 0
	if not visible:
		return
	var mid = size * .5
	if daily.showing:
		daily.paint(self)
		return
	if demo.stand.dedicated and demo.stand.jam.at_cabinet():
		return
	if demo.stand.dedicated and demo.stand.jam.desk.state:
		demo.stand.jam.desk.paint(self)
		return
	if menu:
		draw_rect(Rect2(Vector2.ZERO, size), Color("080519a5"))
		plate(Rect2(mid - Vector2(306, 185), Vector2(612, 370)))
		if _front():
			_title(mid)
			return
		heading(mid + Vector2.UP * 132, "A Nickel’s Worth of Trouble")
		line(
			mid + Vector2.UP * 100,
			"E A S T E R N   P L A Z A",
			JADE,
			14
		)
		if input_ip and open_form:
			marquee.invitation(self, mid)
		elif input_ip:
			line(
				mid + Vector2.UP * 46,
				(
					"Type the 8 digits from your host."
					if entering_code
					else "Type the numbers for the host PC."
				)
			)
			var digits = "•".repeat(code.length()) if entering_code else address
			line(mid + Vector2.DOWN * 7, digits + "_", JADE, 24)
			line(
				mid + Vector2.DOWN * 55,
				"Enter   Connect       •       Backspace   Edit       •       Esc   Back"
			)
		else:
			for i in 7:
				line(
					mid + Vector2(0, -74 + 21 * i),
					[
						"1     Play alone",
						"2     Play with a friend here",
						"3     Join a friend here",
						"4     Start a band   •   Up to 16",
						"5     Join a band",
						"6     Join a club",
						"8     Open House   •   Meet new pals"
					][i],
					JADE if i == 6 else CREAM,
					17
				)
			line(
				mid + Vector2.DOWN * 78,
				("7   Negative 215    ·    Pad A   Solo    ·    Trusted networks only" if demo.roof_active
				else "Use a safe network. Ask your host for the code."),
				JADE,
				15
			)
			line(
				mid + Vector2.DOWN * 107,
				(
					Device.pick("/   How to play    ·    F5   My look    ·    I   Bag    ·    F4   Close",
						"Y   How to play     ·     A   Play alone")
					+ ("   •   0   Leave" if table.mode or demo.stand.jam.net or demo.stand.offline()
						else "")
				),
				CREAM,
				15
			)
		var status = table.message
		if not status and not input_ip and not daily.page.is_empty():
			status = "Today   ·   " + daily.page.spot + "   ·   End or LB + Y   Daily duet"
		if demo.stand.dedicated and demo.stand.jam.seat and not input_ip:
			status = "R   Steward’s desk    •    Report and block a recent player    •    Pad X"
		if demo.stand.offline() and not input_ip:
			status = (
				"R   Rejoin club   ·   Pad X   Rejoin   ·   6   New invitation"
				if demo.stand.can_redial() else demo.stand.jam.message
			)
			if demo.stand.can_redial() and demo.stand.redial.get("open", false):
				status = "R   Rejoin Open House   ·   Pad X   Rejoin   ·   8   Change venue"
			if demo.stand.jam.message.begins_with("Report unconfirmed"):
				status = "Report unconfirmed   •   R   Rejoin to check your block"
		line(mid + Vector2.DOWN * 145, status, CORAL, 15)
		return
	if demo.stand.dedicated:
		var phone = demo.stand.jam.phone
		if phone.reviewing or phone.target:
			radio_call.paint(self, demo.stand.jam)
			return
	if is_instance_valid(demo.street_scene) and private_card(demo.street_scene.house.reel):
		art.reply(self, demo.street_scene.house.reel)
		return
	if tucked():
		return
	# Leave the song to the stage manager, including its walkable verses.
	if not cues.pinned and not table.message and not table.away:
		var bar = demo.bar_scene
		if is_instance_valid(bar):
			if bar.act not in [bar.Act.BEFORE_SHOW, bar.Act.EXPLORE]:
				return
			if bar.post and bar.post._open_exhibit():
				return
	var top = Vector2(mid.x, 24)
	if demo.stand.offline():
		if reading():
			plate(Rect2(top - Vector2(251, 10), Vector2(502, 45)))
			line(top + Vector2.DOWN * 12, demo.stand.jam.message, CORAL, 16, 477)
		return
	if demo.stand.jam.net:
		if (
			demo.stand.dedicated
			and is_instance_valid(demo.stand.jam.billiards.pool)
			and demo.stand.jam.billiards.pool.held
		):
			return
		if (
			demo.stand.dedicated and not cues.pinned
			and demo.stand.jam.watching_cabinet()
			and not marquee.showing and marquee.follow < 0
		):
			return
		if demo.stand.dedicated and not marquee.showing and demo.stand.jam.dreams.draw(self, top):
			return
		if marquee.paint(self, top):
			return
		var visitor = demo.stand.jam
		if demo.stand.dedicated and visitor.cards_ready and (
			visitor.card_offer() or visitor.shelf and visitor.cards_open
		):
			visitor.Album.paint(self, visitor, demo.stand.selected)
			if visitor.card_offer():
				card_consent = visitor.ticket
			return
		draw_jam(top)
		return
	if not table.mode:
		if cues.pinned:
			line(top + Vector2.DOWN * 12, "F4    •    A Nickel’s Worth of Trouble")
		return
	if is_instance_valid(table.doubles.pool) and table.doubles.pool.held:
		return
	if shared_card():
		var waiting = "Partner paused" if table.away else ""
		if table.waiting_for_update():
			waiting = "Waiting for your partner’s signal"
		art.paint(self, table.line, table.seat, waiting)
		return
	var s = table.state
	var live = (zone == "arcade" and s.chapter == 3) or (zone == "bar" and s.chapter in [6, 7])
	if not (
		reading()
		or live
		or table.line.id >= 0
		or table.away
		or table.waiting_for_update()
		or table.message
		or not table.connected
		or not table.doubles.incoming.is_empty()
	):
		return
	# A short strip of cue lights leaves the dancers and the arcade clear.
	if (
		live
		and table.connected
		and not cues.pinned
		and not table.message
		and table.doubles.incoming.is_empty()
	):
		if (
			s.chapter == 7
			and s.time >= 3.
			and s.time < 16.
			and not table.away
			and not table.waiting_for_update()
		):
			return
		var count = 6 if s.chapter == 3 else (8 if s.chapter == 7 and s.time >= 16. else 0)
		plate(Rect2(top - Vector2(238, 12), Vector2(476, 78 if count else 47)))
		line(top + Vector2.DOWN * 17, objective(), CREAM, 17, 450)
		if count:
			scoreboard(top + Vector2.DOWN * 43, s, count)
		return
	if (
		not cues.pinned
		and table.connected
		and not table.away
		and not table.waiting_for_update()
		and not table.message
		and table.line.id < 0
		and table.doubles.incoming.is_empty()
	):
		caption(top, objective())
		return
	var side = table.seat
	var role = "MOON" if side == 0 else "SUN"
	var partner = "Together" if table.connected else "Waiting"
	plate(Rect2(top - Vector2(289, 12), Vector2(578, 88)))
	line(
		top + Vector2.DOWN * 13,
		(
			Device.pick("Evening purse   •   %d¢     F4 Menu    F5 Look    F6 Wave",
				"Evening purse   •   %d¢     Start   Menu") % s.purse
			if table.mode == table.SOLO else
			"%s    /    %s    •    %d¢ joint purse    •    F4 Table    F5 Look    F6 Wave"
			% [role, partner, s.purse]
		),
		JADE,
		14
	)
	var goal = objective()
	if zone == "bar" and not table.doubles.incoming.is_empty():
		goal = "Doubles   •   Pick up the pool cue and press F9"
	line(top + Vector2.DOWN * 39, goal, CREAM, 17, 552)
	line(
		top + Vector2.DOWN * 61,
		(
			table.message
			if table.message != ""
			else (
				demo.book.toast_text(Device.is_pad())
				if demo.book.timer > 0. and table.connected and table.line.id < 0
				else pair_text(peer_hint)
			)
		),
		CORAL,
		14,
		550
	)
	if not table.connected:
		return
	if live and (s.chapter == 3 or (s.chapter == 7 and s.time >= 16.)):
		var at = top + Vector2.DOWN * 102
		plate(Rect2(at - Vector2(150, 24), Vector2(300, 48)))
		scoreboard(at, s, 6 if s.chapter == 3 else 8)


# Match the walking subtitles. The full letterpress card stays available on F1.
func caption(top, text):
	if text.is_empty():
		return
	if not opportunity and table.state.chapter == 0 and zone != "roof":
		text += Device.pick("    ·    F1 Guide", "    ·    Start   ›   How to play")
	var font = ThemeDB.fallback_font
	var width = size.x * .88
	var px = clampi(roundi(size.y * .024), 16, 42)
	px = mini(px, floori(width * px / maxf(1., font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)))
	px = maxi(px, 10)
	var at = top + Vector2(-width * .5, px)
	var fade = smoothstep(0., .42, consult)
	var span = minf(width, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var pad = Vector2(px * .8, px * .3)
	var box = Rect2(top - Vector2(span * .5, font.get_ascent(px) - px), Vector2(span, font.get_height(px)))
	draw_rect(box.grow_individual(pad.x, pad.y, pad.x, pad.y), Color(INK, fade * SubtitleStyle.background()))
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, px, maxi(3, roundi(px * .16)), Color(INK, fade))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, px, Color(Color("fff1d4"), fade))


func scoreboard(at, s, n):
	for i in n:
		var point = at + Vector2((i - (n - 1) * .5) * 35., 0)
		var who = table.DREAM[i] if n == 8 else i % 2
		var tint = CORAL if who and s.duo else JADE
		draw_circle(point, 11., tint if i < s.beat else Color("373042"))
		if i == s.beat:
			draw_arc(point, 12. + 2. * sin(elapsed * 9.), 0, TAU, 24, tint, 3., true)


func objective():
	return pair_text(_objective())


# A short reach can span both sides of the aisle. Keep the forgiving
# interaction radius, but guide the player to look at the actual handoff.
func _register_behind():
	if table.mode != table.SOLO or zone != "shop" or not table.anchors.has("till"):
		return false
	var gap = table.anchors.till - demo.player.global_position
	return demo.player.global_basis.z.dot(gap) > .1


func _objective():
	if zone == "performance":
		return "Harukiya   •   Rejoin the table after the set"
	if table.waiting_for_update():
		return "Waiting for your partner’s signal"
	if table.away:
		return "Your pal took a break."
	if not table.connected:
		return "Waiting for a pal   •   F4   Menu"
	if demo.memorial.hint != "":
		return demo.memorial.hint
	# The shelf already carries the local action in the lower caption.
	if zone == "orison" and demo.street_scene.house.prize_hint and not cues.pinned and not box_near:
		return ""
	var s = table.state
	var mine = s.owner == table.seat
	var solo = table.mode == table.SOLO
	if solo and zone == "street" and s.chapter in [4, 6] and station_cue:
		return station_cue + bearing
	match s.chapter:
		0:
			if zone == "roof":
				if demo.world.adapter.root.to_local(demo.player.global_position).z < demo.FRONT_JUMP_ZONE_Z:
					return "Walk off the edge. The street will catch you!"
				return "Follow the arrow to the street. Find Half Baked."
			if table.can_lift(table.seat):
				return "F7   Take the milk with the red cap"
			if solo and zone == "shop":
				return "Find the red cap on the milk shelf" + bearing
			return "Find the milk at Half Baked" + bearing
		1:
			if not mine:
				return "Go to your pal for the milk"
			return "F7   Pass the milk" if table.paired("shop", 2.75) else "Meet your partner at Half Baked"
		2:
			if not mine:
				return "Walk to the till with your pal"
			if _register_behind():
				return "Turn around. Find the gold register."
			if table.can_deliver(table.seat):
				return "F7   Give the milk to the gold register"
			return "Take the milk to the gold register" + bearing
		3:
			if solo:
				if zone != "arcade":
					if zone == "shop":
						return "Evening purse   •   %d¢   •   Cross the street to Vantry Arcade" % s.purse
					return "Go to Vantry Arcade   •   1¢" + bearing
				return "F7   Start the relay   •   1¢" if not s.beat else "F7   Light the next dot"
			if zone == "arcade" and not table.paired("arcade"):
				return "Stand by your pal"
			return (
				("Penny relay   •   " + turn(s.turn))
				if zone == "arcade"
				else "Go to Vantry Arcade   •   1¢ for two" + bearing
			)
		4:
			if solo and zone == "arcade":
				return "Evening purse   •   %d¢   •   Go outside for the train" % s.purse
			if solo and zone == "overlook":
				return "F7   Check in"
			return (
				("F7   Check in" if table.paired("overlook", 14.) else "Meet your partner on the Overlook")
				if zone == "overlook"
				else "Take the train to the Overlook" + bearing
			)
		5:
			if actionable():
				return "F7   Save the song"
			if not solo and zone == "overlook" and not table.paired("overlook", 14.):
				return "Meet your partner on the Overlook"
			return "Walk across all 5 keys. Start at either end." if zone == "overlook" else "Step on all 5 keys at the Overlook"
		6:
			if solo:
				if zone == "overlook":
					return "Ride back to Eastern Plaza for the dance"
				return "F7   Start dancing" if zone == "bar" else "Go dancing at Harukiya" + bearing
			if zone == "bar" and not table.paired("bar", 3.):
				return "Dance   •   Come closer to your partner"
			if s.beat & (1 << table.seat):
				return "Waiting for your partner   •   Step away to cancel"
			if s.beat:
				return "F7   Dance   •   Walk away to say no"
			return (
				"F7   Ask for a dance"
				if zone == "bar"
				else "Meet inside Harukiya for a dance" + bearing
			)
		7:
			if solo:
				return "High Heels on Polished Oak" if s.time < 16. else "F7   Light the next dot"
			return (
				"High Heels on Polished Oak   •   Stay together"
				if s.time < 16.
				else "Dream dial   •   " + turn(table.DREAM[s.beat])
			)
		8:
			var phone = table.joint_call()
			if phone >= 0:
				if table.line.ready == 3:
					return "Party line   •   " + DREAM.PEOPLE[table.line.id]
				if table.line.ready & (1 << table.seat):
					return "Waiting for your partner   •   Step back to cancel"
				return "F7   Answer together   •   " + DREAM.PEOPLE[phone]
			if box_near:
				if s.stock >= 6:
					return "4B   •   You built the whole town!"
				if s.purse < 2:
					var earn = "Finish a call for 3¢" if s.cases < 6 else "Play the evening again"
					return "Need %d¢ more   •   %s" % [2 - s.purse, earn]
				return (
					("F7   Add " if table.seat == 0 else "Moon can add ")
					+ preload("res://showcase/v4/souvenir.gd").STOCK[s.stock]
					+ "   •   2¢"
				)
			if solo and s.cases < 6:
				var flat = DREAM.UNIT[s.cases]
				if zone == "bar":
					return "Evening purse   •   %d¢   •   Go to the Orison for %s" % [s.purse, flat]
				if zone == "roof":
					if demo.world.adapter.root.to_local(demo.player.global_position).z < demo.FRONT_JUMP_ZONE_Z:
						return "Walk off the edge. The street will catch you!"
					return "Follow the arrow to the street. Find the Orison door."
				if zone == "street":
					return "Orison   •   Take the lift to %s" % flat + bearing
			var next = table.next_call()
			if next >= 0 and next < 6:
				if table.room in ["line" + str(next), "answered"]:
					return DREAM.UNIT[next] + "   •   Waiting for your partner"
				return (
					"Orison   •   Meet at %s   •   %s   •   F7 together"
					% [DREAM.UNIT[next], DREAM.PEOPLE[next]]
				)
			if s.cases >= 6 or next == 6:
				if table.can_replay():
					return "Six calls answered   ·   Shift + F7   Play again" if solo else "Six calls answered   ·   Moon can replay with Shift + F7"
				return "Six calls answered"
			return (
				"Orison   •   %s   %s   /   %d of 6 resolved"
				% [DREAM.UNIT[s.cases], DREAM.PEOPLE[s.cases], s.cases]
			)
	return ""


func turn(who):
	if not table.state.duo or table.seat == who:
		return "F7   Tap your light"
	return "Wait for your partner’s light"


func try_sky_pad(event):
	if (
		event.button_index != JOY_BUTTON_DPAD_UP
		or not visible
		or get_tree().paused
		or menu
		or tucked()
		or not demo.skywatch.pad_available(demo)
		or demo.cinema.gameplay_binding(event)
		or not demo.skywatch.toggle(demo)
	):
		return false
	Device.observe(event)
	consult = 0.
	return true


func _input(event):
	party.release(event, table)
	if not visible or get_tree().paused:
		return
	# The counter owns both directions, the action key and the invitation
	# buttons at a shared machine. Leave them for the normal arcade input path.
	if demo.stand.dedicated and demo.stand.jam.at_cabinet():
		return
	if menu and not input_ip and not demo.stand.jam.desk.state and event.is_pressed() and not event.is_echo():
		if ((event is InputEventKey and event.keycode == KEY_SLASH)
				or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y)):
			Device.observe(event)
			demo.show_park_guide()
			get_viewport().set_input_as_handled()
			return
	if demo.stand.dedicated and demo.stand.jam.dreams.action(event, self, demo.stand.jam):
		Device.observe(event)
		get_viewport().set_input_as_handled()
		return
	if demo.stand.dedicated and demo.stand.jam.walk.action(event, self, demo.stand.jam):
		Device.observe(event)
		get_viewport().set_input_as_handled()
		return
	if (event is InputEventKey and event.is_pressed() and not event.is_echo()
			and event.keycode == KEY_INSERT and not event.ctrl_pressed and not event.alt_pressed
			and not daily.showing and daily.available(self) and not demo.cinema.gameplay_binding(event)):
		Device.observe(event)
		demo.midway_prizes.browse(false, true)
		get_viewport().set_input_as_handled()
		return
	if daily.handle(self, event):
		_bill_priority()
		Device.observe(event)
		get_viewport().set_input_as_handled()
		return
	if newsroom.handle(self, event):
		_bill_priority()
		Device.observe(event)
		get_viewport().set_input_as_handled()
		return
	if marquee.handle(self, event):
		_bill_priority()
		Device.observe(event)
		get_viewport().set_input_as_handled()
		return
	if (demo.stand.dedicated and not demo.stand.jam.open_house
		and radio_call.handle(event, self, demo.stand)):
		Device.observe(event)
		get_viewport().set_input_as_handled()
		return
	if demo.stand.dedicated and demo.stand.jam.desk.handle(event, self, demo.stand):
		get_viewport().set_input_as_handled()
		return
	if menu and not input_ip and demo.stand.can_redial():
		var pad = (
			event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X
		)
		var key = event is InputEventKey and event.pressed and not event.echo and (
			(event.keycode if event.keycode else event.physical_keycode) == KEY_R
		)
		if key or pad:
			Device.observe(event)
			menu = demo.stand.rejoin(demo) != OK
			consult = 5.
			get_viewport().set_input_as_handled()
			return
	var chosen = _front_key(event) if _front() else 0
	if chosen == -1 or (_front() and event is InputEventMouse and not chosen):
		get_viewport().set_input_as_handled()
		return
	if menu and input_ip and event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		chosen = KEY_ESCAPE
		Device.observe(event)
	if not chosen and menu and not input_ip and event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_A:
		Device.observe(event)
		demo.stand.clear()
		menu = table.start(table.SOLO) != OK
		if not menu:
			demo.negative.first_visit()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(demo.street_scene) and demo.street_scene.songpost:
		var desk = demo.street_scene.songpost
		if desk.walk.toggle(event, demo):
			consult = 0.
			get_viewport().set_input_as_handled()
			return
	if event is InputEventJoypadButton and event.pressed and not menu and not tucked():
		if party.press(event, self) or try_sky_pad(event):
			get_viewport().set_input_as_handled()
			return
		if event.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_RIGHT_SHOULDER]:
			var band = demo.stand
			if band.dedicated and band.jam.seat and not demo.cinema.gameplay_binding(event):
				Device.observe(event)
				if band.jam.concert.toggle(demo, band.jam, event.button_index == JOY_BUTTON_RIGHT_SHOULDER):
					consult = 0.
					get_viewport().set_input_as_handled()
					return
	if chosen or (event is InputEventKey and event.pressed and not event.echo):
		var k = chosen if chosen else (event.keycode if event.keycode else event.physical_keycode)
		if k == KEY_F1 and not menu:
			cues.pinned = not cues.pinned
			consult = 0.
		elif k == KEY_F5:
			demo.atelier.open()
		elif k == KEY_F4:
			party.reset(table)
			menu = not menu
			open_form = false
			code = ""
			input_ip = false
			entering_code = false
		elif menu:
			if input_ip and open_form:
				marquee.edit(self, event, k)
			elif k == KEY_ESCAPE:
				if entering_code:
					code = ""
					entering_code = false
				elif input_ip:
					input_ip = false
				else:
					menu = false
			elif input_ip:
				if k == KEY_BACKSPACE:
					if entering_code:
						code = code.left(maxi(0, code.length() - 1))
					else:
						address = address.left(maxi(address.length() - 1, 0))
				elif k in [KEY_ENTER, KEY_KP_ENTER]:
					if address.is_valid_ip_address() and not ":" in address:
						if entering_code:
							if code.length() != 8 or not code.is_valid_int():
								table.message = "Enter all eight invitation digits."
								get_viewport().set_input_as_handled()
								return
							if joining_jam:
								menu = (
									demo.stand.begin(demo, false, address, code, 29441, "*", club)
									!= OK
								)
							else:
								demo.stand.clear()
								menu = (
									table.start(table.GUEST, address, table.PORT, "*", code) != OK
								)
							code = ""
							if not menu:
								input_ip = false
								entering_code = false
								if not joining_jam:
									demo.negative.first_visit()
						else:
							code = ""
							entering_code = true
					else:
						table.message = "Check the address."
				elif entering_code:
					if event.unicode >= 48 and event.unicode <= 57 and code.length() < 8:
						code += String.chr(event.unicode)
				elif (
					event.unicode in [46, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57]
					and address.length() < 15
				):
					address += String.chr(event.unicode)
			elif k == KEY_8:
				if demo.stand.dedicated and demo.stand.jam.open_house and demo.stand.jam.seat:
					menu = false
					marquee.showing = true
				else:
					table.message = ""
					input_ip = true
					entering_code = false
					open_form = true
					marquee.preferred()
			elif k == KEY_7 and demo.roof_active and not tucked():
				demo.negative.begin()
			elif k == KEY_4:
				menu = demo.stand.begin(demo, true) != OK
			elif k in [KEY_3, KEY_5, KEY_6]:
				open_form = false
				club = k == KEY_6
				if club and demo.stand.can_redial() and not demo.stand.redial.get("open", false):
					address = demo.stand.redial.host
				table.message = ""
				code = ""
				joining_jam = k != KEY_3
				input_ip = true
			elif k == KEY_1 or k == KEY_2:
				demo.stand.clear()
				menu = table.start(table.SOLO if k == KEY_1 else table.HOST) != OK
				if not menu:
					demo.negative.first_visit()
			elif k == KEY_0:
				demo.stand.clear()
				table.stop()
				menu = false
		elif (
			event.shift_pressed
			and k in [KEY_BRACKETLEFT, KEY_BRACKETRIGHT]
			and demo.stand.dedicated
			and demo.stand.jam.seat
		):
			demo.stand.jam.privacy(k, demo.stand.selected)
		elif (
			demo.stand.jam.net
			and demo.stand.dedicated
			and is_instance_valid(demo.stand.jam.billiards.pool)
			and demo.stand.jam.billiards.pool.held
		):
			if k == KEY_BRACKETLEFT:
				demo.stand.select_next()
			else:
				return
		elif (
			k == KEY_L
			and (event.ctrl_pressed or not demo.cinema.gameplay_binding(event))
			and demo.skywatch.toggle(demo)
		):
			Device.observe(event)
			consult = 0.
			get_viewport().set_input_as_handled()
			return
		elif demo.stand.jam.net and k != KEY_F6:
			var jam = demo.stand.jam
			if demo.stand.dedicated and not jam.seat:
				return
			if demo.stand.dedicated and jam.seat:
				# Never accept an unseen card trade or a new one in an old offer's place.
				if k == KEY_Y and (jam.card_offer() or card_consent):
					if not jam.card_offer() or card_consent != jam.ticket or tucked() or not is_visible_in_tree():
						return
				var press_key = (
					(k in [KEY_J, KEY_K] and (jam.where == "street" or jam.kind == jam.PRESS))
					or (k in [KEY_Y, KEY_N] and jam.kind in [jam.PITCH, jam.PRESS])
				)
				if press_key and (demo.negative.visible or jam.shelf or jam.desk.state):
					return
				var shift_key = press_key or (k == KEY_J and jam.where in jam.HALLS) or (
					k in [KEY_Y, KEY_N] and jam.kind in [jam.FREIGHT, jam.DISPATCH]
				)
				if shift_key and (tucked() or (not event.ctrl_pressed and demo.cinema.gameplay_binding(event))):
					return
				if k in [KEY_H, KEY_M] and (event.ctrl_pressed or not demo.cinema.gameplay_binding(event)) and jam.concert.toggle(demo, jam, k == KEY_M):
					consult = 0.
					get_viewport().set_input_as_handled()
					return
				if jam.concert.reserved() and k not in [KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_F7]:
					return
			if (
				demo.stand.dedicated
				and jam.seat
				and jam.control(k, demo.stand.selected, event.shift_pressed)
			):
				if k == KEY_F8:
					_bill_priority()
			elif demo.stand.dedicated and k == KEY_F9 and jam.seat and jam.where != "" and jam.where not in jam.HALLS:
				if jam.pattern:
					jam.dial_off()
					jam.offer = not jam.offer
					jam.playback = false
			elif demo.stand.dedicated and k == KEY_F10 and jam.record:
				jam.offer = false
				jam.dial_off()
				jam.playback = not jam.playback
			elif k == KEY_F7:
				jam.dancing = not jam.dancing
			elif k >= KEY_1 and k <= KEY_8:
				jam.pattern ^= 1 << (k - KEY_1)
				if demo.stand.dedicated:
					jam.dial_off()
					jam.offer = false
					jam.playback = false
			elif k == KEY_9:
				jam.instrument = posmod(jam.instrument + (-1 if event.shift_pressed else 1), 4)
				if demo.stand.dedicated:
					jam.dial_off()
					jam.offer = false
					jam.playback = false
			elif k == KEY_0:
				jam.pattern = 0
			elif k == KEY_BRACKETLEFT:
				demo.stand.select_next()
			elif k == KEY_BRACKETRIGHT:
				demo.stand.toggle_mute()
			elif k == KEY_DELETE and event.shift_pressed:
				jam.remove(demo.stand.selected)
			else:
				return
		elif k == KEY_F8:
			demo.memorial.use(demo)
		elif k == KEY_F6:
			signal_time = 1.6
			if table.mode or demo.stand.jam.seat:
				demo.book.award(1)
		elif k == KEY_F7:
			if tucked():
				return
			Device.observe(event)
			var reset = event.shift_pressed and table.seat == 0 and table.state.chapter == 8
			party.strike(table, party.KEYBOARD, reset)
		else:
			return
		if k != KEY_F1 and not menu:
			consult = 5.
		get_viewport().set_input_as_handled()
	elif menu and (event is InputEventMouse or event is InputEventKey):
		get_viewport().set_input_as_handled()


func bell_score(top, jam, selected):
	var at = top + Vector2.DOWN * 12
	if jam.kind == jam.BELLS:
		plate(Rect2(top - Vector2(221, 12), Vector2(442, 66)))
		line(at, "Roof bells   ·   Stay within 4 m   ·   2¢ each", JADE, 15, 415)
		line(at + Vector2.DOWN * 23, jam.caption(selected), CREAM, 15, 415)
		return
	plate(Rect2(top - Vector2(196, 12), Vector2(392, 66)))
	line(at + Vector2.LEFT * 137, "Bells  %d / 2" % (jam.gift_item + 1), CREAM, 15, 84)
	line(at + Vector2.RIGHT * 137, "N   Leave", CREAM, 15, 84)
	for i in 8:
		var p = at + Vector2((i - 3.5) * 23, -5)
		draw_circle(p, 7., CORAL if jam.pattern & (1 << i) else Color("584351"))
		if jam.decor & (1 << i):
			draw_circle(p, 3., CREAM)
		if floori(jam.clock / jam.STEP) % 8 == i:
			draw_arc(p, 9., 0., TAU, 24, JADE, 2.)
	line(at + Vector2.DOWN * 23, jam.caption(selected), JADE, 15, 362)


func draw_jam(top):
	var band = demo.stand
	var jam = band.jam
	# In walking mode the lower caption carries the route and any new form.
	if band.dedicated and jam.walk.guiding(demo, jam):
		return
	if band.dedicated and jam.seat and (
		jam.post.booth or jam.post.audience or (jam.studio.active and not cues.pinned)
	):
		if not (jam.direction or jam.shelf or jam.message or jam.notice and jam.age < jam.until_time):
			return
	if (
		band.dedicated
		and jam.home
		and jam.voices
		and not jam.shelf
		and not cues.pinned
		and not jam.message
		and (not jam.direction or jam.kind == jam.VISIT)
	):
		return
	var filming = demo.cinema.shot in ["duet", "solo"] and not cues.pinned
	if jam.seat and (filming or not reading()) and not jam.message:
		if not band.dedicated:
			return
		if not (
			jam.shelf
			or jam.editing
			or jam.direction
			or jam.offer
			or jam.billiards.sender
			or (jam.edition and jam.paper_until > jam.age)
			or (jam.notice and jam.age < jam.until_time)
		):
			return
	if band.dedicated and jam.workshop and not jam.direction and not jam.shelf and not jam.message and not (jam.notice and jam.age < jam.until_time):
		plate(Rect2(top - Vector2(216, 10), Vector2(432, 43)))
		line(top + Vector2.DOWN * 11, "Enamel Works   •   %d¢   •   Make a sign for 4B" % jam.coins, JADE, 15, 406)
		return
	if band.dedicated and jam.seat and not jam.message and jam.kind in [jam.BELLS, jam.RING]:
		bell_score(top, jam, band.selected)
		return
	if band.dedicated and jam.seat and not jam.message and jam.kind in [jam.FREIGHT, jam.DISPATCH]:
		var title = "Night Freight    •    2¢ each"
		if jam.kind == jam.DISPATCH:
			title = "Night Freight   •   %s   •   %d / 3 sent   •   N Cancel" % [
				"Porter" if jam.working_porter() else "Gardener", floori(jam.gift_item * .5)
			]
		plate(Rect2(top - Vector2(236, 12), Vector2(472, 72)))
		line(top + Vector2.DOWN * 16, title, JADE, 15, 438)
		line(top + Vector2.DOWN * 39, jam.caption(band.selected), CREAM, 15, 438)
		return
	plate(Rect2(top - Vector2(290, 12), Vector2(580, 105)))
	if not jam.seat:
		line(
			top + Vector2.DOWN * 43,
			jam.message if jam.message != "" else "Joining the street jam…",
			CREAM,
			17,
			540
		)
		return
	if band.dedicated and jam.home and jam.voices and jam.editing:
		heading(top + Vector2.DOWN * 18, "The 4B Music Box")
		var active = floori(jam.clock / jam.STEP) % 16
		for i in 16:
			var pos = top + Vector2((i - 7.5) * 27., 43.)
			if i == jam.column:
				draw_rect(Rect2(pos - Vector2(12, 17), Vector2(24, 33)), Color("483b47"))
			if i == active:
				draw_circle(pos + Vector2.DOWN * 17, 3., JADE)
			for pitch in 6:
				draw_circle(
					pos + Vector2(0, (2.5 - pitch) * 5.),
					2.2,
					CORAL if jam.roll[i] & (1 << pitch) else Color("826f60")
				)
		line(top + Vector2.DOWN * 79, jam.caption(0), CREAM, 15, 550)
		return
	var role = (
		"Street jam   •   Seat %d   •   %d / 16   •   %d here   •   F4 Menu"
		% [jam.seat, jam.count, band.nearby.size()]
	)
	var radio = band.dedicated and jam.tuned
	if radio:
		var title = (
			(
				"Songpost   ·   Station break"
				if jam.radio_bar * 4 == jam.slot * jam.SLOT
				else "Overlook   ·   Station call"
			)
			if jam.source == jam.Station.JINGLE
			else "The Last Local"
			if jam.source == 255
			else jam.STATIONS[jam.source] + " #%d" % jam.serial
		)
		role = (
			"WORN   •   %s   •   %d listening   •   %02ds"
			% [title, jam.audience, maxi(0, (jam.slot + 1) * jam.SLOT - floori(jam.clock))]
		)
	elif band.dedicated and jam.where in jam.PLACES and jam.where not in jam.HALLS:
		role += "   •   B Radio"
	line(top + Vector2.DOWN * 11, role, JADE, 15, 540)
	var at = top + Vector2.DOWN * 31
	line(at + Vector2.LEFT * 158, "B   Back to live" if radio else "1–8   Compose", CREAM, 14, 125)
	line(
		at + Vector2.RIGHT * 184,
		(
			("Shift B   Withdraw" if jam.choice == jam.slot else "Shift B   Request")
			if radio
			else "9 " + band.Pit.label(jam.instrument, jam.seat) + "   0 Clear"
		),
		CREAM,
		14,
		160
	)
	var display = jam.pattern
	var beat = jam.radio_beat() if radio else floori(jam.clock / jam.STEP)
	if radio:
		display = 0
		for mask in jam.air_score(beat):
			display |= mask
	for i in 8:
		var p = at + Vector2((i - 3.5) * 22, -5)
		draw_circle(p, 7., CORAL if display & (1 << i) else Color("584351"))
		if beat % 8 == i:
			draw_arc(p, 9., 0., TAU, 24, JADE, 2.)
	var tip = (
		"F5 Look   •   F6 Wave   •   F7 " + ("Rest" if jam.dancing else "Dance") + "   •   [ Select"
	)
	if band.selected:
		tip = (
			"Seat %d    [ Next    ] " % band.selected
			+ ("Show" if jam.muted.has(band.selected) else "Hide & mute")
			+ ("    Shift Delete   Remove" if jam.hosting else "")
		)

	var info = "Listen within 14 metres   •   Private rooms stay private"
	var live_place = jam.here[0] if not jam.here.is_empty() else ""
	if live_place in jam.HALLS:
		info = "Live music   •   " + ("Conservatory" if live_place == "conservatory" else "Left Luggage")
	elif band.dedicated:
		info = (
			"F9   Offer notes to record with a neighbour"
			if not jam.offer
			else "Waiting for a second player   •   F9 Cancel"
		)
		if jam.playback:
			info = "Playing record %d   •   F10   Back to live" % jam.record
		elif jam.record:
			info += "   •   F10   Record %d" % jam.record
		if not jam.pattern and not jam.record:
			info = "Compose a part, then F9 to record together"
	if radio:
		info = (
			"Next   •   The Last Local   •   Cut a venue record to go on air"
			if jam.favourite == 255
			else (
				"Next   •   %s   •   %d %s"
				% [
					jam.STATIONS[jam.favourite],
					jam.votes,
					"request" if jam.votes == 1 else "requests"
				]
			)
		)
	if band.dedicated and jam.baths.active:
		info = "Step back from the pool to record"
	elif band.dedicated and jam.florist.active:
		info = "Back across the five piano keys to record"
	elif band.dedicated and jam.relay.active:
		info = "Step away from the desk to record with a neighbour"
	elif band.dedicated and jam.billiards.sender:
		info = "Seat %d wants to play doubles   •   Pick up cue and press F9" % jam.billiards.sender
	elif band.dedicated and jam.billiards.playing.size():
		info = "Pool in progress   •   Pick up cue and press F9 to watch"
	if jam.hosting and jam.count == jam.CAP:
		info = "All seats taken   •   [ Select a musician"
	elif jam.hosting:
		info = demo.host_address() + "    /    Invite   " + jam.code
	if jam.here.size() and jam.here[0] == "":
		info = "Off air   •   Return to a shared space"
	if band.dedicated:
		if band.selected and not jam.direction and not jam.muted.has(band.selected):
			tip = (
				"Seat %d   •   V Invite   •   ] Hide   •   Shift ] Block   •   Ctrl ] Report"
				% band.selected
			)
		if not band.selected:
			tip = "F8   4B collection   •   %d¢   •   F6 Wave   •   F7 Dance" % jam.coins
		if band.selected and (jam.direction or jam.muted.has(band.selected)):
			tip += "    Shift ] Block"
		if not band.selected and not jam.direction and jam.ticket:
			tip = "[ Select   •   Shift [ Undo last block   •   F8 Collection"
		if jam.shelf:
			tip = (
				"4B  %d¢   < %s >   %d/6  •  F8 Close"
				% [jam.coins, jam.ITEMS[jam.item], jam.item + 1]
			)
			if jam.cards_ready:
				tip += "  •  Tab Cards"
			if not jam.open_house and not jam.direction:
				tip += "  •  Shift F8 Slip"
		if jam.direction and jam.kind >= 7 and jam.kind < jam.INVITE:
			tip = "Trade with seat %d" % jam.partner
		if not jam.shelf and not jam.direction and jam.press_street():
			if not band.selected:
				tip = "[ Select a reporter   •   F8 Collection   •   %d¢" % jam.coins
			elif not jam.muted.has(band.selected):
				tip = (
					"Seat %d   •   J Night Edition   V Visit   ] Hide   Shift ] Block"
					% band.selected
				)
			if jam.edition:
				tip += "   K Paper"
		if (
			not jam.shelf
			and not jam.direction
			and jam.where == "roof"
			and band.selected
			and not jam.muted.has(band.selected)
		):
			tip = "Seat %d   ·   J Roof bells   V Visit   ] Hide   Shift ] Block" % band.selected
		if not jam.shelf and not jam.direction and jam.where in jam.HALLS:
			if band.selected and not jam.muted.has(band.selected):
				tip = "Seat %d   •   J Night Freight   •   V Visit   •   Shift ] Block" % band.selected
			elif not band.selected:
				tip = "[ Pick a pal   •   F8 Collection   •   %d¢" % jam.coins
		if jam.kind in [jam.PITCH, jam.PRESS]:
			tip = "Night Edition   •   2¢ each   •   10 minutes   •   N Cancel"
			if jam.kind == jam.PITCH:
				tip = "Night Edition   •   2¢ each   •   Reply within 20 seconds"
			elif Device.is_pad():
				tip = "Night Edition   •   2¢ each   •   10 minutes   •   B Cancel"
		if jam.edition and jam.paper_until > jam.age and not jam.shelf:
			edition_card(jam)
		if not jam.shelf and not jam.direction and jam.count > 1 and not jam.pattern:
			if not jam.open_house and (not band.selected or jam.phone.nearby(jam, band.selected)):
				info = "Alt V   /   L3   ·   Radiophone   ·   Both neighbours choose a seat"
		if jam.open_house and not jam.direction and not jam.shelf:
			tip = tip.replace("V Visit", "Home Bill").replace("V Invite", "Home Bill")
			if not band.selected and not jam.ticket:
				tip = "Home / L3   Open House    •    F6 Wave    •    F7 Dance    •    [ Select"
		if (jam.parlour_enabled and not jam.open_house and not jam.shelf and not jam.direction
				and band.selected and not jam.muted.has(band.selected)):
			tip = tip.replace("V Visit", "V Pair   Shift V Group").replace("V Invite", "V Pair   Shift V Group")
		var caption = jam.caption(band.selected)
		if jam.kind in [jam.PITCH, jam.PRESS]:
			caption = newsroom.progress(jam)
		if caption != "":
			info = caption
		elif demo.book.timer > 0.:
			info = demo.book.toast_text(Device.is_pad())
		var direction = jam.walk.prompt(demo, jam)
		if direction and (not band.selected or demo.memorial.hint):
			tip = direction
	line(top + Vector2.DOWN * 55, tip, CREAM, 14, 545)
	line(top + Vector2.DOWN * 76, info, CORAL, 14, 545)


func edition_card(jam):
	var w = minf(420., size.x - 20.)
	var p = Vector2(size.x - w * .5 - 12, minf(238., size.y * .52))
	var ink = Color("281a20")
	var red = Color("822124")
	var page = Rect2(p - Vector2(w * .5, 90), Vector2(w, 208))
	draw_rect(Rect2(page.position + Vector2(4, 6), page.size), INK)
	draw_rect(page, Color("f6e5bb"))
	draw_rect(page.grow(-5), ink, false, 1.)
	draw_string(
		FONT,
		p + Vector2(-w * .5, -55),
		"THE ORISON NIGHT EDITION",
		HORIZONTAL_ALIGNMENT_CENTER,
		w,
		20,
		ink
	)
	for y in [-47, -44, 55]:
		draw_line(p + Vector2(10 - w * .5, y), p + Vector2(w * .5 - 10, y), ink)
	var strike = (jam.reading & 3) == 1
	var encore = (jam.reading >> 2) == 1
	line(
		p + Vector2.UP * 22,
		"NINE CLOCKS WALK OUT" if strike else "PENNIES PICKET THE PENNY ARCADE",
		red,
		16,
		w - 18
	)
	line(
		p + Vector2.UP * 3,
		(
			"Pawn shop refuses to give them overtime."
			if strike
			else "“We want change,” says a copper on the line."
		),
		ink,
		14,
		w - 18
	)
	line(
		p + Vector2.DOWN * 23,
		"BAND CALLED BACK FOR THIRD ENCORE" if encore else "TABLES TURN AT HARUKIYA",
		red,
		16,
		w - 18
	)
	line(
		p + Vector2.DOWN * 42,
		(
			"Even the last note stayed for another round."
			if encore
			else "Four legs and still two left feet, writes our critic."
		),
		ink,
		14,
		w - 18
	)
	line(
		p + Vector2.DOWN * 75,
		(
			("Paid 2¢    •    " if jam.age < jam.paid_until and jam.reading == jam.edition else "")
			+ (
				Device.pick("Issue %d    •    K Fold   ·   K again to read", "Issue %d    •    ← Fold   ·   Read at a stand")
				% (jam.ISSUES.find(jam.reading) + 1)
			)
		),
		ink,
		14,
		w - 18
	)

	var hint = "Complete set   •   F5   Flying Gazette"
	for i in jam.ISSUES.size():
		if not (jam.archive & (1 << i)):
			var missing = jam.ISSUES[i]
			hint = (
				"Missing #%d   •   %s + %s"
				% [
					i + 1,
					"Clocks" if (missing & 3) == 1 else "Pennies",
					"Encore" if missing < 8 else "Tables"
				]
			)
			break
	line(p + Vector2.DOWN * 99, hint, red, 14, w - 18)
